import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import '../../auths/role_access.dart';
import '../../widgets/responsive_app_shell.dart';
import '../home-screen.dart';
import '../devices.dart';
import '../map-page.dart';
import 'admin_views.dart';

class AdminPage extends StatelessWidget {
  const AdminPage({super.key});
  @override
  Widget build(BuildContext context) {
    if (FirebaseAuth.instance.currentUser == null) {
      return const AccessMessage(message: 'Sign in to continue.');
    }
    return const RoleAccess(member: HomePage(), admin: _AdminWorkspace());
  }
}

class _AdminWorkspace extends StatefulWidget {
  const _AdminWorkspace();
  @override
  State<_AdminWorkspace> createState() => _AdminWorkspaceState();
}

class _AdminWorkspaceState extends State<_AdminWorkspace> {
  int _section = 0;
  bool _busy = false, _usersLoading = false;
  String? _nextPage, _usersError;
  final List<Map<String, dynamic>> _users = [];
  late final Stream<DatabaseEvent> _reports = FirebaseDatabase.instance
      .ref('reports')
      .orderByChild('ts')
      .limitToLast(100)
      .onValue;
  late final Stream<DatabaseEvent> _sites = FirebaseDatabase.instance
      .ref('sites')
      .onValue;
  late final Stream<DatabaseEvent> _segments = FirebaseDatabase.instance
      .ref('segments')
      .onValue;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _advisories =
      FirebaseFirestore.instance
          .collection('advisories')
          .orderBy('updatedAt', descending: true)
          .limit(50)
          .snapshots();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _audit =
      FirebaseFirestore.instance
          .collection('admin_audit')
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots();

  late final _profiles = FirebaseFirestore.instance
      .collection('users')
      .limit(100)
      .snapshots();
  bool get _operationsDisabled => _busy || _usersLoading || _usersError != null;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<Map<String, dynamic>> _call(Map<String, dynamic> data) async {
    final result = await FirebaseFunctions.instance
        .httpsCallable(
          'adminAction',
          options: HttpsCallableOptions(timeout: const Duration(seconds: 12)),
        )
        .call(data);
    return Map<String, dynamic>.from(result.data as Map);
  }

  Future<void> _loadUsers({bool more = false}) async {
    if (_usersLoading) return;
    setState(() {
      _usersLoading = true;
      _usersError = null;
    });
    try {
      final result = await _call({
        'action': 'listUsers',
        if (more) 'pageToken': _nextPage,
      });
      if (!mounted) return;
      setState(() {
        if (!more) _users.clear();
        _users.addAll(
          (result['users'] as List).map(
            (u) => Map<String, dynamic>.from(u as Map),
          ),
        );
        _nextPage = result['nextPageToken'] as String?;
      });
    } catch (e) {
      if (mounted) setState(() => _usersError = _error(e));
    } finally {
      if (mounted) setState(() => _usersLoading = false);
    }
  }

  String _error(Object error) {
    if (error is FirebaseFunctionsException) {
      if (['not-found', 'unavailable', 'internal'].contains(error.code)) {
        return 'Account services are unavailable. You can browse stored profiles and live records while management actions are offline.';
      }
      return error.message ??
          'The operation was refused. Check your administrator access.';
    }
    return 'The operation could not finish. Check your connection and retry.';
  }

  Future<void> _run(Map<String, dynamic> data) async {
    if (_operationsDisabled) return;
    setState(() => _busy = true);
    try {
      final result = await _call(data);
      if (mounted) _message(result['message']?.toString() ?? 'Changes saved.');
      if (data['action'] == 'setAccess') await _loadUsers();
    } catch (e) {
      if (mounted) _message(_error(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Future<bool> _confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ) ??
      false;

  void _selectSection(int index) => setState(() => _section = index);
  void _openMap() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const MapPageFlutterMap()),
  );
  @override
  Widget build(BuildContext context) => ResponsiveAppShell(
    title: 'Administration',
    subtitle: 'Workspace / Community operations',
    currentRoute: '/admin',
    maxContentWidth: 1440,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminHero(onMap: _openMap, onReports: () => _selectSection(2)),
        const SizedBox(height: 20),
        AdminSectionTabs(selected: _section, onSelect: _selectSection),
        const SizedBox(height: 24),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: LinearProgressIndicator(),
          ),
        if (_usersError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: AdminSurface(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.info_outline, size: 18, color: adminAmber),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Viewing mode / Account services offline',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: adminInk,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    _usersError!,
                    style: const TextStyle(
                      color: adminMuted,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _usersLoading ? null : () => _loadUsers(),
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Retry connection'),
                  ),
                ],
              ),
            ),
          ),
        switch (_section) {
          1 => _usersPanel(),
          2 => _reportsPanel(),
          3 => _hazardsPanel(),
          4 => AdminSurface(child: _advisoriesPanel()),
          5 => AdminSurface(child: _auditPanel()),
          _ => _overview(),
        },
      ],
    ),
  );
  Widget _roadData(Widget Function(List<AdminRecord>) builder) => _realtime(
    _sites,
    (sites) => _realtime(
      _segments,
      (segments) => builder([
        ...sites.map((r) => {...r, 'source': 'sites'}),
        ...segments.map((r) => {...r, 'source': 'segments'}),
      ]),
    ),
  );
  Widget _directory(Widget Function(List<AdminRecord>, bool) builder) {
    if (_usersError == null) return builder(_users, false);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _profiles,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _panel(
            'User directory unavailable',
            'Your profile directory could not be loaded. Check the connection and try again.',
          );
        }
        if (!snapshot.hasData) return const LinearProgressIndicator();
        return builder(
          snapshot.data!.docs
              .map((doc) => <String, dynamic>{...doc.data(), 'uid': doc.id})
              .toList(),
          true,
        );
      },
    );
  }

  Widget _overview() => _realtime(
    _reports,
    (reports) => _roadData(
      (roads) => _directory(
        (users, source) => AdminOverviewView(
          reports: reports,
          roads: roads,
          userCount: _usersLoading && !source ? null : users.length,
          onSection: _selectSection,
          onDevices: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const DevicesPage()),
          ),
        ),
      ),
    ),
  );

  Widget _panel(String title, String description) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(description),
        ],
      ),
    ),
  );

  Widget _usersPanel() => _directory(
    (users, profileSource) => AdminUsersView(
      users: users,
      loading: _usersLoading,
      readOnly: _operationsDisabled,
      profileSource: profileSource,
      currentUid: FirebaseAuth.instance.currentUser?.uid ?? '',
      onRefresh: () => _loadUsers(),
      onMore: !profileSource && _nextPage != null
          ? () => _loadUsers(more: true)
          : null,
      onChange: (user, changeRole) async {
        final role = changeRole
            ? (user['role'] == 'admin' ? 'user' : 'admin')
            : user['role'];
        final status = !changeRole
            ? (user['status'] == 'active' ? 'suspended' : 'active')
            : user['status'];
        if (await _confirm(
          changeRole ? 'Change account role?' : 'Change account access?',
          'Set ${user['email']} to ${changeRole ? role : status}? The member will need to sign in again.',
        )) {
          await _run({
            'action': 'setAccess',
            'uid': user['uid'],
            'role': role,
            'status': status,
          });
        }
      },
    ),
  );
  Widget _reportsPanel() => _realtime(
    _reports,
    (reports) => AdminReportsView(
      reports: reports,
      readOnly: _operationsDisabled,
      onReview: _review,
      onPublish: (report) async {
        if (await _confirm(
          'Publish map hazard?',
          'Create or update a critical hazard at this report location? Routes will use this hazard.',
        )) {
          await _run({'action': 'reportHazard', 'id': report['id']});
        }
      },
    ),
  );

  Future<void> _review(Map<String, dynamic> r, String status) async {
    final values = await _form(
      'Mark report $status',
      {'note': '${r['reviewNote'] ?? ''}'},
      {'note': 'Review note (visible to members)'},
      optional: {'note'},
    );
    if (values != null) {
      await _run({
        'action': 'moderateReport',
        'id': r['id'],
        'reviewStatus': status,
        'note': values['note'],
      });
    }
  }

  Widget _hazardsPanel() => _roadData(
    (roads) => AdminRoadsView(
      roads: roads,
      readOnly: _operationsDisabled,
      onEdit: _editHazard,
      onAdd: (collection) => _editHazard({}, collection),
      onMap: _openMap,
    ),
  );

  Future<void> _editHazard(Map<String, dynamic> r, String collection) async {
    final status = switch (roadCondition(r)) {
      'Restricted' => 'CRITICAL',
      'Caution' => 'WARNING',
      _ => 'NORMAL',
    };
    final coords = r['coords'] is Map ? r['coords'] as Map : const {};
    final values = await _form(
      r.isEmpty ? 'Add monitored location' : 'Edit monitored location',
      {
        'name': '${r['name'] ?? ''}',
        'lat': '${r['lat'] ?? r['latitude'] ?? coords['lat'] ?? ''}',
        'lng':
            '${r['lng'] ?? r['lon'] ?? r['longitude'] ?? coords['lng'] ?? ''}',
        'status': status,
        'note': '${r['note'] ?? ''}',
      },
      {
        'name': 'Location / road name',
        'lat': 'Latitude (-90 to 90)',
        'lng': 'Longitude (-180 to 180)',
        'status': 'Status',
        'note': 'Operator note',
      },
      choices: {
        'status': ['NORMAL', 'WARNING', 'CRITICAL'],
      },
      optional: {'note'},
    );
    if (values == null) return;
    await _run({
      'action': 'saveHazard',
      'collection': collection,
      if (r['id'] != null) 'id': r['id'],
      ...values,
      'lat': double.parse(values['lat']!),
      'lng': double.parse(values['lng']!),
    });
  }

  Widget _advisoriesPanel() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Community advisories',
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
      ),
      const Text(
        'Publish updates for the member dashboard and archive them when conditions change.',
      ),
      const SizedBox(height: 16),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.icon(
          onPressed: _operationsDisabled ? null : () => _editAdvisory({}),
          icon: const Icon(Icons.campaign),
          label: const Text('Publish advisory'),
        ),
      ),
      const SizedBox(height: 20),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _advisories,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _panel(
              'Advisories unavailable',
              'Check database access and try again.',
            );
          }
          if (!snapshot.hasData) return const LinearProgressIndicator();
          if (snapshot.data!.docs.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(24),
              child: Text('No advisories published.'),
            );
          }
          return Column(
            children: snapshot.data!.docs.map((doc) {
              final a = doc.data();
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${a['title']} · ${a['severity']} · ${a['active'] == true ? 'Active' : 'Archived'}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text('${a['message']}'),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: _operationsDisabled
                                ? null
                                : () => _editAdvisory({...a, 'id': doc.id}),
                            child: Text(
                              a['active'] == true ? 'Edit' : 'Republish',
                            ),
                          ),
                          if (a['active'] == true)
                            TextButton(
                              onPressed: _operationsDisabled
                                  ? null
                                  : () async {
                                      if (await _confirm(
                                        'Archive advisory?',
                                        'Remove this advisory from the member dashboard?',
                                      )) {
                                        await _run({
                                          'action': 'archiveAdvisory',
                                          'id': doc.id,
                                        });
                                      }
                                    },
                              child: const Text('Archive'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    ],
  );

  Future<void> _editAdvisory(Map<String, dynamic> a) async {
    final values = await _form(
      'Publish community advisory',
      {
        'title': '${a['title'] ?? ''}',
        'message': '${a['message'] ?? ''}',
        'severity': '${a['severity'] ?? 'info'}',
      },
      {'title': 'Title', 'message': 'Message', 'severity': 'Severity'},
      choices: {
        'severity': ['info', 'warning', 'critical'],
      },
    );
    if (values != null) {
      await _run({
        'action': 'publishAdvisory',
        if (a['id'] != null) 'id': a['id'],
        ...values,
      });
    }
  }

  Widget _auditPanel() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Administrator activity',
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
      ),
      const Text(
        'Latest 100 operations. Pending or failed entries may require checking the affected record before retrying.',
      ),
      const SizedBox(height: 20),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _audit,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _panel(
              'Activity unavailable',
              'Check administrator access and try again.',
            );
          }
          if (!snapshot.hasData) return const LinearProgressIndicator();
          if (snapshot.data!.docs.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(24),
              child: Text('No administrator operations recorded yet.'),
            );
          }
          return Column(
            children: snapshot.data!.docs.map((doc) {
              final a = doc.data();
              final time = a['createdAt'];
              return Card(
                child: ListTile(
                  leading: Icon(
                    a['result'] == 'success'
                        ? Icons.check_circle_outline
                        : Icons.info_outline,
                  ),
                  title: Text('${a['action']} · ${a['result']}'),
                  subtitle: Text(
                    '${a['actorEmail']}\nTarget: ${a['target']}\n${time is Timestamp ? time.toDate().toLocal() : 'Recording…'}',
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    ],
  );

  Widget _realtime(
    Stream<DatabaseEvent> stream,
    Widget Function(List<Map<String, dynamic>>) builder,
  ) => StreamBuilder<DatabaseEvent>(
    stream: stream,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _panel(
          'Data unavailable',
          'Check your connection and database permissions.',
        );
      }
      if (!snapshot.hasData) return const LinearProgressIndicator();
      final value = snapshot.data!.snapshot.value;
      final rows = value is Map
          ? value.entries
                .where((e) => e.value is Map)
                .map(
                  (e) => <String, dynamic>{
                    ...Map<String, dynamic>.from(e.value as Map),
                    'id': e.key.toString(),
                  },
                )
                .toList()
          : <Map<String, dynamic>>[];
      return builder(rows);
    },
  );

  Future<Map<String, String>?> _form(
    String title,
    Map<String, String> initial,
    Map<String, String> labels, {
    Map<String, List<String>> choices = const {},
    Set<String> optional = const {},
  }) async {
    final controllers = initial.map(
      (key, value) => MapEntry(key, TextEditingController(text: value)),
    );
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: initial.keys
                    .map(
                      (key) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: choices.containsKey(key)
                            ? DropdownButtonFormField<String>(
                                initialValue: initial[key],
                                decoration: InputDecoration(
                                  labelText: labels[key],
                                ),
                                items: choices[key]!
                                    .map(
                                      (s) => DropdownMenuItem(
                                        value: s,
                                        child: Text(s),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (s) => controllers[key]!.text = s!,
                              )
                            : TextFormField(
                                controller: controllers[key],
                                decoration: InputDecoration(
                                  labelText: labels[key],
                                ),
                                maxLines: ['message', 'note'].contains(key)
                                    ? 3
                                    : 1,
                                maxLength: key == 'message'
                                    ? 2000
                                    : key == 'note'
                                    ? 1000
                                    : key == 'title'
                                    ? 120
                                    : 200,
                                keyboardType: ['lat', 'lng'].contains(key)
                                    ? const TextInputType.numberWithOptions(
                                        decimal: true,
                                        signed: true,
                                      )
                                    : TextInputType.text,
                                validator: (value) {
                                  if (!optional.contains(key) &&
                                      (value == null || value.trim().isEmpty)) {
                                    return 'This field is required.';
                                  }
                                  if (['lat', 'lng'].contains(key)) {
                                    final n = double.tryParse(value ?? '');
                                    if (n == null ||
                                        !n.isFinite ||
                                        n.abs() > (key == 'lat' ? 90 : 180)) {
                                      return 'Enter a valid coordinate.';
                                    }
                                  }
                                  return null;
                                },
                              ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(
                  context,
                  controllers.map((k, v) => MapEntry(k, v.text.trim())),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    // Wait for the dialog's reverse transition before disposing text controllers.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    for (final controller in controllers.values) {
      controller.dispose();
    }
    if (!mounted) return null;
    return result;
  }
}
