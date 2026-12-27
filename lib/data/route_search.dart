import 'dart:async';
import 'package:http/http.dart' as http;

class RouteSearchCancelled implements Exception {}

/// Owns one route search so a newer destination or page disposal cancels it.
class RouteSearch {
  RouteSearch({
    http.Client? client,
    this.budget = const Duration(seconds: 12),
    this.maxRequests = 7,
  }) : client = client ?? http.Client() {
    _clock.start();
  }

  final http.Client client;
  final Duration budget;
  final int maxRequests;
  final Stopwatch _clock = Stopwatch();
  final Completer<void> _cancelled = Completer<void>();
  bool _closed = false;
  int _requests = 0;

  void check() {
    if (_closed) throw RouteSearchCancelled();
    if (_clock.elapsed >= budget) {
      throw TimeoutException('Route search timed out.');
    }
  }

  Future<T> request<T>(Future<T> Function(Duration timeout) operation) async {
    check();
    if (_requests >= maxRequests) {
      throw TimeoutException('Route search limit reached.');
    }
    _requests++;
    final remaining = budget - _clock.elapsed;
    final timeout = remaining < const Duration(seconds: 4)
        ? remaining
        : const Duration(seconds: 4);
    final result = await Future.any<T>([
      operation(timeout).timeout(timeout),
      _cancelled.future.then<T>((_) => throw RouteSearchCancelled()),
    ]);
    check();
    return result;
  }

  Future<void> yieldToUi() async {
    check();
    await Future<void>.delayed(Duration.zero);
    check();
  }

  void cancel() {
    if (_closed) return;
    _closed = true;
    _clock.stop();
    _cancelled.complete();
    client.close();
  }
}
