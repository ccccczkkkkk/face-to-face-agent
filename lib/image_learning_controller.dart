import 'dart:async';

import 'package:flutter/foundation.dart';

import 'conversation_session.dart';
import 'image_learning_models.dart';
import 'image_learning_service.dart';
import 'learning_models.dart';
import 'session_sync_service.dart';

class ImageLearningController extends ChangeNotifier {
  ImageLearningController({
    required this.session,
    ImageLearningService? service,
  }) : _service = service ?? ImageLearningService();

  final ConversationSession session;
  final ImageLearningService _service;

  bool _loading = false;
  Object? _error;
  int _pageIndex = 0;

  bool get loading => _loading;
  bool get supported => _service.isSupported;
  Object? get error => _error;
  int get pageIndex => _pageIndex;
  List<ImageLearningPageData> get pages => session.imageLearningPages;

  ImageLearningPageData? get currentPage {
    if (pages.isEmpty) return null;
    return pages[_pageIndex.clamp(0, pages.length - 1).toInt()];
  }

  String get sourceLanguage {
    final value = session.transcriptionLanguage;
    return value == 'auto' ? 'ja' : value;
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
    if (_loading || !supported) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final scannedPages = await _service.scanAndRecognize(
        sessionId: session.id,
        sourceLanguage: sourceLanguage,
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

  LearningSegment _ensureSegment(
    ImageLearningPageData page,
    ImageTextRegion region,
  ) {
    final index = session.learningSegments.indexWhere(
      (segment) => segment.segmentId == region.segmentId,
    );
    if (index >= 0) return session.learningSegments[index];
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
