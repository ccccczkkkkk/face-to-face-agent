import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'app_config.dart';
import 'conversation_session.dart';
import 'session_storage.dart';
import 'session_sync_client.dart';

enum SessionSyncOperation { download, upload, localStorage, configuration }

class SessionSyncFailure {
  final SessionSyncOperation operation;
  final Object error;

  const SessionSyncFailure(this.operation, this.error);
}

class SessionSyncService {
  static SessionSyncClient? _client;
  static String? _deviceId;
  static Future<void>? _backgroundPushFuture;
  static bool _pushAgainRequested = false;
  static final _failures = StreamController<SessionSyncFailure>.broadcast();

  static Stream<SessionSyncFailure> get failures => _failures.stream;

  static Future<List<ConversationSession>> loadLocalSessions() async {
    return _visibleSorted(await SessionStorage.loadSessions());
  }

  static Future<List<ConversationSession>> loadSessions() async {
    final localSessions = await SessionStorage.loadSessions();
    final client = _syncClient;
    if (!client.isEnabled) {
      _failures.add(
        SessionSyncFailure(
          SessionSyncOperation.configuration,
          StateError('Sync URL is missing'),
        ),
      );
      return _visibleSorted(localSessions);
    }

    try {
      final deviceId = await _getDeviceId();
      // HTTP runs outside the local write queue. Merge against the latest
      // SQLite rows in one transaction after the response arrives.
      final remoteSessions = await client.fetchSessions(
        since: null,
        deviceId: deviceId,
      );

      for (final session in remoteSessions) {
        session.markSynced();
      }

      await SessionStorage.updateSessions(
        (latest) => _mergeSessions(latest, remoteSessions),
      );
      unawaited(_pushPendingFromStorage());

      return _visibleSorted(await SessionStorage.loadSessions());
    } catch (e) {
      debugPrint('Session sync pull failed: $e');
      _failures.add(SessionSyncFailure(SessionSyncOperation.download, e));
      unawaited(_pushPendingFromStorage());
      return loadLocalSessions();
    }
  }

  static Future<void> saveSession(ConversationSession session) async {
    session.markChanged();
    await SessionStorage.saveSession(session);
    unawaited(_pushPendingFromStorage());
  }

  static Future<void> deleteSession(ConversationSession session) async {
    session.markDeleted();
    await SessionStorage.saveSession(session);
  }

  static Future<void> pushPending() async {
    await _pushPendingFromStorage();
  }

  static Future<void> applyModeDefaults(ConversationSession session) async {
    final defaults = await SessionStorage.loadModeDefaults(session.mode);
    if (defaults.isEmpty) return;

    final transcriptionLanguage = defaults['transcriptionLanguage'];
    if (transcriptionLanguage != null && transcriptionLanguage.isNotEmpty) {
      session.transcriptionLanguage = transcriptionLanguage;
    }

    final translationLanguage = defaults['translationLanguage'];
    if (translationLanguage != null && translationLanguage.isNotEmpty) {
      session.translationLanguage = translationLanguage;
    }

    final summaryLanguage = defaults['summaryLanguage'];
    if (summaryLanguage != null && summaryLanguage.isNotEmpty) {
      session.summaryLanguage = summaryLanguage;
    }

    final importantEventLanguage = defaults['importantEventLanguage'];
    if (importantEventLanguage != null && importantEventLanguage.isNotEmpty) {
      session.importantEventLanguage = importantEventLanguage;
    }

    final windowsRecordingMode = defaults['windowsRecordingMode'];
    if (windowsRecordingMode != null && windowsRecordingMode.isNotEmpty) {
      session.windowsRecordingMode = windowsRecordingMode;
    }

    final androidSubtitleAudioMode = defaults['androidSubtitleAudioMode'];
    if (androidSubtitleAudioMode != null &&
        androidSubtitleAudioMode.isNotEmpty) {
      session.androidSubtitleAudioMode = androidSubtitleAudioMode;
    }
  }

  static Future<void> saveModeDefaults(ConversationSession session) async {
    await SessionStorage.saveModeDefaults(session.mode, {
      'transcriptionLanguage': session.transcriptionLanguage,
      'translationLanguage': session.translationLanguage,
      'summaryLanguage': session.summaryLanguage,
      'importantEventLanguage': session.importantEventLanguage,
      'windowsRecordingMode': session.windowsRecordingMode,
      'androidSubtitleAudioMode': session.androidSubtitleAudioMode,
    });
  }

  static SessionSyncClient get _syncClient {
    final baseUrls = AppConfig.syncUrls;
    final existing = _client;
    final cacheKey = baseUrls.join('|');
    if (existing != null && existing.cacheKey == cacheKey) {
      return existing;
    }
    return _client = SessionSyncClient(baseUrls: baseUrls);
  }

  static Future<void> _pushPendingFromStorage() {
    final running = _backgroundPushFuture;
    if (running != null) {
      _pushAgainRequested = true;
      return running;
    }
    return _backgroundPushFuture = _runPushLoop();
  }

  static Future<void> _runPushLoop() async {
    try {
      do {
        _pushAgainRequested = false;
        final sessions = await SessionStorage.loadSessions();
        final pending = sessions
            .where((session) => !session.isDeleted && _needsPush(session))
            .toList();
        await _pushSessions(pending);
      } while (_pushAgainRequested);
    } catch (error) {
      debugPrint('Session background sync failed: $error');
      _failures.add(
        SessionSyncFailure(SessionSyncOperation.localStorage, error),
      );
    } finally {
      _backgroundPushFuture = null;
    }
  }

  static Future<void> _pushSessions(List<ConversationSession> sessions) async {
    final client = _syncClient;
    if (!client.isEnabled || sessions.isEmpty) return;

    try {
      final deviceId = await _getDeviceId();
      await client.pushSessions(sessions: sessions, deviceId: deviceId);
      for (final session in sessions) {
        await SessionStorage.updateSyncStatus(session, succeeded: true);
      }
    } catch (e) {
      debugPrint('Session sync push failed: $e');
      _failures.add(SessionSyncFailure(SessionSyncOperation.upload, e));
      for (final session in sessions) {
        await SessionStorage.updateSyncStatus(session, succeeded: false);
      }
    }
  }

  static bool _needsPush(ConversationSession session) {
    if (session.isDeleted) return false;
    return session.syncStatus != SessionSyncStatus.synced ||
        session.lastSyncedAt.trim().isEmpty;
  }

  static List<ConversationSession> _mergeSessions(
    List<ConversationSession> localSessions,
    List<ConversationSession> remoteSessions,
  ) {
    final byId = <String, ConversationSession>{
      for (final session in localSessions) session.id: session,
    };

    for (final remote in remoteSessions) {
      final local = byId[remote.id];
      if (local == null) {
        byId[remote.id] = remote;
        continue;
      }
      if (local.isDeleted || remote.isDeleted) continue;

      final localWasPending = _needsPush(local);
      final useRemoteTitle = _shouldUseRemoteTitle(local, remote);
      final mergedTitle = useRemoteTitle ? remote.title : local.title;
      final mergedTitleEditedByUser = useRemoteTitle
          ? remote.titleEditedByUser
          : local.titleEditedByUser;

      // Same-id sessions are snapshots. Prefer the snapshot that contains more
      // transcript/translation/summary content, but never overwrite a local
      // pending edit with a remote snapshot.
      final localScore = _contentScore(local);
      final remoteScore = _contentScore(remote);
      if (localScore > remoteScore) {
        local.markChanged();
      } else if (remoteScore > localScore && !localWasPending) {
        byId[remote.id] = remote;
      }

      final merged = byId[remote.id]!;
      if (merged.title != mergedTitle ||
          merged.titleEditedByUser != mergedTitleEditedByUser) {
        merged.title = mergedTitle;
        merged.titleEditedByUser = mergedTitleEditedByUser;
        merged.markChanged();
      }
    }

    return _allSorted(byId.values);
  }

  static bool _shouldUseRemoteTitle(
    ConversationSession local,
    ConversationSession remote,
  ) {
    if (remote.title.trim().isEmpty || remote.title == local.title) {
      return false;
    }
    if (local.titleEditedByUser != remote.titleEditedByUser) {
      return remote.titleEditedByUser;
    }
    return remote.changedDate.isAfter(local.changedDate);
  }

  static List<ConversationSession> _visibleSorted(
    Iterable<ConversationSession> sessions,
  ) {
    return _allSorted(sessions.where((session) => !session.isDeleted));
  }

  static List<ConversationSession> _allSorted(
    Iterable<ConversationSession> sessions,
  ) {
    final sorted = sessions.toList();
    sorted.sort(compareSessionOrder);
    return sorted;
  }

  static int _contentScore(ConversationSession session) {
    int textLength(Iterable<String> values) {
      return values.fold<int>(0, (sum, value) => sum + value.trim().length);
    }

    final summaryTextLength = session.summaryHistory.fold<int>(
      0,
      (sum, entry) =>
          sum +
          textLength(entry.summaries.values) +
          entry.noteSource.trim().length +
          entry.items.fold<int>(
            0,
            (itemSum, item) =>
                itemSum +
                textLength(item.texts.values) +
                item.kind.trim().length +
                item.priority.trim().length +
                item.urgency.trim().length,
          ),
    );
    final assistTextLength = session.assistHistory.fold<int>(
      0,
      (sum, turn) =>
          sum +
          turn.request.trim().length +
          turn.answer.trim().length +
          turn.error.trim().length +
          turn.expressions.fold<int>(
            0,
            (expressionSum, expression) =>
                expressionSum +
                expression.text.trim().length +
                expression.reading.trim().length +
                expression.meaning.trim().length +
                expression.tone.trim().length,
          ),
    );
    final learningTextLength =
        session.learningSegments.fold<int>(
          0,
          (sum, segment) =>
              sum +
              segment.sourceText.trim().length +
              segment.translationText.trim().length,
        ) +
        session.learningLookups.fold<int>(
          0,
          (sum, lookup) =>
              sum +
              lookup.selectedText.trim().length +
              lookup.result.toString().length +
              lookup.followups.fold<int>(
                0,
                (followupSum, followup) =>
                    followupSum + followup.result.toString().length,
              ),
        );
    final imageTextLength = session.imageLearningPages.fold<int>(
      0,
      (sum, page) =>
          sum +
          page.regions.fold<int>(
            0,
            (regionSum, region) =>
                regionSum + region.originalText.trim().length,
          ),
    );

    return session.jaHistory.length * 1000000 +
        session.zhHistory.length * 1000000 +
        session.summaryHistory.length * 1000000 +
        session.assistHistory.length * 100000 +
        session.learningSegments.length * 1000000 +
        session.learningLookups.length * 100000 +
        session.imageLearningPages.length * 1000000 +
        session.suggestionHistory.length * 100000 +
        textLength(session.jaHistory) +
        textLength(session.zhHistory) +
        textLength(session.suggestionHistory) +
        summaryTextLength +
        assistTextLength +
        learningTextLength +
        imageTextLength;
  }

  static Future<String> _getDeviceId() async {
    final cached = _deviceId;
    if (cached != null && cached.isNotEmpty) return cached;

    final file = await _deviceIdFile();
    if (await file.exists()) {
      final existing = (await file.readAsString()).trim();
      if (existing.isNotEmpty) {
        return _deviceId = existing;
      }
    }

    final random = Random.secure().nextInt(0x7fffffff).toRadixString(16);
    final generated = 'device_${DateTime.now().microsecondsSinceEpoch}_$random';
    await file.writeAsString(generated, flush: true);
    return _deviceId = generated;
  }

  static Future<File> _deviceIdFile() async {
    final dir = await SessionStorage.documentsDirectory;
    return File('${dir.path}/sync_device_id.txt');
  }
}
