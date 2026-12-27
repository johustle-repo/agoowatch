import 'package:flutter/material.dart';

import '../data/api_client.dart';
import '../data/app_store.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import '../widgets/graphics.dart';
import 'road_screens.dart';

/// Loads one server resource, and again after every successful refresh.
mixin _Loads<W extends StatefulWidget, T> on State<W> {
  T? data;
  String? error;
  DateTime? _loadedFor;
  bool _started = false;

  Future<T> fetch(AppStore store);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = StoreScope.of(context);
    if (!_started || _loadedFor != store.updatedAt) {
      _started = true;
      _loadedFor = store.updatedAt;
      load(store);
    }
  }

  Future<void> load(AppStore store) async {
    try {
      final result = await fetch(store);
      if (mounted) {
        setState(() {
          data = result;
          error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'The server sent data this app cannot read.');
      }
    }
  }

  /// Shown in place of, or above, the loaded content.
  List<Widget> get notices => [
    if (error != null)
      EmptyNote('Not up to date. $error', icon: Icons.cloud_off)
    else if (data == null)
      const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      ),
  ];
}

/// A responder's home: roads that need checking and their own reports.
class StaffHome extends StatefulWidget {
  const StaffHome({super.key});
  @override
  State<StaffHome> createState() => _StaffHomeState();
}

class _StaffHomeState extends State<StaffHome>
    with _Loads<StaffHome, List<RoadReport>> {
  @override
  Future<List<RoadReport>> fetch(AppStore store) => store.myReports();

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    // From saved data, so the list still works without a connection.
    int order(Road r) => switch (store.shown(r.status).code) {
      'impassable' => 0,
      'potentially_unsafe' => 1,
      _ => 2,
    };
    final roads = [
      for (final road in store.dashboard?.roads ?? const <Road>[])
        if (!store.shown(road.status).isSafe) road,
    ]..sort((a, b) => order(a).compareTo(order(b)));
    return RefreshIndicator(
      onRefresh: store.refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Hello, ${store.account?.name ?? ''}', style: _hello),
          const Text('Check these roads when it is safe to do so.'),
          SectionTitle('Roads to check (${roads.length})'),
          if (roads.isEmpty && store.dashboard != null)
            const EmptyNote(
              'No affected roads, and every road has a current status.',
              icon: Icons.check_circle_outline,
            ),
          for (final road in roads) _CheckCard(road),
          const SectionTitle('My recent reports'),
          ...notices,
          if (data?.isEmpty ?? false)
            const EmptyNote(
              'You have not reported a road yet.',
              icon: Icons.edit_road,
            ),
          for (final report in data ?? const <RoadReport>[])
            _ReportCard(report),
        ],
      ),
    );
  }
}

const _hello = TextStyle(
  color: navy,
  fontSize: 25,
  fontWeight: FontWeight.w700,
);

class _CheckCard extends StatelessWidget {
  const _CheckCard(this.road);
  final Road road;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(road.name, style: itemTitle),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusBadge(StoreScope.of(context).shown(road.status)),
              if (road.isDemo) const DemoTag(),
            ],
          ),
          const SizedBox(height: 6),
          Text(road.reason),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => reportRoad(context, road.id),
            icon: const Icon(Icons.edit_road),
            label: Text('Report', semanticsLabel: 'Report ${road.name}'),
          ),
          TextButton(
            onPressed: () => openRoad(context, road.id),
            child: Text(
              'Map and detours',
              semanticsLabel: 'Map and detours for ${road.name}',
            ),
          ),
        ],
      ),
    ),
  );
}

class _ReportCard extends StatelessWidget {
  const _ReportCard(this.report, {this.showAuthor = false});
  final RoadReport report;
  final bool showAuthor;
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => openRoad(context, report.roadId),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(report.roadName, style: itemTitle),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusBadge(report.condition),
                if (report.isDemo) const DemoTag(),
              ],
            ),
            if (report.note.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(report.note),
            ],
            const SizedBox(height: 6),
            Text(
              '${showAuthor ? '${report.author}, ' : ''}${formatTime(report.createdAt)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    ),
  );
}

/// An administrator's home: what needs fixing, public alerts and field reports.
class AdminHome extends StatefulWidget {
  const AdminHome({super.key});
  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome>
    with _Loads<AdminHome, AdminOverview> {
  @override
  Future<AdminOverview> fetch(AppStore store) => store.overview();

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _publish() async {
    final store = StoreScope.of(context);
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AlertForm(store),
    );
    if (sent == true && mounted) _say('Alert published.');
  }

  Future<void> _resolve(FloodAlert alert) async {
    final store = StoreScope.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Resolve this alert?'),
        content: Text('"${alert.title}" will stop showing as active.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Resolve alert'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    try {
      await store.resolveAlert(alert.id);
      if (mounted) _say('Alert resolved.');
    } on ApiException catch (e) {
      if (mounted) _say('Not resolved. ${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final overview = data;
    final published = [
      for (final alert in store.dashboard?.alerts ?? const <FloodAlert>[])
        if (alert.source == 'manual') alert,
    ];
    return RefreshIndicator(
      onRefresh: store.refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Hello, ${store.account?.name ?? ''}', style: _hello),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: bigButton,
            onPressed: _publish,
            icon: const Icon(Icons.campaign_outlined),
            label: const Text('Publish an alert'),
          ),
          const SectionTitle('Needs your attention'),
          ...notices,
          if (overview != null) ...[
            if (overview.tasks.isEmpty)
              const EmptyNote(
                'Nothing is waiting for an administrator.',
                icon: Icons.check_circle_outline,
              )
            else ...[
              for (final task in overview.tasks)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        StatusDisc(
                          color: const Color(0xFFB45309),
                          child: Text(
                            '${task.count}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(task.title, style: itemTitle),
                              Text(task.detail),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Sensors, roads and users are managed on the AgooWatch website.',
                ),
              ),
            ],
          ],
          const SectionTitle('Alerts you can resolve'),
          if (published.isEmpty)
            const EmptyNote(
              'No published alerts are active. Sensor alerts end by themselves when the water returns to Normal.',
            ),
          for (final alert in published) ...[
            AlertCard(alert),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton(
                onPressed: () => _resolve(alert),
                child: Text(
                  'Resolve',
                  semanticsLabel: 'Resolve ${alert.title}',
                ),
              ),
            ),
          ],
          const SectionTitle('Latest road reports'),
          if (overview != null && overview.reports.isEmpty)
            const EmptyNote(
              'No one has reported a road yet.',
              icon: Icons.edit_road,
            ),
          for (final report in overview?.reports ?? const <RoadReport>[])
            _ReportCard(report, showAuthor: true),
        ],
      ),
    );
  }
}

class _AlertForm extends StatefulWidget {
  const _AlertForm(this.store);
  final AppStore store;
  @override
  State<_AlertForm> createState() => _AlertFormState();
}

class _AlertFormState extends State<_AlertForm> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController(), _message = TextEditingController();
  String _level = 'alert';
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.store.publishAlert(
        _level,
        _title.text.trim(),
        _message.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Not published. ${e.message}';
          _busy = false;
        });
      }
    }
  }

  String? _required(String? value) =>
      (value ?? '').trim().isEmpty ? 'This cannot be empty.' : null;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      20,
      0,
      20,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Publish an alert',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          const Text('Everyone using AgooWatch will see this.'),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              for (final (value, label) in const [
                ('alert', 'Alert'),
                ('critical', 'Critical'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _level == value,
                  onSelected: (_) => setState(() => _level = value),
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _title,
            maxLength: 160,
            validator: _required,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _message,
            maxLength: 1000,
            maxLines: 4,
            validator: _required,
            decoration: const InputDecoration(
              labelText: 'What people should know',
            ),
          ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _busy ? null : _send,
            child: Text(_busy ? 'Publishing…' : 'Publish to everyone'),
          ),
        ],
      ),
    ),
  );
}
