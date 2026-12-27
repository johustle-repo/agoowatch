import 'package:flutter/material.dart';

import '../data/api_client.dart';
import '../data/app_store.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import '../widgets/flood_map.dart';

void openRoad(BuildContext context, int id) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => RoadScreen(id)));

/// Opens the report form. Completes with true once a report is sent.
Future<bool> reportRoad(BuildContext context, int id) async {
  final store = StoreScope.of(context);
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ReportForm(id, store),
  );
  if (sent == true && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Road condition reported.')));
  }
  return sent == true;
}

class RoadsScreen extends StatelessWidget {
  const RoadsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final roads = [...?store.dashboard?.roads]
      ..sort((a, b) {
        final affected = (b.status.isAffected ? 1 : 0).compareTo(
          a.status.isAffected ? 1 : 0,
        );
        return affected != 0 ? affected : a.name.compareTo(b.name);
      });
    return RefreshIndicator(
      onRefresh: store.refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (roads.isEmpty && store.dashboard != null)
            const EmptyNote('No roads have been added yet.', icon: Icons.route),
          for (final road in roads)
            RoadTile(road, onTap: () => openRoad(context, road.id)),
        ],
      ),
    );
  }
}

class RoadScreen extends StatefulWidget {
  const RoadScreen(this.id, {super.key});
  final int id;
  @override
  State<RoadScreen> createState() => _RoadScreenState();
}

class _RoadScreenState extends State<RoadScreen> {
  RoadDetail? _detail;
  String? _error;
  AppStore? _store;
  DateTime? _loadedFor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = _store = StoreScope.of(context);
    // Reload with every successful refresh, and drop routes when offline.
    if (_detail == null && _error == null || _loadedFor != store.updatedAt) {
      _loadedFor = store.updatedAt;
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final detail = await _store!.road(widget.id);
      if (mounted) {
        setState(() {
          _detail = detail;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _report() async {
    if (await reportRoad(context, widget.id) && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    Road? road = _detail?.road;
    for (final saved in store.dashboard?.roads ?? const <Road>[]) {
      if (saved.id == widget.id) road ??= saved;
    }
    // A saved route may have flooded since, so it is never shown offline.
    final current = _error == null && store.error == null ? _detail : null;
    final heading = Theme.of(context).textTheme.titleLarge;
    return Scaffold(
      appBar: AppBar(title: Text(road?.name ?? 'Road')),
      body: Column(
        children: [
          const UpdateBar(),
          if (road == null)
            Expanded(
              child: Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Text(_error!),
              ),
            )
          else
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      StatusBadge(store.shown(road.status)),
                      if (road.isDemo) const DemoTag(),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(road.reason, style: itemTitle),
                  const SizedBox(height: 4),
                  Text('Based on data from ${formatTime(road.evidenceAt)}'),
                  const SizedBox(height: 16),
                  Container(
                    height: 280,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: FloodMap(
                      key: ValueKey(current?.routes.length),
                      roads: [road],
                      routes: current?.routes ?? const [],
                    ),
                  ),
                  if (current?.routes.isNotEmpty ?? false)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                        'Blue: alternative route. Dashed: affected road. White circles: where they join.',
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text('Alternative routes', style: heading),
                  const SizedBox(height: 8),
                  Text(
                    current?.message ??
                        (_error == null && store.error == null
                            ? 'Checking…'
                            : 'Alternative routes need a connection, because conditions may have changed.'),
                  ),
                  for (final route in current?.routes ?? const <RouteOption>[])
                    _RouteCard(route, road.name),
                  if (store.account?.canReport ?? false) ...[
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: _report,
                      icon: const Icon(Icons.edit_road),
                      label: const Text('Report road condition'),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The detour as steps, from leaving the affected road to rejoining it.
class _RouteCard extends StatelessWidget {
  const _RouteCard(this.route, this.road);
  final RouteOption route;
  final String road;

  @override
  Widget build(BuildContext context) {
    final steps = [
      'Leave $road',
      for (final name in route.roads) 'Take $name',
      'Rejoin $road',
    ];
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(route.name, style: itemTitle),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('About ${(route.distanceM / 1000).toStringAsFixed(1)} km'),
                if (route.isDemo) const DemoTag(),
              ],
            ),
            const SizedBox(height: 10),
            for (final (i, step) in steps.indexed)
              Container(
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: i == steps.length - 1
                          ? Colors.transparent
                          : routeBlue,
                      width: 3,
                    ),
                  ),
                ),
                margin: const EdgeInsets.only(left: 7),
                padding: EdgeInsets.only(
                  bottom: i == steps.length - 1 ? 0 : 14,
                ),
                child: Row(
                  children: [
                    Transform.translate(
                      offset: const Offset(-10, 0),
                      child: Container(
                        width: 17,
                        height: 17,
                        decoration: BoxDecoration(
                          color: i == 0 || i == steps.length - 1
                              ? Colors.white
                              : routeBlue,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: i == 0 || i == steps.length - 1
                                ? navy
                                : routeBlue,
                            width: 4,
                          ),
                        ),
                      ),
                    ),
                    Expanded(child: Text(step)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReportForm extends StatefulWidget {
  const _ReportForm(this.roadId, this.store);
  final int roadId;
  final AppStore store;
  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  final _note = TextEditingController();
  String? _condition, _error;
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.store.reportRoad(
        widget.roadId,
        _condition!,
        _note.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Not sent. ${e.message}';
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      20,
      0,
      20,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Report road condition',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            for (final option in const {
              'passable': 'Passable',
              'caution': 'Caution',
              'impassable': 'Impassable',
            }.entries)
              ChoiceChip(
                label: Text(option.value),
                selected: _condition == option.key,
                onSelected: (_) => setState(() => _condition = option.key),
              ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Caution and impassable stay in force until someone submits a newer report.',
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Note (optional)'),
        ),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _condition == null || _busy ? null : _send,
          child: Text(_busy ? 'Sending…' : 'Submit report'),
        ),
      ],
    ),
  );
}
