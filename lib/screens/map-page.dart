// lib/screens/map-page.dart
// FloodNav Live Map — Vehicle-aware hazard detection

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flood_nav/widgets/drawer-side.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';

const kNavy = Color(0xFF0D1D50);

// ----- tuning -----
const double kHazardRadiusM = 120; // device bubble radius
const double kHideCircleNearUser =
60; // don't render device circle on top of user marker
const double kIgnoreNearStartM = 60; // ignore hits right at the start
const double kDensifyStepM = 25; // densify route samples
const Duration kOsrmTimeout = Duration(seconds: 4);

// small generic detour set (kept as a fallback)
const List<double> kDetourAngles = [-90, -45, 45, 90];
const List<double> kDetourRadii = [250, 350];
const List<double> kDetourAngles2 = [-135, -60, 60, 135];
const List<double> kDetourRadii2 = [400, 600];

class MapPageFlutterMap extends StatefulWidget {
  const MapPageFlutterMap({super.key});
  @override
  State<MapPageFlutterMap> createState() => _MapPageFlutterMapState();
}

class _MapPageFlutterMapState extends State<MapPageFlutterMap> {
  final _db = FirebaseDatabase.instance;
  final _mapCtl = MapController();
  final _currentUser = FirebaseAuth.instance.currentUser;

  StreamSubscription<DatabaseEvent>? _gpsSub;
  StreamSubscription<DatabaseEvent>? _segSub;
  StreamSubscription<DatabaseEvent>? _sitesSub;
  StreamSubscription<DatabaseEvent>? _weatherSub;
  StreamSubscription<Position>? _posSub;
  StreamSubscription<DatabaseEvent>? _userProfileSub; // NEW: For vehicle type

  _GpsNow? _gps; // station device position
  LatLng? _user; // live user

  // hazards
  final List<_Hazard> _segHaz = []; // soft: /segments RED
  final List<_Hazard> _siteHaz =
  []; // HARD: /sites critical/danger/red/not passable
  _Hazard? _deviceHazFromWeather; // HARD: station device + floodStatus critical

  // drawing centers
  final List<LatLng> _segCenters = [];
  final List<LatLng> _siteCenters = [];

  String _deviceFlood = '';
  String? _userVehicleType; // NEW: Store the user's vehicle type

  LatLng _initialCenter = const LatLng(16.0, 120.2);
  double _initialZoom = 12;

  // routing state
  LatLng? _dest;
  List<LatLng> _route = [];
  double? _routeMeters;
  double? _routeSeconds;
  bool _inDanger = false;

  List<_Hazard> get _hazards => [
    ..._segHaz, // soft
    ..._siteHaz, // hard
    if (_deviceHazFromWeather != null) _deviceHazFromWeather!, // hard
  ];

  Stream<String?> get _floodStatusStream => _db
      .ref('latest_weather_data/floodStatus')
      .onValue
      .map((e) => e.snapshot.value?.toString());

  @override
  void initState() {
    super.initState();
    _listenStationGps();
    _listenSegments();
    _listenSites();
    _listenWeather();
    _listenUserProfile(); // NEW: Listen for user's vehicle type
    // _initLocation(); // Moved to user action on the FAB
  }

  // ---------- listeners ----------

  // NEW: Listener for the user's vehicle type
  void _listenUserProfile() {
    if (_currentUser == null) return;
    final userProfileRef = _db.ref('users/${_currentUser!.uid}');
    _userProfileSub = userProfileRef.onValue.listen((e) async {
      final v = e.snapshot.value;
      if (v is Map) {
        final vehicleType = v['vehicleType']?.toString();
        setState(() {
          _userVehicleType = vehicleType;
        });
        // Re-evaluate the device hazard whenever the vehicle type changes
        await _recomputeDeviceHazardFromWeather();
        _updateDangerFlag();
      }
    });
  }

  void _listenStationGps() {
    _gpsSub = _db.ref('latest_gps_data').onValue.listen((e) async {
      final v = e.snapshot.value;
      if (v is Map) {
        final g = _GpsNow.fromMap(v);
        if (!mounted) return;
        setState(() => _gps = g);
        if (_user == null) _mapCtl.move(LatLng(g.lat, g.lng), 15);
        await _recomputeDeviceHazardFromWeather();
        _updateDangerFlag();
      }
    });
  }

  void _listenSegments() {
    _segSub = _db.ref('segments').onValue.listen((e) {
      final v = e.snapshot.value;
      _segHaz.clear();
      _segCenters.clear();
      if (v is Map) {
        for (final ent in v.entries) {
          final m = ent.value as Map? ?? {};
          final st = (m['status'] ?? '').toString().toUpperCase();
          final lat = _toD(m['lat']);
          final lng = _toD(m['lng']);
          if (lat == null || lng == null) continue;
          if (st == 'RED') {
            final name = (m['name'] ?? '').toString();
            _segCenters.add(LatLng(lat, lng));
            _segHaz.add(_Hazard(lat: lat, lng: lng, name: name, hard: false));
          }
        }
      }
      _updateDangerFlag();
      setState(() {});
    });
  }

  void _listenSites() {
    _sitesSub = _db.ref('sites').onValue.listen((e) {
      final v = e.snapshot.value;
      _siteHaz.clear();
      _siteCenters.clear();

      void pick(String key, Map m) {
        final lat = _toD(
          m['lat'] ?? m['latitude'] ?? m['Lat'] ?? (m['coords']?['lat']),
        );
        final lng = _toD(
          m['lng'] ??
              m['lon'] ??
              m['longitude'] ??
              m['Lng'] ??
              (m['coords']?['lng']),
        );
        if (lat == null || lng == null) return;
        final name = (m['name'] ?? m['siteName'] ?? key).toString();
        final s =
        (m['floodLevel'] ??
            m['flood_status'] ??
            m['status'] ??
            m['level'] ??
            '')
            .toString()
            .toUpperCase();
        final critical =
            s.contains('CRITICAL') ||
                s.contains('DANGER') ||
                s.contains('RED') ||
                s.contains('NOT PASSABLE');
        if (critical) {
          _siteCenters.add(LatLng(lat, lng));
          _siteHaz.add(_Hazard(lat: lat, lng: lng, name: name, hard: true));
        }
      }

      if (v is Map) {
        for (final ent in v.entries) {
          final key = ent.key.toString();
          final val = ent.value;
          if (val is Map) pick(key, val);
        }
      }
      _updateDangerFlag();
      setState(() {});
    });
  }

  void _listenWeather() {
    _weatherSub = _db.ref('latest_weather_data').onValue.listen((e) async {
      final m = e.snapshot.value;
      String status = '';
      if (m is Map) status = (m['floodStatus'] ?? '').toString();
      setState(() => _deviceFlood = status);
      await _recomputeDeviceHazardFromWeather();
      _updateDangerFlag();
    });
  }

  Future<void> _initLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _toast('Enable location services for live routing.');
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever ||
          perm == LocationPermission.denied) {
        _toast('Location permission denied. Using station GPS instead.');
        return;
      }

      _posSub =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 5,
            ),
          ).listen((p) {
            setState(() => _user = LatLng(p.latitude, p.longitude));
            _updateDangerFlag();
          });

      final cur = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      setState(() => _user = LatLng(cur.latitude, cur.longitude));
      _mapCtl.move(_user!, 15);
      _updateDangerFlag();
    } catch (e) {
      _toast('Location error: $e');
    }
  }

  @override
  void dispose() {
    _gpsSub?.cancel();
    _segSub?.cancel();
    _sitesSub?.cancel();
    _weatherSub?.cancel();
    _posSub?.cancel();
    _userProfileSub?.cancel(); // NEW: Cancel the user profile subscription
    super.dispose();
  }

  // ---------- device hazard from weather ----------

  // NEW: Logic to check if a vehicle is passable based on flood status
  bool _isVehiclePassable(String? vehicleType, String floodStatus) {
    final status = floodStatus.toLowerCase();
    // Default to 'car' if vehicle type is not set for safety
    final vehicle = vehicleType?.toLowerCase() ?? 'car';

    if (status.contains('danger')) {
      // At 'danger', even large vehicles like buses and trucks are not passable.
      // This implies all smaller vehicles are also not passable.
      return false;
    }
    if (status.contains('critical')) {
      // At 'critical', cars and vans (and smaller vehicles) are not passable.
      const nonPassable = ['motorcycle', 'bicycle', 'car', 'van'];
      return !nonPassable.contains(vehicle);
    }
    if (status.contains('warning')) {
      // At 'warning', only the smallest vehicles are not passable.
      const nonPassable = ['motorcycle', 'bicycle'];
      return !nonPassable.contains(vehicle);
    }

    // For 'normal', 'safe', or unknown statuses, assume it's passable.
    return true;
  }

  // UPDATED: This function now uses the vehicle-aware passability logic
  Future<void> _recomputeDeviceHazardFromWeather() async {
    final g = _gps;
    // Condition is now based on vehicle passability, not just a critical status
    final isPassable = _isVehiclePassable(_userVehicleType, _deviceFlood);

    if (isPassable || g == null) {
      if (_deviceHazFromWeather != null) {
        setState(() => _deviceHazFromWeather = null);
      }
      return;
    }

    // If NOT passable, create or update the hard hazard
    if (_deviceHazFromWeather == null) {
      final name = await _reverseStreetName(LatLng(g.lat, g.lng));
      setState(
            () => _deviceHazFromWeather = _Hazard(
          lat: g.lat,
          lng: g.lng,
          name: name,
          hard: true,
        ),
      );
    } else {
      setState(
            () => _deviceHazFromWeather = _Hazard(
          lat: g.lat,
          lng: g.lng,
          name: _deviceHazFromWeather!.name,
          hard: true,
        ),
      );
    }
  }


  Future<String> _reverseStreetName(LatLng p) async {
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?lat=${p.latitude}&lon=${p.longitude}&format=jsonv2&zoom=18&addressdetails=1',
      );
      final res = await http
          .get(uri, headers: {'User-Agent': 'FloodNavApp/1.0'})
          .timeout(kOsrmTimeout);
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        final addr = (j['address'] as Map?) ?? {};
        final road =
        (addr['road'] ??
            addr['pedestrian'] ??
            addr['footway'] ??
            addr['path'] ??
            j['name'] ??
            '')
            .toString();
        return road.isEmpty ? 'Unnamed road' : road;
      }
    } catch (_) {}
    return 'Unnamed road';
  }

  // ---------- routing ----------

  Future<void> _setDestination(LatLng d) async {
    setState(() => _dest = d);
    await _computeRoute();
  }

  Future<void> _onReroutePressed() async {
    if (_dest == null) {
      _toast('Set a destination first.');
      return;
    }
    _toast('Rerouting…');
    await _computeRoute();
  }

  Future<void> _computeRoute() async {
    final user = _user;
    final station = _gps != null ? LatLng(_gps!.lat, _gps!.lng) : null;
    if (user == null && station == null) return;
    final origin = user ?? station!;
    final dest = _dest;
    if (dest == null) return;

    // keep all hard hazards + soft that lie roughly in corridor
    final haz = _corridorKeepHard(origin, dest, _hazards, 600);

    // 1) try direct alternatives and pick a SAFE one
    final directAlts = await _fetchOsrm(origin, dest);
    final directCands = _scoreRoutes(directAlts, haz);
    final safeFirst = _pickBest(
      directCands,
    ); // returns null if best has hard hits
    if (safeFirst != null) {
      _applyRoute(origin, safeFirst);
      _toast('Safe route set.');
      return;
    }

    // 2) find the FIRST blocking hard device on the fastest alt, and route via a small waypoint around it
    final fastest = _fastestAny(directCands);
    final blocker = fastest == null
        ? null
        : _firstBlockingHardOnRoute(fastest, haz);
    if (blocker != null) {
      final detour = await _bestDetourAroundHazard(origin, dest, blocker, haz);
      if (detour != null) {
        _applyRoute(origin, detour);
        _toast('Safe detour applied.');
        return;
      }
    }

    // 3) generic side detours (fallback)
    _RouteCandidate? best = await _bestDetour(
      origin,
      dest,
      haz,
      kDetourRadii,
      kDetourAngles,
    );
    best = _better(
      best,
      await _bestDetour(origin, dest, haz, kDetourRadii2, kDetourAngles2),
    );

    if (best != null && best.hardHits == 0) {
      _applyRoute(origin, best);
      _toast('Detour set.');
      return;
    }

    // 4) nothing safe; keep fastest + warn
    if (fastest != null) {
      _applyRoute(origin, fastest);
      _toast(
        'All routes cross a flooded device. Showing fastest; use caution.',
      );
    }
  }

  void _applyRoute(LatLng origin, _RouteCandidate cand) {
    // anchor the polyline at the user/station
    List<LatLng> pts = _trimStartUnsafe(cand.points, _hazards);
    final dStart = pts.isEmpty
        ? 0
        : Distance().as(LengthUnit.Meter, origin, pts.first);
    if (pts.isEmpty || dStart > 2) {
      pts = [origin, ...pts];
    } else {
      pts[0] = origin;
    }

    setState(() {
      _route = pts;
      _routeMeters = cand.meters;
      _routeSeconds = cand.seconds;
    });
  }

  // ---- hazard-aware detour ----

  _RouteCandidate? _fastestAny(List<_RouteCandidate> cands) {
    if (cands.isEmpty) return null;
    cands.sort((a, b) => a.seconds.compareTo(b.seconds));
    return cands.first;
  }

  _Hazard? _firstBlockingHardOnRoute(_RouteCandidate r, List<_Hazard> haz) {
    final calc = Distance();
    for (final h in haz.where((h) => h.hard)) {
      for (final p in r.points) {
        if (calc.as(LengthUnit.Meter, p, LatLng(h.lat, h.lng)) < kHazardRadiusM) {
          return h;
        }
      }
    }
    return null;
  }

  Future<_RouteCandidate?> _bestDetourAroundHazard(
      LatLng a,
      LatLng b,
      _Hazard h,
      List<_Hazard> haz,
      ) async {
    final calc = Distance();
    final radius = kHazardRadiusM + 120; // step just outside bubble
    final bearings = List<double>.generate(8, (i) => i * 45.0); // 0..315°

    _RouteCandidate? best;

    for (final deg in bearings) {
      final via = calc.offset(LatLng(h.lat, h.lng), radius, deg);

      // leg A->via
      final alts1 = await _fetchOsrm(a, via);
      final cand1 = _pickBest(_scoreRoutes(alts1, haz)); // safe leg only
      if (cand1 == null) continue;

      // leg via->B
      final alts2 = await _fetchOsrm(via, b);
      final cand2 = _pickBest(_scoreRoutes(alts2, haz)); // safe leg only
      if (cand2 == null) continue;

      final cand = _RouteCandidate(
        points: [...cand1.points, ...cand2.points],
        meters: cand1.meters + cand2.meters,
        seconds: cand1.seconds + cand2.seconds,
        hits: cand1.hits + cand2.hits,
        hardHits: 0,
      );
      if (best == null || cand.seconds < best.seconds) best = cand;
    }
    return best;
  }

  // ---------- existing generic detour & scoring ----------

  Future<_RouteCandidate?> _bestDirect(
      LatLng a,
      LatLng b,
      List<_Hazard> haz,
      ) async {
    try {
      final list = await _fetchOsrm(a, b);
      if (list.isEmpty) return null;
      return _pickBest(_scoreRoutes(list, haz));
    } catch (_) {
      return null;
    }
  }

  Future<_RouteCandidate?> _bestDetour(
      LatLng a,
      LatLng b,
      List<_Hazard> haz,
      List<double> radii,
      List<double> angles,
      ) async {
    final calc = Distance();
    final br = _bearing(a, b);
    _RouteCandidate? best;
    for (final r in radii) {
      for (final d in angles) {
        final via = calc.offset(a, r, br + d);
        if (_nearAnyHard(via, haz)) continue;

        final leg1 = await _bestDirect(a, via, haz);
        if (leg1 == null || leg1.hardHits > 0) continue;

        final leg2 = await _bestDirect(via, b, haz);
        if (leg2 == null || leg2.hardHits > 0) continue;

        final cand = _RouteCandidate(
          points: [...leg1.points, ...leg2.points],
          meters: leg1.meters + leg2.meters,
          seconds: leg1.seconds + leg2.seconds,
          hits: leg1.hits + leg2.hits,
          hardHits: leg1.hardHits + leg2.hardHits,
        );
        if (best == null || _isBetter(cand, best)) best = cand;
        if (cand.hardHits == 0 && cand.hits == 0) return cand; // perfect
      }
    }
    return best;
  }

  Future<List<List<LatLng>>> _fetchOsrm(LatLng a, LatLng b) async {
    final uri = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving'
          '/${a.longitude},${a.latitude};${b.longitude},${b.latitude}'
          '?overview=simplified&geometries=geojson&alternatives=3&steps=false',
    );
    final res = await http.get(uri).timeout(kOsrmTimeout);
    if (res.statusCode != 200) return const [];
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    final routes = (j['routes'] as List).cast<Map<String, dynamic>>();
    final out = <List<LatLng>>[];
    for (final r in routes) {
      final coords = (r['geometry']['coordinates'] as List);
      final pts = <LatLng>[];
      for (final p in coords) {
        pts.add(LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble()));
      }
      out.add(pts);
    }
    return out;
  }

  List<_RouteCandidate> _scoreRoutes(
      List<List<LatLng>> routes,
      List<_Hazard> haz,
      ) {
    final calc = Distance();
    final out = <_RouteCandidate>[];

    for (final raw in routes) {
      final pts = _densify(raw, kDensifyStepM);
      if (pts.length < 2) continue;

      int soft = 0, hard = 0;
      double acc = 0.0, meters = 0.0, seconds = 0.0;

      // simple speed model for ETA
      const double assumedKph = 30;
      for (int i = 1; i < pts.length; i++) {
        final seg = calc.as(LengthUnit.Meter, pts[i - 1], pts[i]);
        acc += seg;
        meters += seg;
        seconds += (seg / 1000.0) / (assumedKph / 60.0) * 60.0;
        if (acc < kIgnoreNearStartM) continue;

        for (final h in haz) {
          final d = calc.as(LengthUnit.Meter, pts[i], LatLng(h.lat, h.lng));
          if (d < kHazardRadiusM) {
            if (h.hard) {
              hard++;
            } else {
              soft++;
            }
            break;
          }
        }
      }

      out.add(
        _RouteCandidate(
          points: pts,
          meters: meters,
          seconds: seconds,
          hits: soft,
          hardHits: hard,
        ),
      );
    }
    return out;
  }

  // keep hard hazards always; soft within corridor
  List<_Hazard> _corridorKeepHard(
      LatLng a,
      LatLng b,
      List<_Hazard> list,
      double corridorM,
      ) {
    if (list.isEmpty) return const [];
    final calc = Distance();
    final samples = <LatLng>[];
    const n = 10;
    for (int i = 0; i <= n; i++) {
      final t = i / n;
      samples.add(
        LatLng(
          a.latitude + (b.latitude - a.latitude) * t,
          a.longitude + (b.longitude - a.longitude) * t,
        ),
      );
    }
    bool near(_Hazard h) {
      for (final s in samples) {
        if (calc.as(LengthUnit.Meter, s, LatLng(h.lat, h.lng)) <= corridorM) {
          return true;
        }
      }
      return false;
    }

    return list.where((h) => h.hard || near(h)).toList();
  }

  static List<LatLng> _densify(List<LatLng> pts, double stepM) {
    if (pts.length < 2) return pts;
    final calc = Distance();
    final out = <LatLng>[];
    for (int i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      out.add(a);
      final dist = calc.as(LengthUnit.Meter, a, b);
      if (dist > stepM) {
        final steps = (dist / stepM).floor();
        for (int s = 1; s <= steps; s++) {
          final t = s / (steps + 1);
          out.add(
            LatLng(
              a.latitude + (b.latitude - a.latitude) * t,
              a.longitude + (b.longitude - a.longitude) * t,
            ),
          );
        }
      }
    }
    out.add(pts.last);
    return out;
  }

  _RouteCandidate? _pickBest(List<_RouteCandidate> list) {
    if (list.isEmpty) return null;
    list.sort((a, b) {
      if (a.hardHits != b.hardHits) return a.hardHits.compareTo(b.hardHits);
      if (a.hits != b.hits) return a.hits.compareTo(b.hits);
      return a.seconds.compareTo(b.seconds);
    });
    return list.first.hardHits > 0 ? null : list.first;
  }

  bool _isBetter(_RouteCandidate a, _RouteCandidate b) {
    if (a.hardHits != b.hardHits) return a.hardHits < b.hardHits;
    if (a.hits != b.hits) return a.hits < b.hits;
    return a.seconds < b.seconds;
  }

  _RouteCandidate? _better(_RouteCandidate? a, _RouteCandidate? b) {
    if (a == null) return b;
    if (b == null) return a;
    return _isBetter(a, b) ? a : b;
  }

  List<LatLng> _trimStartUnsafe(List<LatLng> pts, List<_Hazard> haz) {
    if (pts.length < 2) return pts;
    int i = 0;
    while (i < pts.length && _nearAnyHard(pts[i], haz)) i++;
    if (i == 0 || i >= pts.length - 1) return pts;
    return [pts[i - 1], ...pts.sublist(i)];
  }

  bool _nearAnyHard(LatLng p, List<_Hazard> haz) {
    final calc = Distance();
    for (final h in haz) {
      if (!h.hard) continue;
      if (calc.as(LengthUnit.Meter, p, LatLng(h.lat, h.lng)) < kHazardRadiusM) {
        return true;
      }
    }
    return false;
  }

  void _updateDangerFlag() {
    final u = _user;
    if (u == null) return;
    final calc = Distance();
    bool hit = false;
    for (final c in [
      ..._segCenters,
      ..._siteCenters,
      if (_deviceHazFromWeather != null)
        LatLng(_deviceHazFromWeather!.lat, _deviceHazFromWeather!.lng),
    ]) {
      if (calc.as(LengthUnit.Meter, c, u) < kHazardRadiusM) {
        hit = true;
        break;
      }
    }
    if (hit != _inDanger) setState(() => _inDanger = hit);
  }

  double _bearing(LatLng a, LatLng b) {
    double _deg2rad(double d) => d * (math.pi / 180.0);
    double _rad2deg(double r) => r * (180.0 / math.pi);
    final dLon = _deg2rad(b.longitude - a.longitude);
    final lat1 = _deg2rad(a.latitude), lat2 = _deg2rad(b.latitude);
    final y = math.sin(dLon) * math.cos(lat2);
    final x =
        math.cos(lat1) * math.sin(lat2) -
            math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
    var brng = _rad2deg(math.atan2(y, x));
    if (brng < 0) brng += 360.0;
    return brng;
  }

  // ----- UI -----

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);

    final markers = <Marker>[
      if (_gps != null)
        Marker(
          point: LatLng(_gps!.lat, _gps!.lng),
          width: 44,
          height: 44,
          child: const Icon(
            Icons.radio_button_checked,
            color: Colors.blueAccent,
            size: 28,
          ),
        ),
      if (_user != null)
        Marker(
          point: _user!,
          width: 44,
          height: 44,
          child: const Icon(
            Icons.person_pin_circle,
            color: Colors.teal,
            size: 34,
          ),
        ),
      if (_dest != null)
        Marker(
          point: _dest!,
          width: 44,
          height: 44,
          child: const Icon(Icons.flag, color: Colors.redAccent, size: 30),
        ),
      // hazard labels
      for (final h in _hazards)
        if (_showLabel(h))
          Marker(
            point: LatLng(h.lat, h.lng),
            width: 280,
            height: 36,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(.12),
                border: Border.all(color: Colors.red),
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(blurRadius: 6, color: Color(0x22000000)),
                ],
              ),
              child: Text(
                '${h.name.isEmpty ? "Flooded segment" : h.name}: NOT PASSABLE',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.red,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
    ];

    // device circles, never around the user
    final u = _user;
    final showCenters =
    [
      ..._segCenters,
      ..._siteCenters,
      if (_deviceHazFromWeather != null)
        LatLng(_deviceHazFromWeather!.lat, _deviceHazFromWeather!.lng),
    ].where((c) {
      if (u == null) return true;
      final d = Distance().as(LengthUnit.Meter, c, u);
      return d > (kHazardRadiusM + kHideCircleNearUser);
    }).toList();

    final circles = <CircleMarker>[
      ...showCenters.map(
            (c) => CircleMarker(
          point: c,
          useRadiusInMeter: true,
          radius: kHazardRadiusM,
          color: Colors.red.withAlpha((0.18 * 255).round()),
          borderStrokeWidth: 1.5,
        ),
      ),
    ];

    // showFab is now only for the reroute button
    final showFab = _user != null || _gps != null;

    return MediaQuery(
      data: mq.copyWith(textScaler: const TextScaler.linear(0.85)),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Live Map', style: TextStyle(color: Colors.white)),
          backgroundColor: kNavy,
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        drawer: const FloodNavDrawer(),
        body: Stack(
          children: [
            FlutterMap(
              mapController: _mapCtl,
              options: MapOptions(
                initialCenter: _initialCenter,
                initialZoom: _initialZoom,
                interactionOptions: const InteractionOptions(
                  enableMultiFingerGestureRace: true,
                ),
                onLongPress: (tapPos, latlng) => _setDestination(latlng),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.floodnav.app',
                  maxZoom: 19,
                  minZoom: 3,
                  retinaMode: MediaQuery.of(context).devicePixelRatio > 1.2,
                ),
                CircleLayer(circles: circles),
                MarkerLayer(markers: markers),
                PolylineLayer(
                  polylines: [
                    if (_route.isNotEmpty)
                      Polyline(
                        points: _route,
                        strokeWidth: 5,
                        color: _inDanger ? Colors.orange : Colors.indigo,
                      ),
                  ],
                ),
              ],
            ),

            // Top-left HUD
            Positioned(
              left: 12,
              top: 12,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: mq.size.width - 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StreamBuilder<String?>(
                      stream: _floodStatusStream,
                      builder: (context, snap) => _RoadStatusPill(
                        floodStatus: (snap.data ?? '').toString(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const _HintPill(text: 'Long-press to set destination'),
                  ],
                ),
              ),
            ),

            // OSM attribution
            const Positioned(
              left: 8,
              bottom: 8,
              child: Opacity(opacity: 0.85, child: _OsmAttribution()),
            ),

            // Bottom info card
            Positioned(
              left: 12,
              right: 180, // Always leave space for the FABs
              bottom: 110, // Always leave space for the FABs
              child: _InfoCard(
                child: _dest == null
                    ? Row(
                  children: const [
                    Icon(Icons.info_outline, color: Colors.black45),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Set a destination to compute a route.',
                      ),
                    ),
                  ],
                )
                    : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.alt_route, color: kNavy),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Route to destination',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (_routeMeters != null)
                                Text(
                                  _fmt(_routeMeters!, _routeSeconds),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Colors.black54,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        _ActionChip(
                          icon: Icons.refresh,
                          label: 'Recompute',
                          onTap: _onReroutePressed,
                        ),
                        _ActionChip(
                          icon: Icons.close,
                          label: 'Clear',
                          onTap: () {
                            setState(() {
                              _dest = null;
                              _route.clear();
                              _routeMeters = null;
                              _routeSeconds = null;
                            });
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Reroute FAB (unique tag)
            if (showFab)
              Positioned(
                right: 16,
                bottom: 184,
                child: FloatingActionButton.small(
                  heroTag: 'reroute_fab',
                  backgroundColor: kNavy,
                  onPressed: _onReroutePressed,
                  tooltip: 'Reroute',
                  child: const Icon(Icons.refresh, color: Colors.white),
                ),
              ),
          ],
        ),

        // Center-on-me FAB (unique tag)
        floatingActionButton: FloatingActionButton.extended(
          heroTag: 'center_fab',
          onPressed: () async {
            // If we already have the user's location, just center on it.
            // Otherwise, trigger the function to request permission and get it.
            if (_user != null) {
              _mapCtl.move(_user!, 16);
            } else {
              await _initLocation();
            }
          },
          icon: Icon(
            _user == null ? Icons.my_location : Icons.center_focus_strong,
            color: Colors.white,
          ),
          label: Text(
            _user == null ? 'Find my location' : 'Center on me',
            style: const TextStyle(fontSize: 12, color: Colors.white),
          ),
          backgroundColor: kNavy,
        ),
      ),
    );
  }

  bool _showLabel(_Hazard h) {
    final u = _user;
    if (u == null) return true;
    return Distance().as(LengthUnit.Meter, u, LatLng(h.lat, h.lng)) >
        (kHazardRadiusM + kHideCircleNearUser);
  }

  // utils
  String _fmt(double meters, double? seconds) {
    final km = meters / 1000.0;
    final mins = seconds == null ? null : (seconds / 60.0);
    final d = km >= 1
        ? '${km.toStringAsFixed(1)} km'
        : '${meters.toStringAsFixed(0)} m';
    final t = mins == null ? '' : ' • ${mins.toStringAsFixed(0)} min';
    return '$d$t';
  }

  double? _toD(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }

  List<String> get _routeHazardNames {
    if (_route.isEmpty) return const [];
    final calc = Distance();
    final names = <String>{};
    for (final h in _hazards) {
      for (final p in _route) {
        if (calc.as(LengthUnit.Meter, LatLng(h.lat, h.lng), p) <
            kHazardRadiusM) {
          names.add(
            (h.name.isEmpty ? 'Flooded segment' : h.name) +
                (h.hard ? ' (CRITICAL)' : ''),
          );
          break;
        }
      }
    }
    return names.toList();
  }

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

// UI atoms
class _HintPill extends StatelessWidget {
  final String text;
  const _HintPill({required this.text});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      boxShadow: const [BoxShadow(blurRadius: 8, color: Color(0x22000000))],
    ),
    child: Text(text, style: const TextStyle(fontSize: 10)),
  );
}

class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(999),
    child: Ink(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F5FF),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x220D1D50)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: kNavy),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 10),
            ),
          ),
        ],
      ),
    ),
  );
}

class _InfoCard extends StatelessWidget {
  final Widget child;
  const _InfoCard({required this.child});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: const [
        BoxShadow(
          blurRadius: 16,
          color: Color(0x33000000),
          offset: Offset(0, 8),
        ),
      ],
    ),
    child: child,
  );
}

class _OsmAttribution extends StatelessWidget {
  const _OsmAttribution();
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      boxShadow: const [BoxShadow(blurRadius: 8, color: Color(0x22000000))],
    ),
    child: const Padding(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Text(
        '© OpenStreetMap contributors',
        style: TextStyle(fontSize: 8),
      ),
    ),
  );
}

class _RoadStatusPill extends StatelessWidget {
  final String floodStatus;
  const _RoadStatusPill({required this.floodStatus});
  @override
  Widget build(BuildContext context) {
    final fs = floodStatus.toUpperCase().trim();
    String label;
    Color color;
    IconData icon;
    if (fs.contains('CRITICAL') ||
        fs.contains('DANGER') ||
        fs.contains('RED') ||
        fs.contains('NOT PASSABLE')) {
      label = 'NOT PASSABLE';
      color = Colors.red;
      icon = Icons.block;
    } else if (fs.contains('ALERT') ||
        fs.contains('WATCH') ||
        fs.contains('ORANGE') ||
        fs.contains('YELLOW') ||
        fs.contains('CAUTION')) {
      label = 'USE CAUTION';
      color = Colors.orange;
      icon = Icons.warning_amber_rounded;
    } else if (fs.contains('SAFE') ||
        fs.contains('OPEN') ||
        fs.contains('GREEN') ||
        fs.contains('NORMAL')) {
      label = 'PASSABLE';
      color = Colors.green;
      icon = Icons.check_circle_outline;
    } else {
      label = floodStatus.isEmpty ? 'UNKNOWN' : floodStatus;
      color = Colors.blueGrey;
      icon = Icons.info_outline;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withAlpha((0.12 * 255).round()),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color),
        boxShadow: const [BoxShadow(blurRadius: 8, color: Color(0x22000000))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 6),
          Text(
            'Road: $label',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

// models
class _GpsNow {
  final double lat, lng;
  final double? alt;
  final int? sats;
  final DateTime? ts;
  _GpsNow({required this.lat, required this.lng, this.alt, this.sats, this.ts});
  static _GpsNow fromMap(Map data) {
    double toD2(dynamic v) =>
        v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0.0;
    DateTime? ts;
    final rawTs = data['Timestamp'] ?? data['timestamp'];
    if (rawTs is int) {
      ts = DateTime.fromMillisecondsSinceEpoch(rawTs);
    } else if (rawTs is String) {
      final norm = rawTs.contains('T') ? rawTs : rawTs.replaceFirst(' ', 'T');
      ts = DateTime.tryParse(norm);
    }
    return _GpsNow(
      lat: toD2(data['lat']),
      lng: toD2(data['lng']),
      alt: (data['alt_m'] == null) ? null : toD2(data['alt_m']),
      sats: data['satellites'] is int
          ? data['satellites'] as int
          : int.tryParse('${data['satellites']}'),
      ts: ts,
    );
  }
}

class _Hazard {
  final double lat, lng;
  final String name;
  final bool hard;
  _Hazard({
    required this.lat,
    required this.lng,
    required this.name,
    required this.hard,
  });
}

class _RouteCandidate {
  final List<LatLng> points;
  final double meters;
  final double seconds;
  final int hits;
  final int hardHits;
  _RouteCandidate({
    required this.points,
    required this.meters,
    required this.seconds,
    required this.hits,
    required this.hardHits,
  });
}