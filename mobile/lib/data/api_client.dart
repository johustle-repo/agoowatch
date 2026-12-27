import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.status});
  final String message;

  /// Null when the server could not be reached.
  final int? status;
  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({http.Client? client, this.baseUrl = AppConfig.apiBaseUrl})
    : _client = client ?? http.Client();
  final http.Client _client;
  final String baseUrl;
  String? token;

  Future<Map<String, dynamic>> get(String path) => _send('GET', path);
  Future<Map<String, dynamic>> post(String path, [Object? body]) =>
      _send('POST', path, body);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, [
    Object? body,
  ]) async {
    final request = http.Request(method, Uri.parse('$baseUrl/$path'))
      ..headers['Accept'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(AppConfig.requestTimeout);
    } on TimeoutException {
      throw const ApiException('The server took too long to respond.');
    } catch (_) {
      throw const ApiException(
        'Cannot reach the server. Check your connection.',
      );
    }
    Object? json;
    try {
      json = response.body.isEmpty ? null : jsonDecode(response.body);
    } on FormatException {
      json = null;
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.statusCode == 204) return {};
      if (json is Map<String, dynamic>) return json;
      throw ApiException(
        'The server sent an unexpected response.',
        status: response.statusCode,
      );
    }
    throw ApiException(
      _errorMessage(response.statusCode, json),
      status: response.statusCode,
    );
  }

  String _errorMessage(int status, Object? json) {
    if (status == 429) return 'Too many attempts. Wait a minute and try again.';
    if (status >= 500) return 'The server has a problem. Try again later.';
    if (json is Map && json['message'] is String) return json['message'];
    return 'The request failed ($status).';
  }
}
