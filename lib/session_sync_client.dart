import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'app_config.dart';
import 'app_session.dart';

class SessionSyncConflictException implements Exception {
  final int skipped;

  const SessionSyncConflictException(this.skipped);

  @override
  String toString() => 'Server skipped $skipped session snapshots';
}

class SessionSyncException implements Exception {
  final Object cause;

  const SessionSyncException(this.cause);

  @override
  String toString() => 'Session sync failed: $cause';
}

class SessionFetchResult {
  final List<AppSession> sessions;
  final String? serverTime;

  const SessionFetchResult({required this.sessions, this.serverTime});
}

class SessionSyncClient {
  static const Duration requestTimeout = Duration(seconds: 5);
  static const Duration mediaTimeout = Duration(seconds: 30);

  final List<String> baseUrls;
  final http.Client _httpClient;

  SessionSyncClient({
    String baseUrl = '',
    List<String>? baseUrls,
    http.Client? httpClient,
  }) : baseUrls = _normalizeBaseUrls(baseUrls ?? [baseUrl]),
       _httpClient = httpClient ?? http.Client();

  String get cacheKey => baseUrls.join('|');

  bool get isEnabled => baseUrls.isNotEmpty;

  void close() => _httpClient.close();

  Future<SessionFetchResult> fetchSessionsResult({
    String? since,
    required String deviceId,
  }) async {
    if (!isEnabled) return const SessionFetchResult(sessions: []);

    final query = <String, String>{'device_id': deviceId};
    if (since != null && since.trim().isNotEmpty) {
      query['since'] = since.trim();
    }

    Object? lastError;
    for (final baseUrl in baseUrls) {
      try {
        final uri = _buildUri(baseUrl, '/sync/sessions', query);
        final response = await _httpClient.get(uri).timeout(requestTimeout);

        if (response.statusCode != 200) {
          throw HttpException('HTTP ${response.statusCode}', uri: uri);
        }

        final decoded = jsonDecode(response.body);
        final String? serverTime = decoded is Map
            ? (decoded['server_time']?.toString().trim().isNotEmpty == true
                  ? decoded['server_time'].toString().trim()
                  : null)
            : null;
        final rawSessions = switch (decoded) {
          {'sessions': final List sessions} => sessions,
          {'data': final List sessions} => sessions,
          final List sessions => sessions,
          _ => throw const FormatException('Expected a session list'),
        };

        final sessions = rawSessions
            .map(_sessionJsonFromRemote)
            .whereType<Map<String, dynamic>>()
            .map(AppSession.fromJson)
            .toList();
        return SessionFetchResult(sessions: sessions, serverTime: serverTime);
      } catch (e) {
        lastError = e;
      }
    }

    throw SessionSyncException(lastError!);
  }

  Future<List<AppSession>> fetchSessions({
    String? since,
    required String deviceId,
  }) async {
    return (await fetchSessionsResult(
      since: since,
      deviceId: deviceId,
    )).sessions;
  }

  Future<void> pushSessions({
    required List<AppSession> sessions,
    required String deviceId,
  }) async {
    if (!isEnabled || sessions.isEmpty) return;

    Object? lastError;
    final body = jsonEncode({
      'device_id': deviceId,
      'sessions': sessions.map((session) => session.toJson()).toList(),
    });
    for (final baseUrl in baseUrls) {
      try {
        final uri = _buildUri(baseUrl, '/sync/sessions');
        final response = await _httpClient
            .post(
              uri,
              headers: const {
                'Content-Type': 'application/json; charset=UTF-8',
              },
              body: body,
            )
            .timeout(requestTimeout);

        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw HttpException('HTTP ${response.statusCode}', uri: uri);
        }
        final result = jsonDecode(response.body);
        if (result is! Map || result['status'] != 'ok') {
          throw const FormatException('Expected a sync acknowledgement');
        }
        final skipped = result['skipped'];
        if (skipped is num && skipped > 0) {
          throw SessionSyncConflictException(skipped.toInt());
        }
        return;
      } on SessionSyncConflictException {
        rethrow;
      } catch (e) {
        lastError = e;
      }
    }

    throw SessionSyncException(lastError!);
  }

  Future<void> uploadMedia({
    required String sessionId,
    required String pageId,
    required Uint8List bytes,
  }) async {
    if (!isEnabled || bytes.isEmpty) return;
    Object? lastError;
    final encodedSession = Uri.encodeComponent(sessionId);
    final encodedPage = Uri.encodeComponent(pageId);
    for (final baseUrl in baseUrls) {
      try {
        final uri = _buildUri(baseUrl, '/sync/media/$encodedSession/$encodedPage');
        final response = await _httpClient
            .put(
              uri,
              headers: const {'Content-Type': 'image/jpeg'},
              body: bytes,
            )
            .timeout(mediaTimeout);
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw HttpException('HTTP ${response.statusCode}', uri: uri);
        }
        return;
      } catch (e) {
        lastError = e;
      }
    }
    throw SessionSyncException(lastError!);
  }

  Future<Uint8List?> downloadMedia({
    required String sessionId,
    required String pageId,
  }) async {
    if (!isEnabled) return null;
    Object? lastError;
    final encodedSession = Uri.encodeComponent(sessionId);
    final encodedPage = Uri.encodeComponent(pageId);
    for (final baseUrl in baseUrls) {
      try {
        final uri = _buildUri(baseUrl, '/sync/media/$encodedSession/$encodedPage');
        final response = await _httpClient.get(uri).timeout(mediaTimeout);
        if (response.statusCode == 404) return null;
        if (response.statusCode != 200) {
          throw HttpException('HTTP ${response.statusCode}', uri: uri);
        }
        return response.bodyBytes;
      } catch (e) {
        lastError = e;
      }
    }
    throw SessionSyncException(lastError!);
  }

  Uri _buildUri(String baseUrl, String path, [Map<String, String>? query]) {
    final normalizedBase = AppConfig.trimTrailingSlash(baseUrl);
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse(
      '$normalizedBase$normalizedPath',
    ).replace(queryParameters: query == null || query.isEmpty ? null : query);
  }
}

List<String> _normalizeBaseUrls(List<String> urls) {
  final normalized = <String>[];
  for (final raw in urls) {
    final value = raw.trim();
    if (value.isNotEmpty && !normalized.contains(value)) {
      normalized.add(value);
    }
  }
  return normalized;
}

Map<String, dynamic>? _sessionJsonFromRemote(dynamic raw) {
  if (raw is Map<String, dynamic>) {
    final payload = raw['payload'] ?? raw['session'] ?? raw['payload_json'];
    if (payload is Map<String, dynamic>) return payload;
    if (payload is Map) return Map<String, dynamic>.from(payload);
    if (payload is String && payload.trim().isNotEmpty) {
      final decoded = jsonDecode(payload);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    }
    return raw;
  }
  if (raw is Map) {
    return _sessionJsonFromRemote(Map<String, dynamic>.from(raw));
  }
  if (raw is String && raw.trim().isNotEmpty) {
    final decoded = jsonDecode(raw);
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
  }
  return null;
}
