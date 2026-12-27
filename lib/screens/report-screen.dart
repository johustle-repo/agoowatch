import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flood_nav/widgets/responsive_app_shell.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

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

  XFile? _photo;
  Uint8List? _photoBytes;
  ReportStatus _status = ReportStatus.notPassable;
  bool _busy = false;
  LatLng? _here;
  String? _roadName;
  ReportStatus? _filter;

  @override
  void initState() {
    super.initState();
    _ensureLocation();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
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
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!mounted) return;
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
        'https://nominatim.openstreetmap.org/reverse?lat=${p.latitude}&lon=${p.longitude}&format=jsonv2&zoom=18&addressdetails=1',
      );
      final res = await http
          .get(uri, headers: {'User-Agent': 'FloodNav/1.0 (reports)'})
          .timeout(kHttpTimeout);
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
        if (!mounted) return;
        setState(() => _roadName = road.isEmpty ? 'Unnamed road' : road);
      }
    } catch (_) {}
  }

  // ---------- Image picker ----------
  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        throw Exception('The selected image is empty.');
      }
      if (!mounted) return;
      setState(() {
        _photo = picked;
        _photoBytes = bytes;
      });
    } catch (e) {
      _toast('Failed to pick image: $e');
    }
  }

  void _clearImage() {
    setState(() {
      _photo = null;
      _photoBytes = null;
    });
  }

  // ---------- Cloudinary upload ----------
  Future<String> _uploadToCloudinary(XFile file, Uint8List bytes) async {
    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$kCloudinaryCloudName/image/upload',
    );
    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = kCloudinaryUploadPreset
      ..files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: file.name),
      );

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
      if (_photo != null && _photoBytes != null) {
        imageUrl = await _uploadToCloudinary(_photo!, _photoBytes!);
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

      if (!mounted) return;
      _note.clear();
      _photo = null;
      _photoBytes = null;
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
    return ResponsiveAppShell(
      title: 'Community reports',
      subtitle: 'Share road observations and view administrator reviews',
      currentRoute: '/reports',
      fullBleed: true,
      actions: [
        IconButton(
          tooltip: 'Refresh my location',
          onPressed: _ensureLocation,
          icon: const Icon(Icons.my_location_rounded),
        ),
      ],
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          final content = wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 370, child: _buildReportForm()),
                    const SizedBox(width: 20),
                    Expanded(child: _buildReportsFeed()),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildReportForm(),
                    const SizedBox(height: 20),
                    _buildReportsFeed(),
                  ],
                );

          return SingleChildScrollView(
            padding: EdgeInsets.all(wide ? 28 : 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: content,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildReportForm() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Report a road condition',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
            ),
            const SizedBox(height: 5),
            Text(
              'Your update helps nearby travelers choose a safer route.',
              style: TextStyle(color: Colors.blueGrey.shade600, height: 1.4),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _here == null
                    ? const Color(0xFFFFF7E6)
                    : const Color(0xFFEAF8F0),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    _here == null
                        ? Icons.location_searching
                        : Icons.location_on,
                    color: _here == null
                        ? Colors.orange.shade800
                        : Colors.green.shade700,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _here == null
                          ? 'Finding your location…'
                          : (_roadName ?? 'Location found'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh location',
                    onPressed: _busy ? null : _ensureLocation,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Road status',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _StatusChip(
                  label: 'Passable',
                  selected: _status == ReportStatus.passable,
                  color: Colors.green,
                  onTap: () => setState(() => _status = ReportStatus.passable),
                ),
                _StatusChip(
                  label: 'Use caution',
                  selected: _status == ReportStatus.caution,
                  color: Colors.orange,
                  onTap: () => setState(() => _status = ReportStatus.caution),
                ),
                _StatusChip(
                  label: 'Not passable',
                  selected: _status == ReportStatus.notPassable,
                  color: Colors.red,
                  onTap: () =>
                      setState(() => _status = ReportStatus.notPassable),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _note,
              minLines: 3,
              maxLines: 5,
              maxLength: 240,
              decoration: const InputDecoration(
                labelText: 'What can travelers expect?',
                hintText: 'Example: ankle-deep water, slow traffic',
                alignLabelWithHint: true,
              ),
            ),
            if (_photo != null && _photoBytes != null) ...[
              const SizedBox(height: 4),
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      _photoBytes!,
                      width: double.infinity,
                      height: 150,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: IconButton.filled(
                      tooltip: 'Remove photo',
                      onPressed: _busy ? null : _clearImage,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _showPickerOptions(context),
              icon: const Icon(Icons.add_a_photo_outlined),
              label: Text(
                _photo == null ? 'Add supporting photo' : 'Replace photo',
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _busy || _here == null ? null : _submit,
              icon: _busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.campaign_rounded),
              label: Text(_busy ? 'Submitting…' : 'Share road update'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportsFeed() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Latest community updates',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Most recent reports appear first',
                    style: TextStyle(color: Colors.blueGrey),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Refresh location',
              onPressed: _ensureLocation,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChip(
                label: 'All',
                selected: _filter == null,
                onTap: () => setState(() => _filter = null),
              ),
              _FilterChip(
                label: 'Passable',
                selected: _filter == ReportStatus.passable,
                onTap: () => setState(() => _filter = ReportStatus.passable),
              ),
              _FilterChip(
                label: 'Caution',
                selected: _filter == ReportStatus.caution,
                onTap: () => setState(() => _filter = ReportStatus.caution),
              ),
              _FilterChip(
                label: 'Blocked',
                selected: _filter == ReportStatus.notPassable,
                onTap: () => setState(() => _filter = ReportStatus.notPassable),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        StreamBuilder<List<_Report>>(
          stream: _reportsStream,
          builder: (context, snap) {
            if (snap.hasError) {
              return const _FeedMessage(
                icon: Icons.cloud_off_rounded,
                title: 'Reports unavailable',
                subtitle: 'Check your connection and try again.',
              );
            }
            if (snap.connectionState == ConnectionState.waiting) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(child: CircularProgressIndicator()),
                ),
              );
            }
            final items = snap.data ?? [];
            if (items.isEmpty) {
              return _FeedMessage(
                icon: Icons.inbox_outlined,
                title: _filter == null
                    ? 'No reports yet'
                    : 'No matching reports',
                subtitle: _filter == null
                    ? 'Be the first to share a road update.'
                    : 'Try another status filter.',
              );
            }
            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _ReportTile(rep: items[i], here: _here),
            );
          },
        ),
      ],
    );
  }

  void _showPickerOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}

// ---------- Model ----------
class _Report {
  final String reviewStatus, reviewNote;
  final String id, uid, note, road, imageUrl;
  final double lat, lng;
  final DateTime ts;
  final ReportStatus status;

  _Report({
    this.reviewStatus = 'pending',
    this.reviewNote = '',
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
      reviewStatus: '${m['reviewStatus'] ?? 'pending'}',
      reviewNote: '${m['reviewNote'] ?? ''}',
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
  const _StatusChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: color.withValues(alpha: .2),
      labelStyle: TextStyle(color: selected ? color : Colors.black87),
      onSelected: (_) => onTap(),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _FeedMessage extends StatelessWidget {
  const _FeedMessage({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 38),
        child: Column(
          children: [
            Icon(icon, size: 34, color: Colors.blueGrey.shade400),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.blueGrey.shade600),
            ),
          ],
        ),
      ),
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
    final distance = here == null
        ? null
        : const Distance().as(
            LengthUnit.Kilometer,
            here!,
            LatLng(rep.lat, rep.lng),
          );
    final statusLabel = rep.status == ReportStatus.passable
        ? 'PASSABLE'
        : rep.status == ReportStatus.caution
        ? 'USE CAUTION'
        : 'NOT PASSABLE';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: rep.imageUrl.isNotEmpty
                  ? Image.network(
                      rep.imageUrl,
                      width: 76,
                      height: 76,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _ReportIcon(color: c),
                    )
                  : _ReportIcon(color: c),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          rep.road.isEmpty ? 'Unnamed road' : rep.road,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: c.withValues(alpha: .12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            color: c,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    rep.note.isEmpty
                        ? 'No additional details provided.'
                        : rep.note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.blueGrey.shade700,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    'Admin review: ${rep.reviewStatus}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (rep.reviewNote.isNotEmpty)
                    Text(rep.reviewNote, style: const TextStyle(fontSize: 11)),
                  Text(
                    '${_relativeTime(rep.ts)}${distance == null ? '' : '  •  ${distance.toStringAsFixed(1)} km away'}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.blueGrey.shade500,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _relativeTime(DateTime time) {
    final elapsed = DateTime.now().difference(time);
    if (elapsed.isNegative || elapsed.inMinutes < 1) return 'Just now';
    if (elapsed.inMinutes < 60) return '${elapsed.inMinutes}m ago';
    if (elapsed.inHours < 24) return '${elapsed.inHours}h ago';
    if (elapsed.inDays < 7) return '${elapsed.inDays}d ago';
    return '${time.month}/${time.day}/${time.year}';
  }
}

class _ReportIcon extends StatelessWidget {
  const _ReportIcon({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      height: 76,
      color: color.withValues(alpha: .10),
      alignment: Alignment.center,
      child: Icon(Icons.water_rounded, color: color, size: 30),
    );
  }
}
