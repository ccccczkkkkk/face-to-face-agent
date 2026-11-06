import 'dart:async';

import 'package:flutter/material.dart';

import 'learning_client.dart';
import 'learning_models.dart';
import 'l10n/app_localizations.dart';

class LearningHistoryPage extends StatefulWidget {
  const LearningHistoryPage({
    super.key,
    required this.sessionId,
    required this.localLookups,
    required this.revision,
    required this.active,
    required this.onError,
  });

  final String sessionId;
  final List<LearningLookupSnapshot> localLookups;
  final int revision;
  final bool active;
  final ValueChanged<Object> onError;

  @override
  State<LearningHistoryPage> createState() => _LearningHistoryPageState();
}

class _LearningHistoryPageState extends State<LearningHistoryPage> {
  static const _surfaceSoft = Color(0xFFF8F8FB);
  static const _surfaceMuted = Color(0xFFF0F1F6);
  static const _accentSoft = Color(0xFFE8E5F3);
  static const _accentText = Color(0xFF67627F);

  final LearningClient _client = LearningClient();
  List<LearningStudyItem> _items = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _items = _localItems();
    _loading = widget.active;
    if (widget.active) unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant LearningHistoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active &&
        (!oldWidget.active ||
            oldWidget.sessionId != widget.sessionId ||
            oldWidget.revision != widget.revision)) {
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final local = _localItems();
    try {
      final remote = await _client.getStudyItems(sessionId: widget.sessionId);
      if (!mounted) return;
      final merged = <String, LearningStudyItem>{
        for (final item in remote) item.entryId: item,
      };
      for (final item in local) {
        merged.putIfAbsent(item.entryId, () => item);
      }
      setState(() => _items = merged.values.toList());
    } catch (error) {
      if (!mounted) return;
      setState(() => _items = local);
      if (local.isEmpty) widget.onError(error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<LearningStudyItem> _localItems() {
    final grouped = <String, LearningStudyItem>{};
    for (final lookup in widget.localLookups.reversed) {
      final text = lookup.selectedText.trim();
      if (text.isEmpty) continue;
      final key = lookup.entryId.isNotEmpty
          ? lookup.entryId
          : 'local_${lookup.sourceLanguage}_$text';
      final existing = grouped[key];
      grouped[key] = LearningStudyItem(
        entryId: key,
        displayText: existing?.displayText ?? text,
        sourceLanguage: lookup.sourceLanguage,
        queryCount: (existing?.queryCount ?? 0) + 1,
      );
    }
    return grouped.values.toList();
  }

  List<LearningLookupSnapshot> _localLookupsFor(LearningStudyItem item) {
    return widget.localLookups.reversed.where((lookup) {
      if (item.entryId.startsWith('local_')) {
        return lookup.selectedText.trim() == item.displayText.trim() &&
            lookup.sourceLanguage == item.sourceLanguage;
      }
      return lookup.entryId == item.entryId;
    }).toList();
  }

  Future<void> _openItem(LearningStudyItem item) async {
    var lookups = _localLookupsFor(item);
    if (!item.entryId.startsWith('local_')) {
      try {
        final detail = await _client.getStudyItem(item.entryId);
        final sessionLookups = detail.lookups
            .where(
              (lookup) =>
                  lookup.sessionId.isEmpty ||
                  lookup.sessionId == widget.sessionId,
            )
            .toList();
        if (sessionLookups.isNotEmpty) lookups = sessionLookups;
      } catch (error) {
        if (lookups.isEmpty) widget.onError(error);
      }
    }
    if (!mounted || lookups.isEmpty) return;
    await showSavedLearningLookupDialog(
      context: context,
      lookup: lookups.first,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      margin: EdgeInsets.zero,
      color: _surfaceSoft,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.learningHistoryTitle,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2A2D38),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _loading ? null : () => unawaited(_load()),
                  tooltip: l10n.actionRefresh,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  color: _accentText,
                  style: IconButton.styleFrom(
                    minimumSize: const Size.square(30),
                    padding: const EdgeInsets.all(6),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_loading) const LinearProgressIndicator(minHeight: 3),
            if (_loading) const SizedBox(height: 8),
            Expanded(
              child: _items.isEmpty && !_loading
                  ? Align(
                      alignment: Alignment.topLeft,
                      child: Text(
                        l10n.emptyPlaceholder,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF707483),
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _items.length,
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: index == 0 ? _accentSoft : _surfaceMuted,
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              onTap: () => unawaited(_openItem(item)),
                              borderRadius: BorderRadius.circular(14),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.displayText,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF262936),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '×${item.queryCount}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF9A9DA9),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 18,
                                      color: Color(0xFF9A9DA9),
                                    ),
                                  ],
                                ),
                              ),
                            ),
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
}

Future<void> showSavedLearningLookupDialog({
  required BuildContext context,
  required LearningLookupSnapshot lookup,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (context) => _SavedLearningLookupDialog(lookup: lookup),
  );
}

class _SavedLearningLookupDialog extends StatelessWidget {
  const _SavedLearningLookupDialog({required this.lookup});

  final LearningLookupSnapshot lookup;

  static const _surface = Color(0xFFF8F8FB);
  static const _surfaceMuted = Color(0xFFEDEEF2);
  static const _accentSoft = Color(0xFFDCD9EC);
  static const _accentText = Color(0xFF67627F);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: Material(
        color: _surface,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 640,
            maxHeight: size.height * 0.86,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: _accentSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.translate_rounded,
                        color: _accentText,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        lookup.selectedText,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _resultSection(
                  l10n.learningMeaning,
                  lookup.result['explanation'],
                ),
                _resultSection(l10n.learningReading, lookup.result['reading']),
                _resultSection(
                  l10n.learningTranslation,
                  lookup.result['translation'],
                ),
                _resultSection(
                  l10n.learningPartOfSpeech,
                  lookup.result['part_of_speech'],
                ),
                _resultSection(
                  l10n.learningBreakdown,
                  lookup.result['components'],
                ),
                _resultSection(
                  l10n.learningUsageHint,
                  lookup.result['usage_note'],
                ),
                for (final followup in lookup.followups)
                  _followupResult(context, followup),
              ],
            ),
          ),
        ),
      ),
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

  Widget _followupResult(BuildContext context, LearningFollowup followup) {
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
