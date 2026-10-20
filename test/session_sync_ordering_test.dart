import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:face_agent/conversation_session.dart';
import 'package:face_agent/session_storage.dart';
import 'package:face_agent/session_sync_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/open.dart';

ConversationSession session(
  String id, {
  String? created,
  bool synced = false,
}) => ConversationSession(
  id: id,
  title: id,
  outline: '',
  createdAt: created ?? '2026-08-21T00:00:00Z',
  updatedAt: '2026-08-21T00:00:00Z',
  syncStatus: synced ? SessionSyncStatus.synced : SessionSyncStatus.pending,
  lastSyncedAt: synced ? '2026-08-21T00:00:00Z' : '',
  jaHistory: ['first'],
  zhHistory: ['translation'],
);

void main() {
  late Directory temp;

  setUpAll(() {
    if (Platform.isWindows) {
      // Use the app's bundled SQLite runtime when running tests on Windows.
      for (final config in ['Release', 'Debug']) {
        final dll = File('build/windows/x64/runner/$config/sqlite3.dll');
        if (dll.existsSync()) {
          open.overrideFor(
            OperatingSystem.windows,
            () => DynamicLibrary.open(dll.absolute.path),
          );
          break;
        }
      }
    }
  });

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('face_agent_sync_test_');
    SessionStorage.documentsDirectoryOverride = temp;
  });

  tearDown(() async {
    SessionStorage.documentsDirectoryOverride = null;
    await temp.delete(recursive: true);
  });

  test('Mixed downloaded and local sessions share descending date order', () {
    final sessions = [
      session('local', created: '2026-08-21T00:00:00Z'),
      session('new', created: '2026-08-26T00:00:00Z'),
      session('old-download', created: '2026-05-18T00:00:00Z'),
      session('other-download', created: '2026-08-25T00:00:00Z'),
      session('existing', created: '2026-08-06T00:00:00Z'),
    ]..sort(compareSessionOrder);
    expect(sessions.map((entry) => entry.id), [
      'new',
      'other-download',
      'local',
      'existing',
      'old-download',
    ]);
  });

  test(
    'Pull merges current rows, preserving edits and deletes made in flight',
    () async {
      final original = session('edited', synced: true);
      final removed = session('removed', synced: true);
      await SessionStorage.saveSessions([original, removed]);
      final remoteRemoved = ConversationSession.fromJson(removed.toJson());
      remoteRemoved.jaHistory.add('server has more content');
      final remotePayload = jsonEncode({
        'sessions': [
          original.toJson(),
          remoteRemoved.toJson(),
          session('downloaded', created: '2026-05-18T00:00:00Z').toJson(),
        ],
      });
      final entered = Completer<void>();
      final release = Completer<void>();
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      dotenv.testLoad(fileInput: 'SYNC_URL=http://127.0.0.1:${server.port}');
      server.listen((request) async {
        if (request.method == 'GET') {
          entered.complete();
          await release.future;
          request.response.write(remotePayload);
        } else {
          await request.drain<void>();
          request.response.write('{"status":"ok"}');
        }
        await request.response.close();
      });
      try {
        final pulling = SessionSyncService.loadSessions();
        await entered.future.timeout(const Duration(seconds: 5));
        final edited = ConversationSession.fromJson(original.toJson())
          ..title = 'Edited while downloading'
          ..titleEditedByUser = true;
        edited.jaHistory.add('second');
        edited.markChanged();
        removed.markDeleted();
        await SessionStorage.saveSessions([edited, removed]);
        release.complete();
        final visible = await pulling;
        await SessionSyncService.pushPending();
        final saved = await SessionStorage.loadSessions();
        expect(saved.firstWhere((entry) => entry.id == 'edited').jaHistory, [
          'first',
          'second',
        ]);
        expect(
          saved.firstWhere((entry) => entry.id == 'edited').title,
          'Edited while downloading',
        );
        expect(
          saved.firstWhere((entry) => entry.id == 'removed').isDeleted,
          isTrue,
        );
        expect(visible.map((entry) => entry.id), ['edited', 'downloaded']);
      } finally {
        if (!release.isCompleted) release.complete();
        await SessionSyncService.pushPending();
        await server.close(force: true);
      }
    },
  );

  for (final status in [200, 503]) {
    test(
      'Upload HTTP $status never rewrites content edited during the request',
      () async {
        await SessionStorage.saveSession(session('recording'));
        final entered = Completer<void>();
        final release = Completer<void>();
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        dotenv.testLoad(fileInput: 'SYNC_URL=http://127.0.0.1:${server.port}');
        server.listen((request) async {
          await request.drain<void>();
          if (!entered.isCompleted) entered.complete();
          await release.future;
          request.response.statusCode = status;
          request.response.write('{"status":"ok"}');
          await request.response.close();
        });
        try {
          final uploading = SessionSyncService.pushPending();
          await entered.future.timeout(const Duration(seconds: 5));
          final edited = session('recording');
          edited.jaHistory.add('new audio');
          edited.markChanged();
          await SessionStorage.saveSession(edited);
          release.complete();
          await uploading;
          final saved = (await SessionStorage.loadSessions()).single;
          expect(saved.jaHistory, ['first', 'new audio']);
          expect(saved.syncStatus, SessionSyncStatus.pending);
        } finally {
          if (!release.isCompleted) release.complete();
          await server.close(force: true);
        }
      },
    );
  }

  test(
    'Matching acknowledgements update only sync state; saves freeze input',
    () async {
      final original = session('snapshot');
      final saving = SessionStorage.saveSession(original);
      original.jaHistory.add('not saved yet');
      await saving;
      final sent = (await SessionStorage.loadSessions()).single;
      expect(sent.jaHistory, ['first']);
      await SessionStorage.updateSyncStatus(sent, succeeded: true);
      final saved = (await SessionStorage.loadSessions()).single;
      expect(saved.syncStatus, SessionSyncStatus.synced);
      expect(saved.jaHistory, ['first']);
    },
  );
}
