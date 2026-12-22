import 'package:flutter/material.dart';

import 'l10n/app_localizations.dart';
import 'learning_models.dart';

const Color _kLearningSurfaceMuted = Color(0xFFF0F1F6);
const Color _kLearningAccentText = Color(0xFF67627F);

/// Shared compact spacing and typography for Big-Bang token chips across
/// both the image/sentence dialog and the desktop learning workspace.
class LearningTokenChipStyle {
  const LearningTokenChipStyle._();

  static const double wrapSpacing = 3;
  static const double wrapRunSpacing = 4;
  static const double fontSize = 14;
  static const double lineHeight = 1.25;
  static const EdgeInsets chipPadding = EdgeInsets.symmetric(
    horizontal: 5,
    vertical: 2,
  );
  static const EdgeInsets punctuationPadding = EdgeInsets.symmetric(
    horizontal: 1,
    vertical: 2,
  );
  static final BorderRadius chipBorderRadius = BorderRadius.circular(6);
}

class LearningResultSection extends StatelessWidget {
  const LearningResultSection({
    super.key,
    required this.title,
    required this.value,
  });

  final String title;
  final Object? value;

  @override
  Widget build(BuildContext context) {
    final raw = value;
    final text = raw is Iterable
        ? raw.map((item) => item.toString()).join('\n')
        : raw?.toString() ?? '';
    if (text.trim().isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _kLearningSurfaceMuted,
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
              color: _kLearningAccentText,
            ),
          ),
          const SizedBox(height: 4),
          SelectableText(text, style: const TextStyle(height: 1.4)),
        ],
      ),
    );
  }
}

class LearningFollowupCard extends StatelessWidget {
  const LearningFollowupCard({super.key, required this.followup});

  final LearningFollowup followup;

  @override
  Widget build(BuildContext context) {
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
        color: _kLearningSurfaceMuted,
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
