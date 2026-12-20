import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import 'app_session.dart';

class SessionStorage {
  static const String _legacyJsonFileName = 'sessions.json';
  static const String _dbFileName = 'face_agent.sqlite3';

  static Future<void> _queue = Future.value();
  static Database? _db;
  static String? _openDbPath;

  @visibleForTesting
  static Directory? documentsDirectoryOverride;

  @visibleForTesting
  static Future<void> resetForTest() async {
    await _runExclusive(() async {
      _closeDatabase();
    });
  }

  static Future<Directory> get documentsDirectory async =>
      documentsDirectoryOverride ?? await getApplicationDocumentsDirectory();

  static Future<List<AppSession>> loadSessions() {
    return _runExclusive(() async {
      final db = await _getDatabase();
      return _readSessions(db);
    });
  }

  static List<AppSession> _readSessions(Database db) {
    final rows = db.select(
      'SELECT payload_json FROM sessions ORDER BY created_at DESC, updated_at DESC',
    );
    final sessions = <AppSession>[];
    for (final row in rows) {
      final session = _decodeSessionJson(row['payload_json']);
      if (session != null) sessions.add(session);
    }
    return sessions;
  }

  static AppSession? _decodeSessionJson(dynamic raw) {
    if (raw is! String || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return _sessionFromDecoded(decoded);
    } catch (_) {
      return null;
    }
  }

  static AppSession? _sessionFromDecoded(dynamic decoded) {
    try {
      if (decoded is Map<String, dynamic>) {
        return AppSession.fromJson(decoded);
      }
      if (decoded is Map) {
        return AppSession.fromJson(
          decoded.map((key, value) => MapEntry(key.toString(), value)),
        );
      }
    } catch (_) {
      // Skip malformed legacy rows cleanly.
    }
    return null;
  }

  static Future<void> updateSessions(
    List<AppSession> Function(List<AppSession>) update,
  ) {
    return _runExclusive(() async {
      final db = await _getDatabase();
      db.execute('BEGIN IMMEDIATE');
      try {
        final merged = update(_readSessions(db));
        for (final session in merged) {
          _upsertSession(db, session);
        }
        db.execute('COMMIT');
      } catch (_) {
        db.execute('ROLLBACK');
        rethrow;
      }
    });
  }

  static Future<void> updateSyncStatuses(
    List<AppSession> sentSnapshots, {
    required bool succeeded,
  }) {
    if (sentSnapshots.isEmpty) return Future.value();
    final expectedById = <String, String>{
      for (final sent in sentSnapshots) sent.id: jsonEncode(sent.toJson()),
    };
    return _runExclusive(() async {
      final db = await _getDatabase();
      db.execute('BEGIN IMMEDIATE');
      try {
        for (final entry in expectedById.entries) {
          final rows = db.select(
            'SELECT payload_json FROM sessions WHERE id = ?',
            [entry.key],
          );
          if (rows.isEmpty) continue;
          final current = _decodeSessionJson(rows.first['payload_json']);
          if (current == null) continue;
          // Only acknowledge when no newer local edit happened during upload.
          if (jsonEncode(current.toJson()) == entry.value) {
            if (succeeded) {
              current.markSynced();
            } else {
              current.markSyncFailed();
            }
            _upsertSession(db, current);
          }
        }
        db.execute('COMMIT');
      } catch (_) {
        db.execute('ROLLBACK');
        rethrow;
      }
    });
  }

  static Future<void> updateSyncStatus(
    AppSession sent, {
    required bool succeeded,
  }) {
    return updateSyncStatuses([sent], succeeded: succeeded);
  }

  static Future<void> saveSessions(List<AppSession> sessions) {
    final snapshots = sessions
        .map((session) => AppSession.fromJson(session.toJson()))
        .toList();
    return _runExclusive(() async {
      final db = await _getDatabase();
      db.execute('BEGIN IMMEDIATE');
      try {
        for (final session in snapshots) {
          _upsertSession(db, session);
        }
        db.execute('COMMIT');
      } catch (_) {
        db.execute('ROLLBACK');
        rethrow;
      }
    });
  }

  static Future<void> saveSession(AppSession session) {
    return saveSessions([session]);
  }

  static Future<String> loadAppSetting(String key) {
    return _runExclusive(() async {
      final db = await _getDatabase();
      final rows = db.select(
        'SELECT value_json FROM app_settings WHERE key = ? LIMIT 1',
        [key],
      );
      if (rows.isEmpty) return '';
      final raw = rows.first['value_json'];
      if (raw is! String || raw.trim().isEmpty) return '';
      try {
        final decoded = jsonDecode(raw);
        return decoded is String ? decoded : raw;
      } catch (_) {
        return raw;
      }
    });
  }

  static Future<void> saveAppSetting(String key, String value) {
    return _runExclusive(() async {
      final db = await _getDatabase();
      _upsertSetting(db, key, jsonEncode(value));
    });
  }

  static Future<Map<String, String>> loadModeDefaults(SessionMode mode) {
    return _runExclusive(() async {
      final db = await _getDatabase();
      final rows = db.select(
        'SELECT value_json FROM app_settings WHERE key = ? LIMIT 1',
        [_modeDefaultsKey(mode)],
      );
      if (rows.isEmpty) return const <String, String>{};
      final raw = rows.first['value_json'];
      if (raw is! String || raw.trim().isEmpty) return const <String, String>{};
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map) return const <String, String>{};
        return {
          for (final entry in decoded.entries)
            entry.key.toString(): entry.value?.toString() ?? '',
        };
      } catch (_) {
        return const <String, String>{};
      }
    });
  }

  static Future<void> saveModeDefaults(
    SessionMode mode,
    Map<String, String> defaults,
  ) {
    return _runExclusive(() async {
      final db = await _getDatabase();
      _upsertSetting(db, _modeDefaultsKey(mode), jsonEncode(defaults));
    });
  }

  static void _upsertSetting(Database db, String key, String valueJson) {
    db.execute(
      '''
      INSERT INTO app_settings (key, value_json, updated_at)
      VALUES (?, ?, ?)
      ON CONFLICT(key) DO UPDATE SET
        value_json = excluded.value_json,
        updated_at = excluded.updated_at
      ''',
      [key, valueJson, DateTime.now().toUtc().toIso8601String()],
    );
  }

  static Future<T> _runExclusive<T>(Future<T> Function() action) {
    final next = _queue.then((_) => action());
    _queue = next.then<void>((_) {}, onError: (_) {});
    return next;
  }

  static Future<Database> _getDatabase() async {
    final file = await _databaseFile();
    final targetPath = file.path;
    final existing = _db;
    if (existing != null && _openDbPath == targetPath && file.existsSync()) {
      return existing;
    }
    _closeDatabase();
    final db = sqlite3.open(targetPath);
    db.execute('PRAGMA journal_mode=WAL');
    db.execute('PRAGMA busy_timeout=5000');
    _initDatabase(db);
    await _migrateLegacyJsonIfNeeded(db);
    _db = db;
    _openDbPath = targetPath;
    return db;
  }

  static void _closeDatabase() {
    final existing = _db;
    _db = null;
    _openDbPath = null;
    existing?.dispose();
  }

  static void _initDatabase(Database db) {
    db.execute('''
      CREATE TABLE IF NOT EXISTS sessions (
        id TEXT PRIMARY KEY,
        mode TEXT NOT NULL DEFAULT '',
        title TEXT NOT NULL DEFAULT '',
        outline TEXT NOT NULL DEFAULT '',
        payload_json TEXT NOT NULL,
        created_at TEXT NOT NULL DEFAULT '',
        updated_at TEXT NOT NULL DEFAULT '',
        deleted_at TEXT NOT NULL DEFAULT '',
        source_device_id TEXT NOT NULL DEFAULT ''
      )
    ''');
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_sessions_updated_at ON sessions(updated_at)',
    );
    db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value_json TEXT NOT NULL,
        updated_at TEXT NOT NULL DEFAULT ''
      )
    ''');
  }

  static Future<void> _migrateLegacyJsonIfNeeded(Database db) async {
    final existingCount = db.select('SELECT COUNT(*) AS count FROM sessions');
    final count = existingCount.isEmpty
        ? 0
        : existingCount.first['count'] as int;
    if (count > 0) return;

    final legacy = await _legacyJsonFile();
    final sessions = await _loadLegacyJsonSessions(legacy);
    if (sessions.isEmpty) return;

    db.execute('BEGIN IMMEDIATE');
    try {
      for (final session in sessions) {
        _upsertSession(db, session);
      }
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  static Future<List<AppSession>> _loadLegacyJsonSessions(File file) async {
    try {
      if (!await file.exists()) return [];
      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];
      final decoded = jsonDecode(content);
      if (decoded is! List<dynamic>) return [];
      final sessions = <AppSession>[];
      for (final entry in decoded) {
        final session = _sessionFromDecoded(entry);
        if (session != null) sessions.add(session);
      }
      return sessions;
    } catch (_) {
      return [];
    }
  }

  static void _upsertSession(Database db, AppSession session) {
    final payload = jsonEncode(session.toJson());
    db.execute(
      '''
      INSERT INTO sessions (
        id, mode, title, outline, payload_json,
        created_at, updated_at, deleted_at, source_device_id
      )
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        mode = excluded.mode,
        title = excluded.title,
        outline = excluded.outline,
        payload_json = excluded.payload_json,
        created_at = excluded.created_at,
        updated_at = excluded.updated_at,
        deleted_at = excluded.deleted_at,
        source_device_id = excluded.source_device_id
      ''',
      [
        session.id,
        session.mode.name,
        session.title,
        session.outline,
        payload,
        session.createdAt,
        session.updatedAt,
        session.deletedAt,
        '',
      ],
    );
  }

  static Future<File> _databaseFile() async {
    final dir = await documentsDirectory;
    return File('${dir.path}/$_dbFileName');
  }

  static Future<File> _legacyJsonFile() async {
    final dir = await documentsDirectory;
    return File('${dir.path}/$_legacyJsonFileName');
  }

  static String _modeDefaultsKey(SessionMode mode) {
    return 'mode_defaults_${mode.name}';
  }
}
