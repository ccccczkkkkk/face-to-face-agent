import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'learning_client.dart';
import 'learning_models.dart';
import 'learning_window_controller.dart';
import 'l10n/app_localizations.dart';

class LearningWorkspace extends StatefulWidget {
  const LearningWorkspace({
    super.key,
    required this.sessionId,
    required this.segments,
    required this.lookups,
    required this.currentLine,
    required this.transcriptionLanguage,
    required this.translationLanguage,
    required this.onTranscriptionLanguageChanged,
    required this.onTranslationLanguageChanged,
    required this.onDataChanged,
    required this.onError,
  });

  final String sessionId;
  final List<LearningSegment> segments;
  final List<LearningLookupSnapshot> lookups;
  final String currentLine;
  final String transcriptionLanguage;
  final String translationLanguage;
  final ValueChanged<String> onTranscriptionLanguageChanged;
  final ValueChanged<String> onTranslationLanguageChanged;
  final VoidCallback onDataChanged;
  final ValueChanged<Object> onError;

  @override
  State<LearningWorkspace> createState() => _LearningWorkspaceState();
}

class _LearningWorkspaceState extends State<LearningWorkspace> {
  final LearningClient _client = LearningClient();
  final LearningWindowController _windowController = LearningWindowController();
  final TextEditingController _customController = TextEditingController();
  final ValueNotifier<int> _sheetRevision = ValueNotifier(0);
  Timer? _debounce;
  _TokenSelection? _selection;
  LearningLookupSnapshot? _activeLookup;
  String _explanationLanguage = 'en';
  String _activeRequestId = '';
  bool _loading = false;
  bool _sheetOpen = false;
  final Set<String> _pendingFollowups = {};

  bool get _isWindows => !kIsWeb && Platform.isWindows;

  @override
  void initState() {
    super.initState();
    _explanationLanguage = _defaultExplanationLanguage(
      widget.translationLanguage,
    );
    unawaited(_restoreServerData());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _client.close();
    _customController.dispose();
    _sheetRevision.dispose();
    unawaited(_windowController.collapse());
    super.dispose();
  }

  String _defaultExplanationLanguage(String language) {
    return switch (language) {
      'ja' => 'ja',
      'zh' || 'zh-Hans' || 'zh-Hant' => 'zh-Hans',
      _ => 'en',
    };
  }

  Future<void> _restoreServerData() async {
    try {
      final restored = await _client.getSession(widget.sessionId);
      if (!mounted) return;
      var changed = false;
      for (final incoming in restored.segments) {
        final index = widget.segments.indexWhere(
          (item) => item.segmentId == incoming.segmentId,
        );
        if (index < 0) {
          widget.segments.add(incoming);
          changed = true;
        } else if (incoming.translationText.isNotEmpty &&
            widget.segments[index].translationText.isEmpty) {
          widget.segments[index] = incoming;
          changed = true;
        }
      }
      for (final incoming in restored.lookups) {
        final index = widget.lookups.indexWhere(
          (item) => item.lookupId == incoming.lookupId,
        );
        if (index < 0) {
          widget.lookups.add(incoming);
          changed = true;
        } else if (incoming.followups.length >
            widget.lookups[index].followups.length) {
          widget.lookups[index] = incoming;
          changed = true;
        }
      }
      if (changed) {
        setState(() {});
        widget.onDataChanged();
      }
    } catch (_) {
      // Local snapshots remain usable when the learning API is unavailable.
    }
  }

  void _selectToken(LearningSegment segment, String side, int tokenIndex) {
    final tokens = side == 'source'
        ? segment.sourceTokens
        : segment.translationTokens;
    if (tokenIndex < 0 ||
        tokenIndex >= tokens.length ||
        !tokens[tokenIndex].selectable) {
      return;
    }
    final current = _selection;
    late final _TokenSelection next;
    if (current == null ||
        current.segment.segmentId != segment.segmentId ||
        current.side != side ||
        current.hasExtended &&
            (tokenIndex < current.firstIndex ||
                tokenIndex > current.lastIndex)) {
      next = _TokenSelection(
        segment: segment,
        side: side,
        anchor: tokenIndex,
        extent: tokenIndex,
      );
    } else if (!current.hasExtended) {
      next = current.copyWith(extent: tokenIndex);
    } else {
      next = _TokenSelection(
        segment: segment,
        side: side,
        anchor: tokenIndex,
        extent: tokenIndex,
      );
    }
    setState(() {
      _selection = next;
      _activeLookup = _findCachedLookup(next, _explanationLanguage);
    });
    _sheetRevision.value++;
    if (_isWindows) {
      unawaited(_windowController.expand());
    } else if (!_sheetOpen) {
      unawaited(_showMobileDetails());
    }
    _scheduleLookup();
  }

  LearningLookupSnapshot? _findCachedLookup(
    _TokenSelection selection,
    String language,
  ) {
    for (final lookup in widget.lookups.reversed) {
      if (lookup.segmentId == selection.segment.segmentId &&
          lookup.side == selection.side &&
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
    _debounce = Timer(const Duration(milliseconds: 300), () {
      unawaited(_lookupSelection());
    });
  }

  Future<void> _lookupSelection() async {
    final selection = _selection;
    if (selection == null) return;
    final requestId = 'lookup_${DateTime.now().microsecondsSinceEpoch}';
    _activeRequestId = requestId;
    _setLoading(true);
    try {
      final result = await _client.lookup(
        requestId: requestId,
        sessionId: widget.sessionId,
        segmentId: selection.segment.segmentId,
        side: selection.side,
        selectedText: selection.selectedText,
        normalizedText: selection.normalizedText,
        sentenceText: selection.sentenceText,
        nearbyContext: _nearbyContext(selection.segment.segmentId),
        start: selection.start,
        end: selection.end,
        tokenCount: selection.lastIndex - selection.firstIndex + 1,
        sourceLanguage: selection.language,
        explanationLanguage: _explanationLanguage,
      );
      if (!mounted || _activeRequestId != requestId) return;
      _upsertLookup(result);
      setState(() => _activeLookup = result);
      _sheetRevision.value++;
      widget.onDataChanged();
    } catch (error) {
      if (mounted && _activeRequestId == requestId) widget.onError(error);
    } finally {
      if (mounted && _activeRequestId == requestId) _setLoading(false);
    }
  }

  String _nearbyContext(String segmentId) {
    final index = widget.segments.indexWhere(
      (item) => item.segmentId == segmentId,
    );
    if (index < 0) return '';
    final start = (index - 3).clamp(0, widget.segments.length);
    final end = (index + 4).clamp(0, widget.segments.length);
    return widget.segments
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

  void _setLoading(bool value) {
    if (!mounted) return;
    setState(() => _loading = value);
    _sheetRevision.value++;
  }

  Future<void> _requestFollowup(String type, {String prompt = ''}) async {
    final lookup = _activeLookup;
    if (lookup == null || _pendingFollowups.contains(type)) return;
    final existing = lookup.followups.where(
      (item) =>
          item.promptType == type &&
          (type != 'custom' || item.promptText == prompt),
    );
    if (existing.isNotEmpty) return;
    setState(() => _pendingFollowups.add(type));
    _sheetRevision.value++;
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
      _sheetRevision.value++;
      widget.onDataChanged();
      if (type == 'custom') _customController.clear();
    } catch (error) {
      if (mounted) widget.onError(error);
    } finally {
      if (mounted) {
        setState(() => _pendingFollowups.remove(type));
        _sheetRevision.value++;
      }
    }
  }

  Future<void> _showMobileDetails() async {
    _sheetOpen = true;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.45,
        maxChildSize: 0.96,
        builder: (context, controller) => ValueListenableBuilder<int>(
          valueListenable: _sheetRevision,
          builder: (context, _, child) =>
              _buildDetails(controller: controller, mobile: true),
        ),
      ),
    );
    _sheetOpen = false;
  }

  void _closeDetails() {
    _debounce?.cancel();
    setState(() {
      _selection = null;
      _activeLookup = null;
    });
    unawaited(_windowController.collapse());
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(
      children: [
        Expanded(child: _buildTokenHistory(side: 'source')),
        const SizedBox(height: 10),
        Expanded(child: _buildTokenHistory(side: 'translation')),
      ],
    );
    if (!_isWindows || _selection == null) return content;
    return Row(
      children: [
        Expanded(flex: 11, child: content),
        const SizedBox(width: 10),
        Expanded(flex: 10, child: _buildDetails()),
      ],
    );
  }

  Widget _buildTokenHistory({required String side}) {
    final l10n = AppLocalizations.of(context)!;
    final isSource = side == 'source';
    return Card(
      color: const Color(0xFFF8F8FA),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isSource ? l10n.labelTranscription : l10n.labelTranslation,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _languageDropdown(isSource: isSource),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                reverse: true,
                itemCount:
                    widget.segments.length +
                    (isSource && widget.currentLine.isNotEmpty ? 1 : 0),
                itemBuilder: (context, reversedIndex) {
                  if (isSource &&
                      widget.currentLine.isNotEmpty &&
                      reversedIndex == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        widget.currentLine,
                        style: const TextStyle(color: Color(0xFF7B7D89)),
                      ),
                    );
                  }
                  final offset = isSource && widget.currentLine.isNotEmpty
                      ? 1
                      : 0;
                  final index =
                      widget.segments.length - 1 - (reversedIndex - offset);
                  final segment = widget.segments[index];
                  final tokens = isSource
                      ? segment.sourceTokens
                      : segment.translationTokens;
                  final text = isSource
                      ? segment.sourceText
                      : segment.translationText;
                  if (text.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: tokens.isEmpty
                        ? Text(text)
                        : Wrap(
                            spacing: 4,
                            runSpacing: 5,
                            children: [
                              for (
                                var tokenIndex = 0;
                                tokenIndex < tokens.length;
                                tokenIndex++
                              )
                                _tokenChip(
                                  segment,
                                  side,
                                  tokenIndex,
                                  tokens[tokenIndex],
                                ),
                            ],
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _languageDropdown({required bool isSource}) {
    final l10n = AppLocalizations.of(context)!;
    final labels = isSource
        ? {
            'auto': l10n.languageAuto,
            'ja': l10n.languageJapanese,
            'en': l10n.languageEnglish,
            'zh': l10n.languageChinese,
            'ko': l10n.languageKorean,
          }
        : {
            'zh-Hans': l10n.languageChinese,
            'ja': l10n.languageJapanese,
            'en': l10n.languageEnglish,
          };
    final value = isSource
        ? widget.transcriptionLanguage
        : widget.translationLanguage;
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: labels.containsKey(value) ? value : labels.keys.first,
        isDense: true,
        borderRadius: BorderRadius.circular(12),
        items: [
          for (final entry in labels.entries)
            DropdownMenuItem(value: entry.key, child: Text(entry.value)),
        ],
        onChanged: (next) {
          if (next == null || next == value) return;
          if (isSource) {
            widget.onTranscriptionLanguageChanged(next);
          } else {
            widget.onTranslationLanguageChanged(next);
          }
        },
      ),
    );
  }

  Widget _tokenChip(
    LearningSegment segment,
    String side,
    int index,
    LearningToken token,
  ) {
    final selection = _selection;
    final selected =
        selection != null &&
        selection.segment.segmentId == segment.segmentId &&
        selection.side == side &&
        index >= selection.firstIndex &&
        index <= selection.lastIndex;
    if (!token.selectable) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Text(token.surface),
      );
    }
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: () => _selectToken(segment, side, index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFDCD9EC) : const Color(0xFFEDEEF2),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(token.surface),
      ),
    );
  }

  Widget _buildDetails({ScrollController? controller, bool mobile = false}) {
    final l10n = AppLocalizations.of(context)!;
    final selection = _selection;
    final lookup = _activeLookup;
    return Material(
      color: const Color(0xFFF8F8FA),
      borderRadius: BorderRadius.circular(mobile ? 0 : 22),
      child: ListView(
        controller: controller,
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.learningDetailsTitle,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!mobile)
                IconButton(
                  onPressed: _closeDetails,
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          if (selection != null) ...[
            Text(
              selection.sentenceText,
              style: const TextStyle(color: Color(0xFF6A6C78)),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 4,
              runSpacing: 5,
              children: [
                for (var index = 0; index < selection.tokens.length; index++)
                  _tokenChip(
                    selection.segment,
                    selection.side,
                    index,
                    selection.tokens[index],
                  ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _explanationLanguage,
              decoration: InputDecoration(
                labelText: l10n.learningExplanationLanguage,
              ),
              items: [
                DropdownMenuItem(
                  value: 'zh-Hans',
                  child: Text(l10n.languageChinese),
                ),
                DropdownMenuItem(
                  value: 'ja',
                  child: Text(l10n.languageJapanese),
                ),
                DropdownMenuItem(
                  value: 'en',
                  child: Text(l10n.languageEnglish),
                ),
              ],
              onChanged: (value) {
                if (value == null || value == _explanationLanguage) return;
                setState(() {
                  _explanationLanguage = value;
                  _activeLookup = _findCachedLookup(selection, value);
                });
                _sheetRevision.value++;
                _scheduleLookup();
              },
            ),
          ],
          const SizedBox(height: 14),
          if (_loading) const LinearProgressIndicator(minHeight: 3),
          if (!_loading && lookup == null)
            Text(
              l10n.learningSelectHint,
              style: const TextStyle(color: Color(0xFF7A7D89)),
            ),
          if (lookup != null) ...[
            _resultSection(l10n.learningMeaning, lookup.result['explanation']),
            _resultSection(l10n.learningReading, lookup.result['reading']),
            _resultSection(
              l10n.learningTranslation,
              lookup.result['translation'],
            ),
            _resultSection(
              l10n.learningPartOfSpeech,
              lookup.result['part_of_speech'],
            ),
            _resultSection(l10n.learningBreakdown, lookup.result['components']),
            _resultSection(l10n.learningUsageHint, lookup.result['usage_note']),
            const SizedBox(height: 8),
            Text(
              l10n.learningAskMore,
              style: const TextStyle(fontWeight: FontWeight.w700),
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
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _customController,
                    minLines: 1,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: l10n.learningCustomQuestion,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: l10n.actionSend,
                  onPressed: _pendingFollowups.contains('custom')
                      ? null
                      : () {
                          final prompt = _customController.text.trim();
                          if (prompt.isNotEmpty) {
                            _requestFollowup('custom', prompt: prompt);
                          }
                        },
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final followup in lookup.followups) _followupResult(followup),
          ],
        ],
      ),
    );
  }

  Widget _resultSection(String label, Object? value) {
    final text = value is List ? value.join('\n') : (value ?? '').toString();
    if (text.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF777985)),
          ),
          const SizedBox(height: 2),
          SelectableText(text),
        ],
      ),
    );
  }

  Widget _followupButton(String type, String label) {
    final existing =
        _activeLookup?.followups.any((item) => item.promptType == type) ??
        false;
    return ActionChip(
      avatar: _pendingFollowups.contains(type)
          ? const SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              existing ? Icons.check_rounded : Icons.auto_awesome_rounded,
              size: 16,
            ),
      label: Text(label),
      onPressed: existing || _pendingFollowups.contains(type)
          ? null
          : () => _requestFollowup(type),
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
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEDEEF2),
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
    required this.side,
    required this.anchor,
    required this.extent,
  });

  final LearningSegment segment;
  final String side;
  final int anchor;
  final int extent;

  List<LearningToken> get tokens =>
      side == 'source' ? segment.sourceTokens : segment.translationTokens;
  int get firstIndex => anchor < extent ? anchor : extent;
  int get lastIndex => anchor > extent ? anchor : extent;
  bool get hasExtended => anchor != extent;
  int get start => tokens[firstIndex].start;
  int get end => tokens[lastIndex].end;
  String get sentenceText =>
      side == 'source' ? segment.sourceText : segment.translationText;
  String get selectedText => sentenceText.substring(start, end);
  String get normalizedText => tokens
      .sublist(firstIndex, lastIndex + 1)
      .map((item) => item.normalized)
      .join();
  String get language =>
      side == 'source' ? segment.sourceLanguage : segment.translationLanguage;

  _TokenSelection copyWith({int? extent}) {
    return _TokenSelection(
      segment: segment,
      side: side,
      anchor: anchor,
      extent: extent ?? this.extent,
    );
  }
}
