import 'dart:async';
import 'dart:io';

import 'package:face_agent/conversation_session.dart';
import 'package:face_agent/l10n/app_localizations_zh.dart';
import 'package:face_agent/operation_feedback.dart';
import 'package:face_agent/session_sync_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('A skipped or invalid HTTP 200 upload is not acknowledged', () async {
    for (final body in ['{"status":"ok","skipped":1}', '{}']) {
      var requests = 0;
      final client = SessionSyncClient(
        baseUrls: ['http://first.test', 'http://second.test'],
        httpClient: MockClient((_) async {
          requests++;
          return http.Response(body, 200);
        }),
      );
      final conflict = body.contains('skipped');
      await expectLater(
        client.pushSessions(
          sessions: [ConversationSession(id: 's', title: 's', outline: '')],
          deviceId: 'test',
        ),
        throwsA(
          conflict
              ? isA<SessionSyncConflictException>()
              : isA<SessionSyncException>().having(
                  (error) => error.cause,
                  'cause',
                  isA<FormatException>(),
                ),
        ),
      );
      if (conflict) expect(requests, 1);
    }
    final l10n = AppLocalizationsZh();
    expect(
      failureReason(l10n, const SessionSyncConflictException(1)),
      l10n.syncConflictRetry,
    );
  });

  test(
    'A successful fallback does not report the first address failure',
    () async {
      final visited = <String>[];
      final client = SessionSyncClient(
        baseUrls: ['http://first.test', 'http://second.test'],
        httpClient: MockClient((request) async {
          visited.add(request.url.host);
          return request.url.host == 'first.test'
              ? http.Response('Unavailable', 503)
              : http.Response('{"sessions": []}', 200);
        }),
      );
      expect(await client.fetchSessions(deviceId: 'test'), isEmpty);
      expect(visited, ['first.test', 'second.test']);
    },
  );

  test('Timeout retains its cause for a localized bottom message', () async {
    final timeout = TimeoutException('test timeout');
    final client = SessionSyncClient(
      baseUrl: 'http://offline.test',
      httpClient: MockClient((_) async => throw timeout),
    );
    await expectLater(
      client.fetchSessions(deviceId: 'test'),
      throwsA(
        isA<SessionSyncException>().having(
          (error) => error.cause,
          'cause',
          same(timeout),
        ),
      ),
    );
    final l10n = AppLocalizationsZh();
    expect(
      failureReason(l10n, SessionSyncException(timeout)),
      l10n.failureTimeout,
    );
  });

  test(
    'HTTP errors and malformed replies are not silently treated as empty',
    () async {
      for (final response in [
        http.Response('Denied', 401),
        http.Response('{}', 200),
      ]) {
        final client = SessionSyncClient(
          baseUrl: 'http://server.test',
          httpClient: MockClient((_) async => response),
        );
        final Matcher cause = response.statusCode == 401
            ? isA<HttpException>().having(
                (error) => error.message,
                'status',
                'HTTP 401',
              )
            : isA<FormatException>();
        await expectLater(
          client.fetchSessions(deviceId: 'test'),
          throwsA(
            isA<SessionSyncException>().having(
              (error) => error.cause,
              'cause',
              cause,
            ),
          ),
        );
      }
    },
  );
}
