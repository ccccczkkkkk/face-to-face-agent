import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'conversation_session.dart';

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

class SessionSyncClient {
  static const Duration requestTimeout = Duration(seconds: 3);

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

  Future<List<ConversationSession>> fetchSessions({
    String? since,
    required String deviceId,
  }) async {
    if (!isEnabled) return [];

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
        final rawSessions = switch (decoded) {
          {'sessions': final List sessions} => sessions,
          {'data': final List sessions} => sessions,
          final List sessions => sessions,
          _ => throw const FormatException('Expected a session list'),
        };

        return rawSessions
            .map(_sessionJsonFromRemote)
            .whereType<Map<String, dynamic>>()
            .map(ConversationSession.fromJson)
            .toList();
      } catch (e) {
        lastError = e;
      }
    }

    throw SessionSyncException(lastError!);
  }

  Future<void> pushSessions({
    required List<ConversationSession> sessions,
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
          // A batch-level acknowledgement cannot identify which rows won.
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

  Uri _buildUri(String baseUrl, String path, [Map<String, String>? query]) {
    final normalizedBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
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
    if (payload is Map<String, dynamic>) {
      return payload;
    }
    if (payload is String && payload.trim().isNotEmpty) {
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    }
    return raw;
  }

  if (raw is String && raw.trim().isNotEmpty) {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
  }

  return null;
}
