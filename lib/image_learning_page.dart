import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_session.dart';
import 'image_learning_controller.dart';
import 'image_learning_models.dart';
import 'l10n/app_localizations.dart';
import 'learning_sentence_dialog.dart';
import 'operation_feedback.dart';

class ImageLearningPage extends StatefulWidget {
  const ImageLearningPage({super.key, required this.session});

  final AppSession session;

  @override
  State<ImageLearningPage> createState() => _ImageLearningPageState();
}

class _ImageLearningPageState extends State<ImageLearningPage> {
  late final ImageLearningController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ImageLearningController(session: widget.session);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openRegion(
    ImageLearningPageData page,
    ImageTextRegion region,
  ) async {
    final segment = _controller.segmentFor(page, region);
    await showLearningSentenceDialog(
      context: context,
      sessionId: widget.session.id,
      segment: segment,
      allSegments: widget.session.learningSegments,
      lookups: widget.session.learningLookups,
      onDataChanged: () {
        unawaited(_controller.saveLearningChanges());
      },
      onError: (error) {
        if (!mounted) return;
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.learningLookupFailed(failureReason(l10n, error)),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final page = _controller.currentPage;
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.sessionModeImageLearning),
            actions: [
              _LanguagePicker(
                value: _controller.sourceLanguage,
                onChanged: _controller.loading
                    ? null
                    : _controller.setSourceLanguage,
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: Column(
            children: [
              if (_controller.error != null)
                _ErrorBanner(
                  message: l10n.imageLearningScanFailed(
                    failureReason(l10n, _controller.error),
                  ),
                  onClose: _controller.clearError,
                ),
              Expanded(
                child: page == null
                    ? _EmptyImageLearningState(
                        supported: _controller.supported,
                        loading: _controller.loading,
                        onScan: _controller.scan,
                      )
                    : _ImagePageCanvas(page: page, onRegionTap: _openRegion),
              ),
              if (page != null)
                _PageNavigation(
                  index: _controller.pageIndex,
                  count: _controller.pages.length,
                  onChanged: _controller.selectPage,
                ),
            ],
          ),
          floatingActionButton: _controller.supported && page != null
              ? FloatingActionButton(
                  tooltip: l10n.imageLearningAddPages,
                  onPressed: _controller.loading ? null : _controller.scan,
                  child: _controller.loading
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.document_scanner_outlined),
                )
              : null,
        );
      },
    );
  }
}

class _LanguagePicker extends StatelessWidget {
  const _LanguagePicker({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        borderRadius: BorderRadius.circular(14),
        onChanged: onChanged == null
            ? null
            : (value) {
                if (value != null) onChanged!(value);
              },
        items: [
          DropdownMenuItem(value: 'ja', child: Text(l10n.languageJapanese)),
          DropdownMenuItem(value: 'zh-Hans', child: Text(l10n.languageChinese)),
          DropdownMenuItem(value: 'en', child: Text(l10n.languageEnglish)),
        ],
      ),
    );
  }
}

class _EmptyImageLearningState extends StatelessWidget {
  const _EmptyImageLearningState({
    required this.supported,
    required this.loading,
    required this.onScan,
  });

  final bool supported;
  final bool loading;
  final Future<void> Function() onScan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8E5F2),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(
                  Icons.document_scanner_outlined,
                  size: 32,
                  color: Color(0xFF706A8C),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                supported
                    ? l10n.imageLearningEmptyTitle
                    : l10n.imageLearningUnsupportedTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                supported
                    ? l10n.imageLearningEmptyDescription
                    : l10n.imageLearningUnsupportedDescription,
                textAlign: TextAlign.center,
                style: const TextStyle(height: 1.45, color: Color(0xFF747784)),
              ),
              if (supported) ...[
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: loading ? null : onScan,
                  icon: loading
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add_a_photo_outlined),
                  label: Text(l10n.imageLearningStartScan),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ImagePageCanvas extends StatelessWidget {
  const _ImagePageCanvas({required this.page, required this.onRegionTap});

  final ImageLearningPageData page;
  final Future<void> Function(
    ImageLearningPageData page,
    ImageTextRegion region,
  )
  onRegionTap;

  @override
  Widget build(BuildContext context) {
    if (page.imagePath.trim().isEmpty) {
      return Center(
        child: Text(AppLocalizations.of(context)!.imageLearningImageMissing),
      );
    }
    final file = File(page.imagePath);
    return LayoutBuilder(
      builder: (context, constraints) {
        final imageWidth = math.max(1, page.width).toDouble();
        final imageHeight = math.max(1, page.height).toDouble();
        final scale = math.min(
          constraints.maxWidth / imageWidth,
          constraints.maxHeight / imageHeight,
        );
        final width = imageWidth * scale;
        final height = imageHeight * scale;
        return InteractiveViewer(
          minScale: 0.8,
          maxScale: 5,
          child: Center(
            child: SizedBox(
              width: width,
              height: height,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    file,
                    fit: BoxFit.fill,
                    errorBuilder: (context, _, _) => Center(
                      child: Text(
                        AppLocalizations.of(context)!.imageLearningImageMissing,
                      ),
                    ),
                  ),
                  for (final region in page.regions)
                    Positioned(
                      left: region.left * width,
                      top: region.top * height,
                      width: math.max(
                        4.0,
                        (region.right - region.left) * width,
                      ),
                      height: math.max(
                        4.0,
                        (region.bottom - region.top) * height,
                      ),
                      child: Tooltip(
                        message: region.originalText,
                        child: Material(
                          color: const Color(
                            0xFFCBC5E2,
                          ).withValues(alpha: 0.22),
                          shape: RoundedRectangleBorder(
                            side: BorderSide(
                              color: const Color(
                                0xFF756C98,
                              ).withValues(alpha: 0.55),
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: InkWell(
                            onTap: () => unawaited(onRegionTap(page, region)),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PageNavigation extends StatelessWidget {
  const _PageNavigation({
    required this.index,
    required this.count,
    required this.onChanged,
  });

  final int index;
  final int count;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: MaterialLocalizations.of(context).previousPageTooltip,
              onPressed: index > 0 ? () => onChanged(index - 1) : null,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Text(
              l10n.imageLearningPageCount(index + 1, count),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            IconButton(
              tooltip: MaterialLocalizations.of(context).nextPageTooltip,
              onPressed: index + 1 < count ? () => onChanged(index + 1) : null,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onClose});

  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF4E7E7),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: Color(0xFF9A5555)),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
          IconButton(onPressed: onClose, icon: const Icon(Icons.close_rounded)),
        ],
      ),
    );
  }
}
