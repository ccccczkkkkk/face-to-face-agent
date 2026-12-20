import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'app_config.dart';
import 'app_session.dart';
import 'session_storage.dart';
import 'session_sync_client.dart';

enum SessionSyncOperation { download, upload, localStorage, configuration }

class SessionSyncFailure {
  final SessionSyncOperation operation;
  final Object error;

  const SessionSyncFailure(this.operation, this.error);
}

class SessionSyncService {
  static const String _syncCursorKey = 'sync_cursor';

  static SessionSyncClient? _client;
  static String? _deviceId;
  static Future<String>? _deviceIdFuture;
  static Future<void>? _backgroundPushFuture;
  static bool _pushAgainRequested = false;
  static final _failures = StreamController<SessionSyncFailure>.broadcast();

  static Stream<SessionSyncFailure> get failures => _failures.stream;

  @visibleForTesting
  static void resetForTest() {
    _client?.close();
    _client = null;
    _deviceId = null;
    _deviceIdFuture = null;
    _backgroundPushFuture = null;
    _pushAgainRequested = false;
  }

  static Future<List<AppSession>> loadLocalSessions() async {
    return _visibleSorted(await SessionStorage.loadSessions());
  }

  static Future<List<AppSession>> loadSessions() async {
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
      final cursor = (await SessionStorage.loadAppSetting(
        _syncCursorKey,
      )).trim();
      final fetchResult = await client.fetchSessionsResult(
        since: cursor.isEmpty ? null : cursor,
        deviceId: deviceId,
      );
      final remoteSessions = fetchResult.sessions;

      for (final session in remoteSessions) {
        await _ensureLocalImagesDownloaded(client, session);
        session.markSynced();
      }

      await SessionStorage.updateSessions(
        (latest) => _mergeSessions(latest, remoteSessions),
      );
      final nextCursor = fetchResult.serverTime?.trim() ?? '';
      if (nextCursor.isNotEmpty) {
        await SessionStorage.saveAppSetting(_syncCursorKey, nextCursor);
      }
      unawaited(_pushPendingFromStorage());

      return _visibleSorted(await SessionStorage.loadSessions());
    } catch (e) {
      debugPrint('Session sync pull failed: $e');
      _failures.add(SessionSyncFailure(SessionSyncOperation.download, e));
      unawaited(_pushPendingFromStorage());
      return loadLocalSessions();
    }
  }

  static Future<void> saveSession(AppSession session) async {
    session.markChanged();
    await SessionStorage.saveSession(session);
    unawaited(_pushPendingFromStorage());
  }

  static Future<void> deleteSession(AppSession session) async {
    session.markDeleted();
    await SessionStorage.saveSession(session);
    unawaited(_pushPendingFromStorage());
  }

  static Future<void> pushPending() async {
    await _pushPendingFromStorage();
  }

  static Future<void> applyModeDefaults(AppSession session) async {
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

  static Future<void> saveModeDefaults(AppSession session) async {
    await SessionStorage.saveModeDefaults(session.mode, {
      'transcriptionLanguage': session.transcriptionLanguage,
      'translationLanguage': session.translationLanguage,
      'summaryLanguage': session.summaryLanguage,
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
    existing?.close();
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
        final pending = sessions.where(_needsPush).toList();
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

  static Future<void> _pushSessions(List<AppSession> sessions) async {
    final client = _syncClient;
    if (!client.isEnabled || sessions.isEmpty) return;

    try {
      final deviceId = await _getDeviceId();
      final snapshots = <AppSession>[];
      for (final session in sessions) {
        final uploadedAny = await _uploadPendingImages(client, session);
        if (uploadedAny) {
          await SessionStorage.saveSession(session);
        }
        snapshots.add(AppSession.fromJson(session.toJson()));
      }
      await client.pushSessions(sessions: snapshots, deviceId: deviceId);
      await SessionStorage.updateSyncStatuses(snapshots, succeeded: true);
    } catch (e) {
      debugPrint('Session sync push failed: $e');
      _failures.add(SessionSyncFailure(SessionSyncOperation.upload, e));
      await SessionStorage.updateSyncStatuses(sessions, succeeded: false);
    }
  }

  static Future<bool> _uploadPendingImages(
    SessionSyncClient client,
    AppSession session,
  ) async {
    if (session.isDeleted || session.imageLearningPages.isEmpty) return false;
    var updated = false;
    final pages = [...session.imageLearningPages];
    for (var i = 0; i < pages.length; i++) {
      final page = pages[i];
      if (page.imageUploaded || page.imagePath.trim().isEmpty) continue;
      final file = File(page.imagePath);
      if (!await file.exists()) continue;
      final bytes = await file.readAsBytes();
      await client.uploadMedia(
        sessionId: session.id,
        pageId: page.pageId,
        bytes: bytes,
      );
      pages[i] = page.copyWith(imageUploaded: true);
      updated = true;
    }
    if (updated) {
      session.imageLearningPages = pages;
    }
    return updated;
  }

  static Future<void> _ensureLocalImagesDownloaded(
    SessionSyncClient client,
    AppSession session,
  ) async {
    if (session.isDeleted || session.imageLearningPages.isEmpty) return;
    final docs = await SessionStorage.documentsDirectory;
    final pages = [...session.imageLearningPages];
    var changed = false;
    for (var i = 0; i < pages.length; i++) {
      final page = pages[i];
      final existingFile = page.imagePath.trim().isEmpty
          ? null
          : File(page.imagePath);
      if (existingFile != null && await existingFile.exists()) continue;

      final targetDir = Directory(
        '${docs.path}${Platform.pathSeparator}FaceAgentMedia'
        '${Platform.pathSeparator}${session.id}',
      );
      final targetFile = File(
        '${targetDir.path}${Platform.pathSeparator}${page.pageId}.jpg',
      );
      if (await targetFile.exists()) {
        pages[i] = page.copyWith(imagePath: targetFile.path);
        changed = true;
        continue;
      }
      try {
        final bytes = await client.downloadMedia(
          sessionId: session.id,
          pageId: page.pageId,
        );
        if (bytes == null || bytes.isEmpty) continue;
        await targetDir.create(recursive: true);
        await targetFile.writeAsBytes(bytes, flush: true);
        pages[i] = page.copyWith(
          imagePath: targetFile.path,
          imageUploaded: true,
        );
        changed = true;
      } catch (e) {
        debugPrint('Media download failed for ${session.id}/${page.pageId}: $e');
      }
    }
    if (changed) {
      session.imageLearningPages = pages;
    }
  }

  static bool _needsPush(AppSession session) {
    return session.syncStatus != SessionSyncStatus.synced ||
        session.lastSyncedAt.trim().isEmpty;
  }

  static List<AppSession> _mergeSessions(
    List<AppSession> localSessions,
    List<AppSession> remoteSessions,
  ) {
    final byId = <String, AppSession>{
      for (final session in localSessions) session.id: session,
    };

    for (final remote in remoteSessions) {
      final local = byId[remote.id];
      if (local == null) {
        byId[remote.id] = remote;
        continue;
      }

      final localWasPending = _needsPush(local);
      final localTime = local.changedDate;
      final remoteTime = remote.changedDate;

      if (remote.isDeleted && !local.isDeleted) {
        if (!remoteTime.isBefore(localTime) || !localWasPending) {
          byId[remote.id] = remote;
        }
        continue;
      }
      if (local.isDeleted && !remote.isDeleted) {
        if (remoteTime.isAfter(localTime) && !localWasPending) {
          byId[remote.id] = remote;
        }
        continue;
      }
      if (local.isDeleted && remote.isDeleted) {
        if (remoteTime.isAfter(localTime)) {
          byId[remote.id] = remote;
        }
        continue;
      }

      // Preserve pending local edits if the remote snapshot is not newer.
      if (remoteTime.isAfter(localTime) ||
          (!localWasPending && !localTime.isAfter(remoteTime))) {
        final mergedTitle = _shouldUseRemoteTitle(local, remote);
        final next = remote;
        if (!mergedTitle && local.titleEditedByUser && !remote.titleEditedByUser) {
          next.title = local.title;
          next.titleEditedByUser = local.titleEditedByUser;
          next.markChanged();
        }
        byId[remote.id] = next;
      } else if (localWasPending) {
        // Keep local pending snapshot for upload.
        continue;
      } else if (_shouldUseRemoteTitle(local, remote)) {
        local.title = remote.title;
        local.titleEditedByUser = remote.titleEditedByUser;
        local.markChanged();
      }
    }

    return _allSorted(byId.values);
  }

  static bool _shouldUseRemoteTitle(AppSession local, AppSession remote) {
    if (remote.title.trim().isEmpty || remote.title == local.title) {
      return false;
    }
    if (local.titleEditedByUser != remote.titleEditedByUser) {
      return remote.titleEditedByUser;
    }
    return remote.changedDate.isAfter(local.changedDate);
  }

  static List<AppSession> _visibleSorted(Iterable<AppSession> sessions) {
    return _allSorted(sessions.where((session) => !session.isDeleted));
  }

  static List<AppSession> _allSorted(Iterable<AppSession> sessions) {
    final sorted = sessions.toList();
    sorted.sort(compareSessionOrder);
    return sorted;
  }

  static Future<String> _getDeviceId() {
    final cached = _deviceId;
    if (cached != null && cached.isNotEmpty) return Future.value(cached);
    return _deviceIdFuture ??= _loadOrCreateDeviceId().whenComplete(
      () => _deviceIdFuture = null,
    );
  }

  static Future<String> _loadOrCreateDeviceId() async {
    final file = await _deviceIdFile();
    if (await file.exists()) {
      final existing = (await file.readAsString()).trim();
      if (existing.isNotEmpty) return _deviceId = existing;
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
