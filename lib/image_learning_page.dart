import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_session.dart';
import 'image_learning_controller.dart';
import 'image_learning_models.dart';
import 'l10n/app_localizations.dart';
import 'learning_models.dart';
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

  String _engineLabel(AppLocalizations l10n, String engineName) {
    return switch (ImageOcrEngine.fromName(engineName)) {
      ImageOcrEngine.local =>
        _controller.isWindows
            ? l10n.imageOcrEngineLocalWindows
            : l10n.imageOcrEngineLocalAndroid,
      ImageOcrEngine.rapidocr => l10n.imageOcrEngineRapidOcr,
      ImageOcrEngine.gemini => l10n.imageOcrEngineGemini,
    };
  }

  Future<void> _openSegment(LearningSegment segment) async {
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

  Future<void> _openRegion(
    ImageLearningPageData page,
    ImageTextRegion region,
  ) async {
    await _openSegment(_controller.segmentFor(page, region));
  }

  Future<void> _openFullText(ImageLearningPageData page) async {
    if (page.effectiveFullText.trim().isEmpty) return;
    await _openSegment(_controller.fullTextSegmentFor(page));
  }

  Future<void> _handlePaste() async {
    if (!_controller.isWindows || _controller.loading) return;
    final found = await _controller.pasteClipboard();
    if (!mounted || found || _controller.error != null) return;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.imageOcrClipboardEmpty)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final page = _controller.currentPage;
        final displayRegions = page == null
            ? const <ImageTextRegion>[]
            : _controller.displayRegions(page);
        final scaffold = Scaffold(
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
              if (_controller.supported)
                _OcrToolbar(
                  engine: _controller.ocrEngine,
                  isWindows: _controller.isWindows,
                  loading: _controller.loading,
                  hasPage: page != null,
                  showTextView: _controller.showTextView,
                  groupParagraphs: _controller.groupParagraphs,
                  engineLabel: (e) => _engineLabel(l10n, e.name),
                  onEngineChanged: _controller.setOcrEngine,
                  onRerun: _controller.reRecognizeCurrentPage,
                  onToggleView: _controller.setShowTextView,
                  onToggleGroupParagraphs: _controller.setGroupParagraphs,
                  onPaste: _handlePaste,
                  onImportFile: _controller.importFile,
                ),
              if (page != null && page.ocrElapsedMs != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8E5F2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l10n.imageOcrElapsedMs(
                          _engineLabel(l10n, page.ocrEngine),
                          page.ocrElapsedMs!,
                          displayRegions.length,
                        ),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF5D5775),
                        ),
                      ),
                    ),
                  ),
                ),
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
                        isWindows: _controller.isWindows,
                        loading: _controller.loading,
                        onScan: _controller.scan,
                        onImportFile: _controller.importFile,
                        onPaste: _handlePaste,
                      )
                    : (_controller.showTextView
                          ? _ExtractedTextView(
                              page: page,
                              regions: displayRegions,
                              onRegionTap: _openRegion,
                              onTokenizeAll: () => unawaited(_openFullText(page)),
                            )
                          : _ImagePageCanvas(
                              page: page,
                              regions: displayRegions,
                              onRegionTap: _openRegion,
                            )),
              ),
              if (page != null)
                _PageNavigation(
                  index: _controller.pageIndex,
                  count: _controller.pages.length,
                  onChanged: _controller.selectPage,
                ),
            ],
          ),
          floatingActionButton: _controller.isAndroid && page != null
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

        if (!_controller.isWindows) return scaffold;
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyV, control: true):
                () => unawaited(_handlePaste()),
          },
          child: Focus(autofocus: true, child: scaffold),
        );
      },
    );
  }
}

class _OcrToolbar extends StatelessWidget {
  const _OcrToolbar({
    required this.engine,
    required this.isWindows,
    required this.loading,
    required this.hasPage,
    required this.showTextView,
    required this.groupParagraphs,
    required this.engineLabel,
    required this.onEngineChanged,
    required this.onRerun,
    required this.onToggleView,
    required this.onToggleGroupParagraphs,
    required this.onPaste,
    required this.onImportFile,
  });

  final ImageOcrEngine engine;
  final bool isWindows;
  final bool loading;
  final bool hasPage;
  final bool showTextView;
  final bool groupParagraphs;
  final String Function(ImageOcrEngine) engineLabel;
  final ValueChanged<ImageOcrEngine> onEngineChanged;
  final Future<void> Function() onRerun;
  final ValueChanged<bool> onToggleView;
  final ValueChanged<bool> onToggleGroupParagraphs;
  final Future<void> Function() onPaste;
  final Future<void> Function() onImportFile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFD9DAE3)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<ImageOcrEngine>(
                isDense: true,
                value: engine,
                borderRadius: BorderRadius.circular(14),
                onChanged: loading
                    ? null
                    : (value) {
                        if (value != null) onEngineChanged(value);
                      },
                items: [
                  for (final item in ImageOcrEngine.values)
                    DropdownMenuItem(
                      value: item,
                      child: Text(
                        engineLabel(item),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (hasPage) ...[
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: loading ? null : () => unawaited(onRerun()),
              icon: loading
                  ? const SizedBox.square(
                      dimension: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded, size: 18),
              label: Text(l10n.imageOcrRerun),
            ),
            const SizedBox(width: 8),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(l10n.imageOcrViewImage),
                ),
                ButtonSegment(value: true, label: Text(l10n.imageOcrViewText)),
              ],
              selected: {showTextView},
              onSelectionChanged: (s) => onToggleView(s.first),
            ),
            const SizedBox(width: 8),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(l10n.imageOcrGroupLine),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(l10n.imageOcrGroupParagraph),
                ),
              ],
              selected: {groupParagraphs},
              onSelectionChanged: (s) => onToggleGroupParagraphs(s.first),
            ),
          ],
          if (isWindows) ...[
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: loading ? null : () => unawaited(onPaste()),
              icon: const Icon(Icons.content_paste_rounded, size: 16),
              label: Text(l10n.imageOcrPasteClipboard),
            ),
            const SizedBox(width: 6),
            OutlinedButton.icon(
              onPressed: loading ? null : () => unawaited(onImportFile()),
              icon: const Icon(Icons.folder_open_rounded, size: 16),
              label: Text(l10n.imageOcrImportFile),
            ),
          ],
        ],
      ),
    );
  }
}

class _ExtractedTextView extends StatelessWidget {
  const _ExtractedTextView({
    required this.page,
    required this.regions,
    required this.onRegionTap,
    required this.onTokenizeAll,
  });

  final ImageLearningPageData page;
  final List<ImageTextRegion> regions;
  final Future<void> Function(
    ImageLearningPageData page,
    ImageTextRegion region,
  )
  onRegionTap;
  final VoidCallback onTokenizeAll;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final hasText = page.effectiveFullText.trim().isNotEmpty;
    if (!hasText) {
      return Center(
        child: Text(
          l10n.imageOcrNoText,
          style: const TextStyle(color: Color(0xFF747784)),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: onTokenizeAll,
            icon: const Icon(Icons.auto_awesome_mosaic_rounded, size: 18),
            label: Text(l10n.imageOcrTokenizeAll),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.separated(
              itemCount: regions.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final region = regions[index];
                return Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => unawaited(onRegionTap(page, region)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${index + 1}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF8D90A0),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              region.originalText,
                              style: const TextStyle(
                                fontSize: 15,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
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
    required this.isWindows,
    required this.loading,
    required this.onScan,
    required this.onImportFile,
    required this.onPaste,
  });

  final bool supported;
  final bool isWindows;
  final bool loading;
  final Future<void> Function() onScan;
  final Future<void> Function() onImportFile;
  final Future<void> Function() onPaste;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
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
              if (supported && !isWindows) ...[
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
              if (isWindows) ...[
                const SizedBox(height: 20),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: loading ? null : onPaste,
                      icon: const Icon(Icons.content_paste_rounded),
                      label: Text('${l10n.imageOcrPasteClipboard} (Ctrl+V)'),
                    ),
                    OutlinedButton.icon(
                      onPressed: loading ? null : onImportFile,
                      icon: const Icon(Icons.folder_open_rounded),
                      label: Text(l10n.imageOcrImportFile),
                    ),
                  ],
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
  const _ImagePageCanvas({
    required this.page,
    required this.regions,
    required this.onRegionTap,
  });

  final ImageLearningPageData page;
  final List<ImageTextRegion> regions;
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
                  for (final region in regions)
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
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Color(0xFF6B3A3A)),
            ),
          ),
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, color: Color(0xFF6B3A3A)),
          ),
        ],
      ),
    );
  }
}
