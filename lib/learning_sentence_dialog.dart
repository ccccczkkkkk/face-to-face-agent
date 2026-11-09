import 'dart:async';

import 'package:flutter/material.dart';

import 'learning_client.dart';
import 'learning_models.dart';
import 'l10n/app_localizations.dart';

Future<void> showLearningSentenceDialog({
  required BuildContext context,
  required String sessionId,
  required LearningSegment segment,
  required List<LearningSegment> allSegments,
  required List<LearningLookupSnapshot> lookups,
  required VoidCallback onDataChanged,
  required ValueChanged<Object> onError,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.2),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (context, animation, secondaryAnimation) => SafeArea(
      child: Center(
        child: _LearningSentenceDialog(
          sessionId: sessionId,
          segment: segment,
          allSegments: allSegments,
          lookups: lookups,
          onDataChanged: onDataChanged,
          onError: onError,
        ),
      ),
    ),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.97, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _LearningSentenceDialog extends StatefulWidget {
  const _LearningSentenceDialog({
    required this.sessionId,
    required this.segment,
    required this.allSegments,
    required this.lookups,
    required this.onDataChanged,
    required this.onError,
  });

  final String sessionId;
  final LearningSegment segment;
  final List<LearningSegment> allSegments;
  final List<LearningLookupSnapshot> lookups;
  final VoidCallback onDataChanged;
  final ValueChanged<Object> onError;

  @override
  State<_LearningSentenceDialog> createState() =>
      _LearningSentenceDialogState();
}

class _LearningSentenceDialogState extends State<_LearningSentenceDialog> {
  static const _surface = Color(0xFFF8F8FB);
  static const _surfaceMuted = Color(0xFFEDEEF2);
  static const _accentSoft = Color(0xFFDCD9EC);
  static const _accentText = Color(0xFF67627F);

  final LearningClient _client = LearningClient();
  final TextEditingController _customController = TextEditingController();
  final Set<String> _pendingFollowups = {};
  final List<GlobalKey> _tokenKeys = [];
  Timer? _debounce;
  _TokenSelection? _selection;
  LearningLookupSnapshot? _activeLookup;
  late String _explanationLanguage;
  String _activeRequestId = '';
  bool _loadingTokens = false;
  bool _loadingLookup = false;
  bool _dragSelecting = false;
  bool _editDirty = false;
  bool _closing = false;
  bool _allowPop = false;
  Future<void>? _saveFuture;

  @override
  void initState() {
    super.initState();
    _explanationLanguage = _defaultExplanationLanguage(
      widget.segment.translationLanguage,
    );
    unawaited(_prepareSegment());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _client.close();
    _customController.dispose();
    super.dispose();
  }

  String _defaultExplanationLanguage(String language) {
    return switch (language) {
      'ja' => 'ja',
      'zh' || 'zh-Hans' || 'zh-Hant' => 'zh-Hans',
      _ => 'en',
    };
  }

  Future<void> _prepareSegment() async {
    if (widget.segment.sourceTokens.isNotEmpty) return;
    setState(() => _loadingTokens = true);
    try {
      final tokenized = await _client.tokenizeSegment(
        sessionId: widget.sessionId,
        segmentId: widget.segment.segmentId,
        text: widget.segment.sourceText,
        sourceLanguage: widget.segment.sourceLanguage,
        translationLanguage: widget.segment.translationLanguage,
      );
      if (!mounted) return;
      widget.segment.sourceLanguage = tokenized.sourceLanguage;
      widget.segment.sourceTokens = tokenized.sourceTokens;
      widget.onDataChanged();
      setState(() {});
    } catch (error) {
      if (mounted) widget.onError(error);
    } finally {
      if (mounted) setState(() => _loadingTokens = false);
    }
  }

  void _ensureTokenKeys(int count) {
    if (_tokenKeys.length == count) return;
    _tokenKeys
      ..clear()
      ..addAll(List.generate(count, (_) => GlobalKey()));
  }

  int? _tokenIndexAt(Offset globalPosition) {
    final tokens = widget.segment.sourceTokens;
    for (var index = 0; index < _tokenKeys.length; index++) {
      if (index >= tokens.length || !tokens[index].selectable) continue;
      final renderObject = _tokenKeys[index].currentContext?.findRenderObject();
      if (renderObject is! RenderBox || !renderObject.hasSize) continue;
      final localPosition = renderObject.globalToLocal(globalPosition);
      final bounds = Offset.zero & renderObject.size;
      if (bounds.contains(localPosition)) {
        return index;
      }
    }
    return null;
  }

  void _beginTokenSelection(Offset globalPosition) {
    final tokenIndex = _tokenIndexAt(globalPosition);
    if (tokenIndex == null) return;
    _debounce?.cancel();
    _activeRequestId = '';
    _dragSelecting = true;
    setState(() {
      _selection = _TokenSelection(
        segment: widget.segment,
        anchor: tokenIndex,
        extent: tokenIndex,
      );
      _activeLookup = _findCachedLookup(_selection!, _explanationLanguage);
      _loadingLookup = false;
    });
  }

  void _extendTokenSelection(Offset globalPosition) {
    if (!_dragSelecting || _selection == null) return;
    final tokenIndex = _tokenIndexAt(globalPosition);
    final tokens = widget.segment.sourceTokens;
    if (tokenIndex == null ||
        tokenIndex >= tokens.length ||
        !tokens[tokenIndex].selectable) {
      return;
    }
    final current = _selection;
    if (current == null || current.extent == tokenIndex) return;
    final next = current.copyWith(extent: tokenIndex);
    setState(() {
      _selection = next;
      _activeLookup = _findCachedLookup(next, _explanationLanguage);
    });
  }

  void _finishTokenSelection() {
    if (!_dragSelecting) return;
    _dragSelecting = false;
    _scheduleLookup();
  }

  Future<void> _editToken(int index) async {
    final tokens = widget.segment.sourceTokens;
    if (index < 0 || index >= tokens.length || !tokens[index].selectable) {
      return;
    }
    _dragSelecting = false;
    _debounce?.cancel();
    _activeRequestId = '';
    final token = tokens[index];
    final controller = TextEditingController(text: token.surface)
      ..selection = TextSelection(
        baseOffset: 0,
        extentOffset: token.surface.length,
      );
    final l10n = AppLocalizations.of(context)!;
    final replacement = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.learningEditTokenTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: l10n.learningEditTokenHint),
          onSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: Text(l10n.actionSave),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || replacement == null || replacement == token.surface) return;
    _applyTokenEdit(index, replacement);
  }

  void _applyTokenEdit(int index, String replacement) {
    final segment = widget.segment;
    final tokens = segment.sourceTokens;
    if (index < 0 || index >= tokens.length) return;
    final token = tokens[index];
    if (token.start < 0 ||
        token.end < token.start ||
        token.end > segment.sourceText.length) {
      widget.onError(
        StateError(AppLocalizations.of(context)!.learningEditOffsetError),
      );
      return;
    }
    if (segment.originalSourceText.isEmpty) {
      segment.originalSourceText = segment.sourceText;
    }
    final updatedText = segment.sourceText.replaceRange(
      token.start,
      token.end,
      replacement,
    );
    final offsetDelta = replacement.length - (token.end - token.start);
    final updatedTokens = <LearningToken>[];
    for (var tokenIndex = 0; tokenIndex < tokens.length; tokenIndex++) {
      final current = tokens[tokenIndex];
      if (tokenIndex < index) {
        updatedTokens.add(current);
      } else if (tokenIndex == index) {
        if (replacement.isNotEmpty) {
          updatedTokens.add(
            current.copyWith(
              surface: replacement,
              end: current.start + replacement.length,
              lemma: replacement,
              normalized: replacement,
              reading: '',
            ),
          );
        }
      } else {
        updatedTokens.add(
          current.copyWith(
            start: current.start + offsetDelta,
            end: current.end + offsetDelta,
          ),
        );
      }
    }
    setState(() {
      segment.sourceText = updatedText;
      segment.editedSourceText = updatedText;
      segment.editedAt = DateTime.now().toUtc().toIso8601String();
      segment.sourceTokens = updatedTokens;
      _tokenKeys.clear();
      _selection = null;
      _activeLookup = null;
      _loadingLookup = false;
      _editDirty = true;
    });
  }

  Future<void> _showTokenContextMenu(int index, Offset position) async {
    final overlay = Overlay.of(context).context.findRenderObject();
    if (overlay is! RenderBox) return;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(position.dx, position.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              const Icon(Icons.edit_rounded, size: 18),
              const SizedBox(width: 9),
              Text(AppLocalizations.of(context)!.sessionEdit),
            ],
          ),
        ),
      ],
    );
    if (action == 'edit' && mounted) await _editToken(index);
  }

  Future<void> _persistEdits() {
    return _saveFuture ??= _doPersistEdits();
  }

  Future<void> _doPersistEdits() async {
    if (!_editDirty) return;
    try {
      final saved = await _client.updateTranscriptSegment(
        sessionId: widget.sessionId,
        segment: widget.segment,
      );
      widget.segment.originalSourceText = saved.originalSourceText;
      widget.segment.editedSourceText = saved.editedSourceText;
      widget.segment.editedAt = saved.editedAt;
    } catch (error) {
      widget.onError(error);
    } finally {
      widget.onDataChanged();
    }
  }

  Future<void> _closeDialog() async {
    if (_closing) return;
    _closing = true;
    await _persistEdits();
    if (!mounted) return;
    setState(() => _allowPop = true);
    Navigator.pop(context);
  }

  LearningLookupSnapshot? _findCachedLookup(
    _TokenSelection selection,
    String language,
  ) {
    for (final lookup in widget.lookups.reversed) {
      if (lookup.segmentId == selection.segment.segmentId &&
          lookup.side == 'source' &&
          lookup.start == selection.start &&
          lookup.end == selection.end &&
          lookup.explanationLanguage == language) {
        return lookup;
      }
    }
    return null;
  }

  void _scheduleLookup() {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 300),
      () => unawaited(_lookupSelection()),
    );
  }

  Future<void> _lookupSelection() async {
    final selection = _selection;
    if (selection == null) return;
    final cached = _findCachedLookup(selection, _explanationLanguage);
    if (cached != null) {
      if (mounted) setState(() => _activeLookup = cached);
      return;
    }
    final requestId = 'lookup_${DateTime.now().microsecondsSinceEpoch}';
    _activeRequestId = requestId;
    setState(() => _loadingLookup = true);
    try {
      final result = await _client.lookup(
        requestId: requestId,
        sessionId: widget.sessionId,
        segmentId: widget.segment.segmentId,
        side: 'source',
        selectedText: selection.selectedText,
        normalizedText: selection.normalizedText,
        sentenceText: selection.sentenceText,
        nearbyContext: _nearbyContext(),
        start: selection.start,
        end: selection.end,
        tokenCount: selection.lastIndex - selection.firstIndex + 1,
        sourceLanguage: selection.language,
        explanationLanguage: _explanationLanguage,
      );
      if (!mounted || _activeRequestId != requestId) return;
      _upsertLookup(result);
      setState(() => _activeLookup = result);
      widget.onDataChanged();
    } catch (error) {
      if (mounted && _activeRequestId == requestId) widget.onError(error);
    } finally {
      if (mounted && _activeRequestId == requestId) {
        setState(() => _loadingLookup = false);
      }
    }
  }

  String _nearbyContext() {
    final index = widget.allSegments.indexWhere(
      (item) => item.segmentId == widget.segment.segmentId,
    );
    if (index < 0) return widget.segment.sourceText;
    final start = (index - 3).clamp(0, widget.allSegments.length);
    final end = (index + 4).clamp(0, widget.allSegments.length);
    return widget.allSegments
        .sublist(start, end)
        .map((item) => item.sourceText)
        .where((text) => text.trim().isNotEmpty)
        .join('\n');
  }

  void _upsertLookup(LearningLookupSnapshot lookup) {
    final index = widget.lookups.indexWhere(
      (item) => item.lookupId == lookup.lookupId,
    );
    if (index >= 0) {
      widget.lookups[index] = lookup;
    } else {
      widget.lookups.add(lookup);
    }
  }

  Future<void> _requestFollowup(String type, {String prompt = ''}) async {
    final lookup = _activeLookup;
    final pendingKey = type == 'custom' ? '$type:$prompt' : type;
    if (lookup == null || _pendingFollowups.contains(pendingKey)) return;
    final existing = lookup.followups.where(
      (item) =>
          item.promptType == type &&
          (type != 'custom' || item.promptText == prompt),
    );
    if (existing.isNotEmpty) return;
    setState(() => _pendingFollowups.add(pendingKey));
    try {
      final followup = await _client.followup(
        lookupId: lookup.lookupId,
        promptType: type,
        promptText: prompt,
      );
      if (!mounted || _activeLookup?.lookupId != lookup.lookupId) return;
      final updated = lookup.withFollowup(followup);
      _upsertLookup(updated);
      setState(() => _activeLookup = updated);
      widget.onDataChanged();
      if (type == 'custom') _customController.clear();
    } catch (error) {
      if (mounted) widget.onError(error);
    } finally {
      if (mounted) setState(() => _pendingFollowups.remove(pendingKey));
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return PopScope<void>(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_closeDialog());
      },
      child: Material(
        color: _surface,
        elevation: 18,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 640,
            maxHeight: size.height * 0.86,
            minWidth: size.width >= 680 ? 560 : size.width - 32,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 12),
                if (_loadingTokens)
                  const LinearProgressIndicator(minHeight: 3)
                else
                  _buildTokens(),
                const SizedBox(height: 14),
                _buildLanguagePicker(),
                const SizedBox(height: 14),
                if (_loadingLookup) const LinearProgressIndicator(minHeight: 3),
                if (!_loadingLookup) _buildLookupBody(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: _accentSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.translate_rounded, color: _accentText),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            l10n.learningDetailsTitle,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          onPressed: () => unawaited(_closeDialog()),
          icon: const Icon(Icons.close_rounded),
          color: const Color(0xFF666A78),
        ),
      ],
    );
  }

  Widget _buildTokens() {
    final tokens = widget.segment.sourceTokens;
    if (tokens.isEmpty) {
      return Text(
        AppLocalizations.of(context)!.learningSelectHint,
        style: const TextStyle(color: Color(0xFF7A7D89)),
      );
    }
    _ensureTokenKeys(tokens.length);
    return Wrap(
      spacing: 5,
      runSpacing: 6,
      children: [
        for (var index = 0; index < tokens.length; index++)
          _tokenChip(index, tokens[index]),
      ],
    );
  }

  Widget _tokenChip(int index, LearningToken token) {
    final selection = _selection;
    final selected =
        selection != null &&
        index >= selection.firstIndex &&
        index <= selection.lastIndex;
    if (!token.selectable) {
      return AnimatedContainer(
        key: _tokenKeys[index],
        duration: const Duration(milliseconds: 100),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? _accentSoft.withValues(alpha: 0.65) : null,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(token.surface, style: const TextStyle(fontSize: 14)),
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (details) => _beginTokenSelection(details.globalPosition),
      onTapUp: (_) => _finishTokenSelection(),
      onLongPress: () => unawaited(_editToken(index)),
      onSecondaryTapDown: (details) =>
          unawaited(_showTokenContextMenu(index, details.globalPosition)),
      onPanStart: (details) {
        if (!_dragSelecting) {
          _beginTokenSelection(details.globalPosition);
        }
      },
      onPanUpdate: (details) => _extendTokenSelection(details.globalPosition),
      onPanEnd: (_) => _finishTokenSelection(),
      onPanCancel: _finishTokenSelection,
      child: AnimatedContainer(
        key: _tokenKeys[index],
        duration: const Duration(milliseconds: 100),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? _accentSoft : _surfaceMuted,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          token.surface,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            color: selected ? _accentText : const Color(0xFF2A2D38),
          ),
        ),
      ),
    );
  }

  Widget _buildLanguagePicker() {
    final l10n = AppLocalizations.of(context)!;
    return DropdownButtonFormField<String>(
      initialValue: _explanationLanguage,
      decoration: InputDecoration(
        labelText: l10n.learningExplanationLanguage,
        filled: true,
        fillColor: _surfaceMuted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
      items: [
        DropdownMenuItem(value: 'zh-Hans', child: Text(l10n.languageChinese)),
        DropdownMenuItem(value: 'ja', child: Text(l10n.languageJapanese)),
        DropdownMenuItem(value: 'en', child: Text(l10n.languageEnglish)),
      ],
      onChanged: (value) {
        final selection = _selection;
        if (value == null || value == _explanationLanguage) return;
        setState(() {
          _explanationLanguage = value;
          _activeLookup = selection == null
              ? null
              : _findCachedLookup(selection, value);
        });
        if (selection != null) _scheduleLookup();
      },
    );
  }

  Widget _buildLookupBody() {
    final l10n = AppLocalizations.of(context)!;
    final lookup = _activeLookup;
    if (lookup == null) {
      return Text(
        l10n.learningSelectHint,
        style: const TextStyle(color: Color(0xFF7A7D89), height: 1.4),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _resultSection(l10n.learningMeaning, lookup.result['explanation']),
        _resultSection(l10n.learningReading, lookup.result['reading']),
        _resultSection(l10n.learningTranslation, lookup.result['translation']),
        _resultSection(
          l10n.learningPartOfSpeech,
          lookup.result['part_of_speech'],
        ),
        _resultSection(l10n.learningBreakdown, lookup.result['components']),
        _resultSection(l10n.learningUsageHint, lookup.result['usage_note']),
        const SizedBox(height: 6),
        Text(
          l10n.learningAskMore,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            _followupButton('common_usage', l10n.learningCommonUsage),
            _followupButton(
              'everyday_alternatives',
              l10n.learningEverydayAlternatives,
            ),
            _followupButton('context_grammar', l10n.learningContextGrammar),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _customController,
                minLines: 1,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: l10n.learningCustomQuestion,
                  filled: true,
                  fillColor: _surfaceMuted,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              onPressed: () {
                final prompt = _customController.text.trim();
                if (prompt.isNotEmpty) {
                  unawaited(_requestFollowup('custom', prompt: prompt));
                }
              },
              icon: const Icon(Icons.arrow_upward_rounded),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final followup in lookup.followups) _followupResult(followup),
      ],
    );
  }

  Widget _resultSection(String title, Object? value) {
    final text = value is Iterable
        ? value.map((item) => item.toString()).join('\n')
        : value?.toString() ?? '';
    if (text.trim().isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _surfaceMuted,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _accentText,
            ),
          ),
          const SizedBox(height: 4),
          SelectableText(text, style: const TextStyle(height: 1.4)),
        ],
      ),
    );
  }

  Widget _followupButton(String type, String label) {
    final existing =
        _activeLookup?.followups.any((item) => item.promptType == type) ??
        false;
    final pending = _pendingFollowups.contains(type);
    return ActionChip(
      avatar: pending
          ? const SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              existing ? Icons.check_rounded : Icons.auto_awesome_rounded,
              size: 16,
            ),
      label: Text(label),
      onPressed: existing || pending
          ? null
          : () => unawaited(_requestFollowup(type)),
    );
  }

  Widget _followupResult(LearningFollowup followup) {
    final l10n = AppLocalizations.of(context)!;
    final title = switch (followup.promptType) {
      'common_usage' => l10n.learningCommonUsage,
      'everyday_alternatives' => l10n.learningEverydayAlternatives,
      'context_grammar' => l10n.learningContextGrammar,
      _ => followup.promptText,
    };
    final answer =
        (followup.result['answer'] ??
                followup.result['explanation'] ??
                followup.result.values.join('\n'))
            .toString();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _surfaceMuted,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          SelectableText(answer),
        ],
      ),
    );
  }
}

class _TokenSelection {
  const _TokenSelection({
    required this.segment,
    required this.anchor,
    required this.extent,
  });

  final LearningSegment segment;
  final int anchor;
  final int extent;

  List<LearningToken> get tokens => segment.sourceTokens;
  int get firstIndex => anchor < extent ? anchor : extent;
  int get lastIndex => anchor > extent ? anchor : extent;
  bool get hasExtended => anchor != extent;
  int get start => tokens[firstIndex].start;
  int get end => tokens[lastIndex].end;
  String get sentenceText => segment.sourceText;
  String get selectedText => sentenceText.substring(start, end);
  String get normalizedText => tokens
      .sublist(firstIndex, lastIndex + 1)
      .map((item) => item.normalized)
      .join();
  String get language => segment.sourceLanguage;

  _TokenSelection copyWith({int? extent}) {
    return _TokenSelection(
      segment: segment,
      anchor: anchor,
      extent: extent ?? this.extent,
    );
  }
}
