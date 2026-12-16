import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException({
    required this.statusCode,
    required this.message,
    this.fieldErrors,
  });

  final int statusCode;
  final String message;
  final Map<String, String>? fieldErrors;

  @override
  String toString() => message;
}

/// REST client for the Spring Boot `/api/v1` backend.
///
/// Supports `--dart-define=API_BASE_URL=http://...` override and automatically
/// defaults to `http://10.0.2.2:8080/api/v1` on Android emulators and
/// `http://localhost:8080/api/v1` elsewhere. Serializes JWT refresh-token
/// rotation so concurrent 401 responses never trigger reuse revocation.
class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
      : _http = client ?? http.Client(),
        _overrideBaseUrl = baseUrl;

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const Duration _timeout = Duration(seconds: 15);

  final http.Client _http;
  final String? _overrideBaseUrl;

  String? _accessToken;
  String? _refreshToken;
  Future<bool>? _refreshInFlight;

  VoidCallback? onSessionExpired;

  String get baseUrl {
    final raw = (_overrideBaseUrl != null && _overrideBaseUrl.isNotEmpty)
        ? _overrideBaseUrl
        : _envBaseUrl;
    if (raw.isNotEmpty) {
      final clean = raw.replaceAll(RegExp(r'/+$'), '');
      return clean.endsWith('/api/v1') ? clean : '$clean/api/v1';
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080/api/v1';
    }
    return 'http://localhost:8080/api/v1';
  }

  bool get hasTokens =>
      _accessToken != null && _accessToken!.isNotEmpty;

  String? get refreshToken => _refreshToken;

  void setTokens({required String accessToken, required String refreshToken}) {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
  }

  void clearTokens() {
    _accessToken = null;
    _refreshToken = null;
  }

  Uri _uri(String path, [Map<String, String?>? query]) {
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final base = Uri.parse('$baseUrl$cleanPath');
    if (query == null || query.isEmpty) return base;
    final filtered = <String, String>{};
    query.forEach((k, v) {
      if (v != null && v.isNotEmpty) filtered[k] = v;
    });
    return filtered.isEmpty ? base : base.replace(queryParameters: filtered);
  }

  Map<String, String> _headers({bool auth = true, bool jsonBody = true}) {
    final map = <String, String>{
      'Accept': 'application/json',
    };
    if (jsonBody) {
      map['Content-Type'] = 'application/json; charset=utf-8';
    }
    if (auth && _accessToken != null && _accessToken!.isNotEmpty) {
      map['Authorization'] = 'Bearer $_accessToken';
    }
    return map;
  }

  Future<dynamic> getJson(
    String path, {
    Map<String, String?>? query,
    bool auth = true,
  }) =>
      _send(
        () => _http
            .get(_uri(path, query), headers: _headers(auth: auth, jsonBody: false))
            .timeout(_timeout),
        auth: auth,
      );

  Future<String> getText(
    String path, {
    Map<String, String?>? query,
    bool auth = true,
  }) async {
    final res = await _sendRaw(
      () => _http
          .get(
            _uri(path, query),
            headers: {
              ..._headers(auth: auth, jsonBody: false),
              'Accept': 'text/csv, text/plain, */*',
            },
          )
          .timeout(_timeout),
      auth: auth,
    );
    return utf8.decode(res.bodyBytes);
  }

  Future<dynamic> postJson(
    String path, {
    Object? body,
    Map<String, String?>? query,
    bool auth = true,
  }) =>
      _send(
        () => _http
            .post(
              _uri(path, query),
              headers: _headers(auth: auth),
              body: body == null ? null : jsonEncode(body),
            )
            .timeout(_timeout),
        auth: auth,
      );

  Future<dynamic> putJson(
    String path, {
    Object? body,
    bool auth = true,
  }) =>
      _send(
        () => _http
            .put(
              _uri(path),
              headers: _headers(auth: auth),
              body: body == null ? null : jsonEncode(body),
            )
            .timeout(_timeout),
        auth: auth,
      );

  Future<dynamic> patchJson(
    String path, {
    Object? body,
    bool auth = true,
  }) =>
      _send(
        () => _http
            .patch(
              _uri(path),
              headers: _headers(auth: auth),
              body: body == null ? null : jsonEncode(body),
            )
            .timeout(_timeout),
        auth: auth,
      );

  Future<dynamic> _send(
    Future<http.Response> Function() requestFn, {
    required bool auth,
  }) async {
    final res = await _sendRaw(requestFn, auth: auth);
    if (res.bodyBytes.isEmpty) return null;
    final text = utf8.decode(res.bodyBytes);
    if (text.trim().isEmpty) return null;
    return jsonDecode(text);
  }

  Future<http.Response> _sendRaw(
    Future<http.Response> Function() requestFn, {
    required bool auth,
    bool retryOn401 = true,
  }) async {
    late http.Response res;
    try {
      res = await requestFn();
    } on TimeoutException {
      throw ApiException(
        statusCode: 0,
        message: 'Request to Hostel API timed out ($baseUrl)',
      );
    } on Exception catch (e) {
      throw ApiException(
        statusCode: 0,
        message: 'Cannot reach Hostel API ($baseUrl): $e',
      );
    }

    if (res.statusCode == 401 && auth && retryOn401 && _refreshToken != null) {
      final refreshed = await _tryRefresh();
      if (refreshed) {
        return _sendRaw(requestFn, auth: auth, retryOn401: false);
      }
      clearTokens();
      onSessionExpired?.call();
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return res;
    }

    throw _parseError(res);
  }

  Future<bool> _tryRefresh() async {
    if (_refreshInFlight != null) {
      return _refreshInFlight!;
    }
    final completer = Completer<bool>();
    _refreshInFlight = completer.future;
    try {
      final token = _refreshToken;
      if (token == null || token.isEmpty) {
        completer.complete(false);
        return false;
      }
      final res = await _http
          .post(
            _uri('/auth/refresh'),
            headers: _headers(auth: false),
            body: jsonEncode({'refreshToken': token}),
          )
          .timeout(_timeout);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        final newAccess = data['accessToken'] as String?;
        final newRefresh = data['refreshToken'] as String?;
        if (newAccess != null && newRefresh != null) {
          setTokens(accessToken: newAccess, refreshToken: newRefresh);
          completer.complete(true);
          return true;
        }
      }
      completer.complete(false);
      return false;
    } catch (_) {
      completer.complete(false);
      return false;
    } finally {
      _refreshInFlight = null;
    }
  }

  ApiException _parseError(http.Response res) {
    String message = 'Request failed (${res.statusCode})';
    Map<String, String>? fieldErrors;
    try {
      if (res.bodyBytes.isNotEmpty) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is Map<String, dynamic>) {
          final m = decoded['message']?.toString();
          if (m != null && m.isNotEmpty) {
            message = m;
          }
          final fe = decoded['fieldErrors'];
          if (fe is Map) {
            fieldErrors = fe.map((k, v) => MapEntry(k.toString(), v.toString()));
            if (fieldErrors.isNotEmpty && message == 'Validation failed') {
              message = fieldErrors.values.first;
            }
          }
        }
      }
    } catch (_) {
      // Fallback to status code message above.
    }
    return ApiException(
      statusCode: res.statusCode,
      message: message,
      fieldErrors: fieldErrors,
    );
  }
}
