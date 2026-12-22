import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_session.dart';
import 'image_learning_page.dart';
import 'l10n/app_localizations.dart';
import 'operation_feedback.dart';
import 'session_sync_service.dart';
import 'settings_page.dart';
import 'subtitle_session_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final List<AppSession> _sessions = [];
  Future<void>? _refreshFuture;
  bool _refreshing = false;
  StreamSubscription<SessionSyncFailure>? _syncFailureSubscription;

  bool get _isWindowsDesktop => !kIsWeb && Platform.isWindows;
  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  @override
  void initState() {
    super.initState();
    _syncFailureSubscription = SessionSyncService.failures.listen((failure) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final l10n = AppLocalizations.of(context)!;
      final reason = failureReason(l10n, failure.error);
      final message = switch (failure.operation) {
        SessionSyncOperation.download => l10n.syncDownloadFailed(reason),
        SessionSyncOperation.upload => l10n.syncUploadFailed(reason),
        SessionSyncOperation.localStorage => l10n.localStorageFailed(reason),
        SessionSyncOperation.configuration => l10n.syncAddressMissing,
      };
      showBottomMessage(context, message);
    });
    _refreshSessions(loadLocalFirst: true);
  }

  @override
  void dispose() {
    _syncFailureSubscription?.cancel();
    super.dispose();
  }

  Future<void> _refreshSessions({bool loadLocalFirst = false}) {
    return _refreshFuture ??= _performRefresh(
      loadLocalFirst: loadLocalFirst,
    ).whenComplete(() => _refreshFuture = null);
  }

  Future<void> _performRefresh({required bool loadLocalFirst}) async {
    setState(() => _refreshing = true);
    try {
      if (loadLocalFirst) {
        final local = await SessionSyncService.loadLocalSessions();
        if (!mounted) return;
        _replaceSessions(local);
      }
      final loaded = await SessionSyncService.loadSessions();
      if (!mounted) return;
      _mergeSyncedSessionsIntoView(loaded);
    } catch (error) {
      debugPrint('Home refresh failed: $error');
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      showBottomMessage(
        context,
        '${l10n.refreshFailed}\n${failureReason(l10n, error)}',
      );
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
    );
  }

  void _replaceSessions(List<AppSession> sessions) {
    setState(() {
      _sessions
        ..clear()
        ..addAll(sessions);
    });
  }

  void _mergeSyncedSessionsIntoView(List<AppSession> sessions) {
    final incomingById = <String, AppSession>{
      for (final session in sessions) session.id: session,
    };
    final existingIds = _sessions.map((session) => session.id).toSet();
    final additions = sessions
        .where((session) => !existingIds.contains(session.id))
        .toList();
    var hasUpdates = additions.isNotEmpty;

    for (final current in _sessions) {
      final incoming = incomingById[current.id];
      if (incoming != null &&
          (incoming.updatedAt != current.updatedAt ||
              incoming.title != current.title ||
              incoming.titleEditedByUser != current.titleEditedByUser ||
              incoming.syncStatus != current.syncStatus ||
              incoming.lastSyncedAt != current.lastSyncedAt)) {
        hasUpdates = true;
        break;
      }
    }
    if (!hasUpdates) return;

    setState(() {
      for (var index = 0; index < _sessions.length; index++) {
        final incoming = incomingById[_sessions[index].id];
        if (incoming != null &&
            !incoming.changedDate.isBefore(_sessions[index].changedDate)) {
          _sessions[index] = incoming;
        }
      }
      _sessions
        ..addAll(additions)
        ..sort(compareSessionOrder);
    });
  }

  Future<String?> _showSessionEditor({required String title}) async {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController(text: title);
    try {
      return await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.sessionEditDialogTitle),
          content: SizedBox(
            width: 420,
            child: TextField(
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                labelText: l10n.fieldTitle,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: Text(l10n.actionSave),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _editSession(AppSession session) async {
    final result = await _showSessionEditor(title: session.title);
    if (!mounted || result == null) return;
    final nextTitle = result.trim();
    if (nextTitle.isEmpty) return;
    final titleChanged = nextTitle != session.title;

    setState(() {
      session.title = nextTitle;
      session.titleEditedByUser = session.titleEditedByUser || titleChanged;
    });
    await SessionSyncService.saveSession(session);
  }

  Future<void> _deleteSession(AppSession session) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(l10n.sessionDeleteDialogTitle),
          content: Text(l10n.sessionDeleteConfirm(session.title)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.actionDelete),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    await SessionSyncService.deleteSession(session);
    if (!mounted) return;
    setState(() {
      _sessions.removeWhere((item) => item.id == session.id);
    });
  }

  Future<void> _showSessionActions(AppSession session) async {
    final l10n = AppLocalizations.of(context)!;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(l10n.sessionEdit),
                onTap: () => Navigator.pop(context, 'edit'),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(l10n.sessionDelete),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
            ],
          ),
        );
      },
    );

    await _handleSessionAction(session, action);
  }

  Future<void> _handleSessionAction(AppSession session, String? action) async {
    if (!mounted || action == null) return;
    if (action == 'edit') {
      await _editSession(session);
    } else if (action == 'delete') {
      await _deleteSession(session);
    }
  }

  Future<void> _showSessionContextMenu(
    AppSession session,
    Offset globalPosition,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final renderObject = Overlay.of(context).context.findRenderObject();
    if (renderObject is! RenderBox) return;
    final overlay = renderObject;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 1, 1),
        Offset.zero & overlay.size,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      items: [
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              const Icon(Icons.edit_outlined, size: 18),
              const SizedBox(width: 10),
              Text(l10n.sessionEdit),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              const Icon(Icons.delete_outline, size: 18),
              const SizedBox(width: 10),
              Text(l10n.sessionDelete),
            ],
          ),
        ),
      ],
    );

    await _handleSessionAction(session, action);
  }

  Future<void> _showCreateModeSheet() async {
    final mode = await showModalBottomSheet<SessionMode>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final l10n = AppLocalizations.of(context)!;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.createModeTitle,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                _CreateModeCard(
                  icon: Icons.subtitles_outlined,
                  tint: const Color(0xFF8A4B08),
                  title: l10n.sessionModeSubtitle,
                  description: l10n.createSubtitleDescription,
                  onTap: () => Navigator.pop(context, SessionMode.subtitle),
                ),
                const SizedBox(height: 10),
                _CreateModeCard(
                  icon: Icons.document_scanner_outlined,
                  tint: const Color(0xFF706A8C),
                  title: l10n.sessionModeImageLearning,
                  description: (_isAndroid || _isWindowsDesktop)
                      ? l10n.createImageLearningDescription
                      : l10n.imageLearningUnsupportedDescription,
                  enabled: _isAndroid || _isWindowsDesktop,
                  onTap: () => Navigator.pop(context, SessionMode.image),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (mode != null && mounted) await _createSession(mode);
  }

  Future<void> _createSession(SessionMode mode) async {
    final l10n = AppLocalizations.of(context)!;
    final session = AppSession(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: mode == SessionMode.image
          ? l10n.sessionModeImageLearning
          : l10n.sessionModeSubtitle,
      outline: '',
      mode: mode,
    );
    await SessionSyncService.applyModeDefaults(session);
    if (mode == SessionMode.image && session.transcriptionLanguage == 'auto') {
      session.transcriptionLanguage = 'ja';
    }

    setState(() {
      _sessions.insert(0, session);
    });
    await SessionSyncService.saveSession(session);
    if (!mounted) return;
    await _openSession(session);
  }

  Future<void> _openSession(AppSession session) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => session.mode == SessionMode.image
            ? ImageLearningPage(session: session)
            : SubtitleSessionPage(session: session),
      ),
    );

    if (!mounted) return;
    setState(() {});
  }

  DateTime _sessionDate(AppSession session) {
    final dt = session.createdDate;
    return DateTime(dt.year, dt.month, dt.day);
  }

  String _formatDateHeader(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}.${two(date.month)}.${two(date.day)}';
  }

  List<_SessionGroup> _buildSessionGroups() {
    final groups = <_SessionGroup>[];
    for (final session in _sessions) {
      final date = _sessionDate(session);
      if (groups.isEmpty || groups.last.date != date) {
        groups.add(_SessionGroup(date: date, sessions: [session]));
      } else {
        groups.last.sessions.add(session);
      }
    }
    return groups;
  }

  String _sessionPreview(AppSession session) {
    String collapse(String value) =>
        value.replaceAll('\n', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

    String truncate(String value, {int max = 56}) {
      if (value.length <= max) return value;
      return '${value.substring(0, max)}...';
    }

    for (final summary in session.summaryHistory) {
      final text = collapse(summary.textFor('source'));
      if (text.isNotEmpty) {
        return truncate(text);
      }
    }
    if (session.learningSegments.isNotEmpty) {
      for (final segment in session.learningSegments.reversed) {
        final text = collapse(segment.sourceText);
        if (text.isNotEmpty) return truncate(text);
      }
    }

    final outline = collapse(session.outline);
    if (outline.isNotEmpty) {
      return truncate(outline);
    }

    return session.title;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final sessionList = _buildSessionList(l10n);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.homeTitle),
        actions: [
          PopupMenuButton<String>(
            tooltip: l10n.menuMore,
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'refresh') {
                _refreshSessions();
              } else if (value == 'settings') {
                _openSettings();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'refresh',
                enabled: !_refreshing,
                child: Row(
                  children: [
                    const Icon(Icons.refresh_rounded, size: 20),
                    const SizedBox(width: 12),
                    Text(
                      _refreshing ? l10n.actionRefreshing : l10n.actionRefresh,
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'settings',
                child: Row(
                  children: [
                    const Icon(Icons.settings_outlined, size: 20),
                    const SizedBox(width: 12),
                    Text(l10n.settingsTitle),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'darkMode',
                enabled: false,
                child: Row(
                  children: [
                    const Icon(Icons.dark_mode_outlined, size: 20),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.darkMode),
                        Text(
                          l10n.featureComingSoon,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _isAndroid
          ? RefreshIndicator(onRefresh: _refreshSessions, child: sessionList)
          : sessionList,
      floatingActionButton: FloatingActionButton(
        onPressed: _showCreateModeSheet,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildSessionList(AppLocalizations l10n) {
    return _sessions.isEmpty
        ? CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text(l10n.homeEmpty)),
              ),
            ],
          )
        : ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 90),
            children: [
              for (final group in _buildSessionGroups()) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
                  child: Text(
                    _formatDateHeader(group.date),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF7A7D89),
                      letterSpacing: 0.45,
                    ),
                  ),
                ),
                for (final session in group.sessions) ...[
                  _SessionListCard(
                    session: session,
                    tint: session.mode == SessionMode.image
                        ? const Color(0xFF706A8C)
                        : const Color(0xFF8A4B08),
                    icon: session.mode == SessionMode.image
                        ? Icons.document_scanner_outlined
                        : Icons.subtitles_outlined,
                    preview: _sessionPreview(session),
                    onTap: () async {
                      await _openSession(session);
                    },
                    onLongPress: _isWindowsDesktop
                        ? null
                        : () async {
                            await _showSessionActions(session);
                          },
                    onSecondaryTapDown: _isWindowsDesktop
                        ? (details) async {
                            await _showSessionContextMenu(
                              session,
                              details.globalPosition,
                            );
                          }
                        : null,
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ],
          );
  }
}

class _CreateModeCard extends StatelessWidget {
  const _CreateModeCard({
    required this.icon,
    required this.tint,
    required this.title,
    required this.description,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String description;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final effectiveTint = enabled ? tint : const Color(0xFF9A9CA5);
    return Material(
      color: effectiveTint.withValues(alpha: 0.07),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: effectiveTint.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: effectiveTint),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: enabled
                            ? const Color(0xFF232632)
                            : const Color(0xFF777A85),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: Color(0xFF70737F),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: effectiveTint),
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionGroup {
  final DateTime date;
  final List<AppSession> sessions;

  _SessionGroup({required this.date, required this.sessions});
}

class _SessionListCard extends StatelessWidget {
  final AppSession session;
  final Color tint;
  final IconData icon;
  final String preview;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final GestureTapDownCallback? onSecondaryTapDown;

  const _SessionListCard({
    required this.session,
    required this.tint,
    required this.icon,
    required this.preview,
    required this.onTap,
    required this.onLongPress,
    required this.onSecondaryTapDown,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: tint.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        onLongPress: onLongPress,
        onSecondaryTapDown: onSecondaryTapDown,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: tint),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF232632),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.25,
                        color: Color(0xFF6A6C78),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: tint.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
