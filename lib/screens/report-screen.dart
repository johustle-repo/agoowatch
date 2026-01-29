import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flood_nav/widgets/drawer-side.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';

const kNavy = Color(0xFF0D1D50);
const Duration kHttpTimeout = Duration(seconds: 5);

// 🌐 Cloudinary credentials
const String kCloudinaryCloudName = 'didyq7eg6';
const String kCloudinaryUploadPreset = 'didyq7eg6';

enum ReportStatus { passable, caution, notPassable }

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage>
    with SingleTickerProviderStateMixin {
  final _db = FirebaseDatabase.instance;
  final _note = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  File? _photoFile;
  ReportStatus _status = ReportStatus.notPassable;
  bool _busy = false;
  LatLng? _here;
  String? _roadName;
  ReportStatus? _filter;

  @override
  void initState() {
    super.initState();
    _requestPermissions();
    _ensureLocation();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  // ---------- Permissions ----------
  Future<void> _requestPermissions() async {
    final statuses = await [
      Permission.location,
      Permission.camera,
      Permission.photos,
      Permission.storage,
    ].request();

    if (statuses[Permission.location]!.isDenied) {
      _toast('Please allow location permission to file reports.');
    }
  }

  // ---------- Location + reverse geocode ----------
  Future<void> _ensureLocation() async {
    try {
      final sv = await Geolocator.isLocationServiceEnabled();
      if (!sv) {
        _toast('Enable location to file a report.');
        return;
      }

      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        _toast('Location permission denied.');
        return;
      }

      final p = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      final here = LatLng(p.latitude, p.longitude);
      setState(() => _here = here);
      _reverseRoad(here);
    } catch (e) {
      _toast('Location error: $e');
    }
  }

  Future<void> _reverseRoad(LatLng p) async {
    try {
      final uri = Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?lat=${p.latitude}&lon=${p.longitude}&format=jsonv2&zoom=18&addressdetails=1');
      final res = await http
          .get(uri, headers: {'User-Agent': 'FloodNav/1.0 (reports)'})
          .timeout(kHttpTimeout);
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        final addr = (j['address'] as Map?) ?? {};
        final road = (addr['road'] ??
            addr['pedestrian'] ??
            addr['footway'] ??
            addr['path'] ??
            j['name'] ??
            '')
            .toString();
        setState(() => _roadName = road.isEmpty ? 'Unnamed road' : road);
      }
    } catch (_) {}
  }

  // ---------- Image picker ----------
  Future<void> _pickImage(ImageSource source) async {
    final status = source == ImageSource.camera
        ? await Permission.camera.request()
        : await Permission.photos.request();

    if (!status.isGranted) {
      _toast('Permission denied for ${source.name}.');
      return;
    }

    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (picked == null) return;
      setState(() {
        _photoFile = File(picked.path);
      });
    } catch (e) {
      _toast('Failed to pick image: $e');
    }
  }

  void _clearImage() {
    setState(() => _photoFile = null);
  }

  // ---------- Cloudinary upload ----------
  Future<String> _uploadToCloudinary(File file) async {
    final uri = Uri.parse(
        'https://api.cloudinary.com/v1_1/$kCloudinaryCloudName/image/upload');
    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = kCloudinaryUploadPreset
      ..files.add(await http.MultipartFile.fromPath('file', file.path));

    final streamed = await request.send();
    final res = await http.Response.fromStream(streamed);

    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception('Cloudinary upload failed: ${res.statusCode}');
    }

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final url = data['secure_url']?.toString();
    if (url == null || url.isEmpty) {
      throw Exception('No secure_url found in response.');
    }
    return url;
  }

  // ---------- Submit ----------
  Future<void> _submit() async {
    if (_here == null) {
      _toast('No location yet. Try again.');
      return;
    }

    setState(() => _busy = true);
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid ?? 'anonymous';
      final ref = _db.ref('reports').push();
      final nowMs = DateTime.now().millisecondsSinceEpoch;

      String? imageUrl;
      if (_photoFile != null) {
        imageUrl = await _uploadToCloudinary(_photoFile!);
      }

      final payload = {
        'id': ref.key,
        'uid': uid,
        'status': _status.name.toUpperCase(),
        'note': _note.text.trim(),
        'lat': _here!.latitude,
        'lng': _here!.longitude,
        'road': _roadName ?? '',
        'ts': nowMs,
        'imageUrl': imageUrl ?? '',
      };

      await ref.set(payload);

      if (ref.key != null) {
        await FirebaseFirestore.instance
            .collection('reports')
            .doc(ref.key)
            .set(payload);
      }

      _note.clear();
      _photoFile = null;
      _toast('Report submitted successfully.');
    } catch (e) {
      _toast('Submit failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------- Stream recent ----------
  Stream<List<_Report>> get _reportsStream {
    final q = _db.ref('reports').orderByChild('ts').limitToLast(100);
    return q.onValue.map((e) {
      final v = e.snapshot.value;
      final out = <_Report>[];
      if (v is Map) {
        for (final ent in v.entries) {
          final m = ent.value as Map? ?? {};
          final r = _Report.fromMap(m);
          if (_filter == null || r.status == _filter) {
            out.add(r);
          }
        }
        out.sort((a, b) => b.ts.compareTo(a.ts));
      }
      return out;
    });
  }

  // ---------- UI ----------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title:
        const Text('Reports', style: TextStyle(color: Colors.white)),
        backgroundColor: kNavy,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            tooltip: 'Use my location',
            onPressed: _ensureLocation,
            icon: const Icon(Icons.my_location),
          ),
        ],
      ),
      drawer: FloodNavDrawer(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              child: Padding(
                padding: const EdgeInsets.all(14.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Quick Report',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, children: [
                      _StatusChip(
                        label: 'Passable',
                        selected: _status == ReportStatus.passable,
                        color: Colors.green,
                        onTap: () =>
                            setState(() => _status = ReportStatus.passable),
                      ),
                      _StatusChip(
                        label: 'Use Caution',
                        selected: _status == ReportStatus.caution,
                        color: Colors.orange,
                        onTap: () =>
                            setState(() => _status = ReportStatus.caution),
                      ),
                      _StatusChip(
                        label: 'NOT PASSABLE',
                        selected: _status == ReportStatus.notPassable,
                        color: Colors.red,
                        onTap: () =>
                            setState(() => _status = ReportStatus.notPassable),
                      ),
                    ]),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _note,
                      maxLines: 3,
                      decoration: const InputDecoration(
                          labelText: 'Optional note',
                          hintText: 'e.g., knee-deep, strong current'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _showPickerOptions(context),
                          icon:
                          const Icon(Icons.photo_camera_outlined),
                          label: const Text('Add Photo'),
                        ),
                        const SizedBox(width: 8),
                        if (_photoFile != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              _photoFile!,
                              width: 50,
                              height: 50,
                              fit: BoxFit.cover,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _busy ? null : _submit,
                      icon: const Icon(Icons.send),
                      label: const Text('Submit report'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            StreamBuilder<List<_Report>>(
              stream: _reportsStream,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const CircularProgressIndicator();
                }
                final items = snap.data ?? [];
                if (items.isEmpty) {
                  return const Text('No reports yet.');
                }
                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  itemBuilder: (c, i) => _ReportTile(
                    rep: items[i],
                    here: _here,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showPickerOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take photo'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }
}

// ---------- Model ----------
class _Report {
  final String id, uid, note, road, imageUrl;
  final double lat, lng;
  final DateTime ts;
  final ReportStatus status;

  _Report({
    required this.id,
    required this.uid,
    required this.status,
    required this.note,
    required this.lat,
    required this.lng,
    required this.road,
    required this.ts,
    required this.imageUrl,
  });

  factory _Report.fromMap(Map m) {
    ReportStatus parse(String s) {
      final up = s.toUpperCase();
      if (up.contains('CAUTION')) return ReportStatus.caution;
      if (up.contains('NOT')) return ReportStatus.notPassable;
      return ReportStatus.passable;
    }

    double toD(v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0.0;

    DateTime toTs(v) => v is int
        ? DateTime.fromMillisecondsSinceEpoch(v)
        : DateTime.tryParse('$v') ?? DateTime.now();

    return _Report(
      id: '${m['id']}',
      uid: '${m['uid']}',
      status: parse('${m['status']}'),
      note: '${m['note']}',
      lat: toD(m['lat']),
      lng: toD(m['lng']),
      road: '${m['road']}',
      ts: toTs(m['ts']),
      imageUrl: '${m['imageUrl'] ?? ''}',
    );
  }
}

// ---------- Widgets ----------
class _StatusChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  const _StatusChip(
      {required this.label,
        required this.selected,
        required this.color,
        required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: color.withOpacity(.2),
      labelStyle:
      TextStyle(color: selected ? color : Colors.black87),
      onSelected: (_) => onTap(),
    );
  }
}

class _ReportTile extends StatelessWidget {
  final _Report rep;
  final LatLng? here;
  const _ReportTile({required this.rep, required this.here});

  @override
  Widget build(BuildContext context) {
    final c = rep.status == ReportStatus.passable
        ? Colors.green
        : rep.status == ReportStatus.caution
        ? Colors.orange
        : Colors.red;
    return Card(
      child: ListTile(
        leading: rep.imageUrl.isNotEmpty
            ? ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Image.network(rep.imageUrl,
              width: 50, height: 50, fit: BoxFit.cover),
        )
            : Icon(Icons.warning, color: c),
        title: Text(rep.road.isEmpty ? 'Unnamed road' : rep.road),
        subtitle: Text(rep.note.isEmpty ? 'No note' : rep.note),
        trailing: Text(
          '${rep.ts.hour}:${rep.ts.minute.toString().padLeft(2, '0')}',
          style: const TextStyle(fontSize: 10),
        ),
      ),
    );
  }
}
