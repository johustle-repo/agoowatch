import 'package:flutter/material.dart';

import '../data/api_client.dart';
import '../data/app_store.dart';
import '../data/models.dart';
import '../widgets/common.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});
  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  final List<FloodAlert> _history = [];
  bool _showHistory = false, _loading = false, _more = false;
  int _page = 0;
  String? _error;

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    final store = StoreScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    final page = reset ? 1 : _page + 1;
    try {
      final result = await store.alerts(page, status: 'resolved');
      if (!mounted) return;
      if (reset) _history.clear();
      final known = _history.map((a) => a.id).toSet();
      _history.addAll(result.items.where((a) => !known.contains(a.id)));
      _page = page;
      _more = result.more;
    } on ApiException catch (e) {
      _error = e.message;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final alerts = _showHistory
        ? _history
        : store.dashboard?.alerts ?? const <FloodAlert>[];
    return RefreshIndicator(
      onRefresh: () => _showHistory ? _load(reset: true) : store.refresh(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Active')),
              ButtonSegment(value: true, label: Text('History')),
            ],
            selected: {_showHistory},
            onSelectionChanged: (value) {
              setState(() => _showHistory = value.first);
              if (_showHistory) _load(reset: true);
            },
          ),
          const SizedBox(height: 12),
          for (final alert in alerts) AlertCard(alert),
          if (_showHistory && _error != null) Text(_error!),
          if (_showHistory && _loading)
            const Center(child: CircularProgressIndicator())
          else if (alerts.isEmpty &&
              (!_showHistory || _error == null) &&
              (_showHistory || store.dashboard != null))
            EmptyNote(
              _showHistory
                  ? 'No past alerts.'
                  : 'No active alerts in AgooWatch.',
            ),
          if (_showHistory && !_loading && (_more || _error != null))
            OutlinedButton(
              onPressed: _load,
              child: Text(_error == null ? 'Load more' : 'Try again'),
            ),
        ],
      ),
    );
  }
}
