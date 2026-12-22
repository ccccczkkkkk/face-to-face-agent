import 'dart:async';

import 'package:flutter/foundation.dart';

import 'app_session.dart';
import 'image_learning_models.dart';
import 'image_learning_service.dart';
import 'image_ocr_grouper.dart';
import 'learning_models.dart';
import 'session_storage.dart';
import 'session_sync_service.dart';

class ImageLearningController extends ChangeNotifier {
  static const String _ocrEngineSettingKey = 'image_ocr_engine';
  static const String _groupParagraphsSettingKey = 'image_ocr_group_paragraphs';

  ImageLearningController({
    required this.session,
    ImageLearningService? service,
  }) : _service = service ?? ImageLearningService() {
    unawaited(_loadSavedSettings());
  }

  final AppSession session;
  final ImageLearningService _service;

  bool _disposed = false;
  bool _loading = false;
  bool _showTextView = false;
  bool _groupParagraphs = true;
  Object? _error;
  int _pageIndex = 0;
  ImageOcrEngine _ocrEngine = ImageOcrEngine.local;

  bool get loading => _loading;
  bool get showTextView => _showTextView;
  bool get groupParagraphs => _groupParagraphs;
  bool get supported => _service.isSupported;
  bool get isAndroid => _service.isAndroid;
  bool get isWindows => _service.isWindows;
  Object? get error => _error;
  int get pageIndex => _pageIndex;
  ImageOcrEngine get ocrEngine => _ocrEngine;
  List<ImageLearningPageData> get pages => session.imageLearningPages;

  ImageLearningPageData? get currentPage {
    if (pages.isEmpty) return null;
    return pages[_pageIndex.clamp(0, pages.length - 1).toInt()];
  }

  String get sourceLanguage {
    final value = session.transcriptionLanguage;
    return value == 'auto' ? 'ja' : value;
  }

  Future<void> _loadSavedSettings() async {
    try {
      var changed = false;
      final rawEngine = await SessionStorage.loadAppSetting(
        _ocrEngineSettingKey,
      );
      if (rawEngine.trim().isNotEmpty) {
        final nextEngine = ImageOcrEngine.fromName(rawEngine);
        if (nextEngine != _ocrEngine) {
          _ocrEngine = nextEngine;
          changed = true;
        }
      }
      final rawGroup = await SessionStorage.loadAppSetting(
        _groupParagraphsSettingKey,
      );
      if (rawGroup.trim().isNotEmpty) {
        final normalized = rawGroup.trim().toLowerCase();
        final nextGroup = normalized != 'false' && normalized != '0';
        if (nextGroup != _groupParagraphs) {
          _groupParagraphs = nextGroup;
          changed = true;
        }
      }
      if (changed && !_disposed) notifyListeners();
    } catch (_) {
      // Keep defaults if settings cannot be read.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void setOcrEngine(ImageOcrEngine engine) {
    if (_ocrEngine == engine) return;
    _ocrEngine = engine;
    notifyListeners();
    unawaited(SessionStorage.saveAppSetting(_ocrEngineSettingKey, engine.name));
  }

  void setShowTextView(bool value) {
    if (_showTextView == value) return;
    _showTextView = value;
    notifyListeners();
  }

  void setGroupParagraphs(bool value) {
    if (_groupParagraphs == value) return;
    _groupParagraphs = value;
    notifyListeners();
    unawaited(
      SessionStorage.saveAppSetting(
        _groupParagraphsSettingKey,
        value ? 'true' : 'false',
      ),
    );
  }

  List<ImageTextRegion> displayRegions(ImageLearningPageData page) {
    return groupRegionsForDisplay(
      page,
      groupParagraphs: _groupParagraphs,
      isAndroid: isAndroid,
    );
  }

  void setSourceLanguage(String value) {
    if (value == session.transcriptionLanguage) return;
    session.transcriptionLanguage = value;
    notifyListeners();
    unawaited(SessionSyncService.saveSession(session));
  }

  void selectPage(int index) {
    if (index < 0 || index >= pages.length || index == _pageIndex) return;
    _pageIndex = index;
    notifyListeners();
  }

  Future<void> scan() async {
    if (_loading || !isAndroid) return;
    await _runTask(() async {
      final scannedPages = await _service.scanAndRecognize(
        sessionId: session.id,
        sourceLanguage: sourceLanguage,
        engine: _ocrEngine,
      );
      if (scannedPages.isEmpty) return;
      final firstNewPage = pages.length;
      pages.addAll(scannedPages);
      for (final page in scannedPages) {
        for (final region in page.regions) {
          _ensureSegment(page, region);
        }
      }
      _pageIndex = firstNewPage;
      await SessionSyncService.saveSession(session);
    });
  }

  Future<void> importFile() async {
    if (_loading || !isWindows) return;
    await _runTask(() async {
      final page = await _service.pickAndRecognizeFile(
        sessionId: session.id,
        sourceLanguage: sourceLanguage,
        engine: _ocrEngine,
      );
      if (page == null) return;
      pages.add(page);
      for (final region in page.regions) {
        _ensureSegment(page, region);
      }
      _pageIndex = pages.length - 1;
      await SessionSyncService.saveSession(session);
    });
  }

  Future<bool> pasteClipboard() async {
    if (_loading || !isWindows) return false;
    var found = false;
    await _runTask(() async {
      final page = await _service.pasteAndRecognizeClipboard(
        sessionId: session.id,
        sourceLanguage: sourceLanguage,
        engine: _ocrEngine,
      );
      if (page == null) return;
      found = true;
      pages.add(page);
      for (final region in page.regions) {
        _ensureSegment(page, region);
      }
      _pageIndex = pages.length - 1;
      await SessionSyncService.saveSession(session);
    });
    return found;
  }

  Future<void> reRecognizeCurrentPage() async {
    final page = currentPage;
    if (_loading || page == null) return;
    final targetIndex = _pageIndex.clamp(0, pages.length - 1).toInt();
    await _runTask(() async {
      final updated = await _service.recognizePage(
        page: page,
        engine: _ocrEngine,
        sourceLanguage: sourceLanguage,
      );
      pages[targetIndex] = updated;
      for (final region in updated.regions) {
        _ensureSegment(updated, region);
      }
      await SessionSyncService.saveSession(session);
    });
  }

  Future<void> _runTask(Future<void> Function() action) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      await action();
    } catch (error) {
      _error = error;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  LearningSegment segmentFor(
    ImageLearningPageData page,
    ImageTextRegion region,
  ) {
    return _ensureSegment(page, region);
  }

  LearningSegment fullTextSegmentFor(ImageLearningPageData page) {
    final text = page.effectiveFullText;
    final engineSuffix = page.ocrEngine.isEmpty ? 'local' : page.ocrEngine;
    final segId = '${page.pageId}_full_$engineSuffix';
    final index = session.learningSegments.indexWhere(
      (segment) => segment.segmentId == segId,
    );
    if (index >= 0) {
      final existing = session.learningSegments[index];
      if (existing.sourceText != text && existing.editedAt.isEmpty) {
        existing.sourceText = text;
        existing.originalSourceText = text;
        existing.sourceTokens = [];
      }
      return existing;
    }
    final segment = LearningSegment(
      segmentId: segId,
      sourceText: text,
      originalSourceText: text,
      sourceLanguage: page.sourceLanguage,
      translationLanguage: session.translationLanguage,
    );
    session.learningSegments.add(segment);
    return segment;
  }

  LearningSegment _ensureSegment(
    ImageLearningPageData page,
    ImageTextRegion region,
  ) {
    final index = session.learningSegments.indexWhere(
      (segment) => segment.segmentId == region.segmentId,
    );
    if (index >= 0) {
      final existing = session.learningSegments[index];
      if (region.regionId.startsWith('para_') &&
          existing.sourceText != region.originalText &&
          existing.editedAt.isEmpty) {
        existing.sourceText = region.originalText;
        existing.originalSourceText = region.originalText;
        existing.sourceTokens = [];
      }
      return existing;
    }
    final segment = LearningSegment(
      segmentId: region.segmentId,
      sourceText: region.originalText,
      originalSourceText: region.originalText,
      sourceLanguage: page.sourceLanguage,
      translationLanguage: session.translationLanguage,
    );
    session.learningSegments.add(segment);
    return segment;
  }

  Future<void> saveLearningChanges() async {
    await SessionSyncService.saveSession(session);
    notifyListeners();
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }
}
