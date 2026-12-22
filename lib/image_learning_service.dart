import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'image_learning_models.dart';
import 'learning_client.dart';
import 'session_storage.dart';

class ImageLearningService {
  static const MethodChannel _windowsOcrChannel = MethodChannel(
    'face_agent/windows_ocr',
  );

  bool get isAndroid => !kIsWeb && Platform.isAndroid;
  bool get isWindows => !kIsWeb && Platform.isWindows;
  bool get isSupported => isAndroid || isWindows;

  Future<List<ImageLearningPageData>> scanAndRecognize({
    required String sessionId,
    required String sourceLanguage,
    required ImageOcrEngine engine,
  }) async {
    if (!isAndroid) {
      throw UnsupportedError('ML Kit document scanning is Android-only');
    }

    final scanner = DocumentScanner(
      options: DocumentScannerOptions(
        documentFormats: const {DocumentFormat.jpeg},
        pageLimit: 10,
        mode: ScannerMode.full,
        isGalleryImport: true,
      ),
    );
    try {
      final result = await scanner.scanDocument();
      final paths = result.images ?? const <String>[];
      final pages = <ImageLearningPageData>[];
      for (var index = 0; index < paths.length; index++) {
        pages.add(
          await _persistAndRecognizePage(
            sourcePath: paths[index],
            sessionId: sessionId,
            sourceLanguage: sourceLanguage,
            pageIndex: index,
            engine: engine,
          ),
        );
      }
      return pages;
    } finally {
      await scanner.close();
    }
  }

  Future<ImageLearningPageData?> pickAndRecognizeFile({
    required String sessionId,
    required String sourceLanguage,
    required ImageOcrEngine engine,
  }) async {
    if (!isWindows) {
      throw UnsupportedError('Native file picker is Windows-only');
    }
    final path = await _windowsOcrChannel.invokeMethod<String>('pickImageFile');
    if (path == null || path.trim().isEmpty) return null;
    return _persistAndRecognizePage(
      sourcePath: path,
      sessionId: sessionId,
      sourceLanguage: sourceLanguage,
      pageIndex: 0,
      engine: engine,
    );
  }

  Future<ImageLearningPageData?> pasteAndRecognizeClipboard({
    required String sessionId,
    required String sourceLanguage,
    required ImageOcrEngine engine,
  }) async {
    if (!isWindows) {
      throw UnsupportedError('Native clipboard image reader is Windows-only');
    }
    final result = await _windowsOcrChannel.invokeMapMethod<String, dynamic>(
      'readClipboardImage',
    );
    if (result == null) return null;
    final rawBytes = result['bytes'];
    if (rawBytes is! Uint8List || rawBytes.isEmpty) return null;
    final ext = (result['ext']?.toString().trim().isNotEmpty == true)
        ? result['ext'].toString().trim()
        : '.png';

    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final pageId = 'img_${sessionId}_${timestamp}_clip';
    final directory = await _sessionMediaDir(sessionId);
    final destination = File('${directory.path}${Platform.pathSeparator}$pageId$ext');
    await destination.writeAsBytes(rawBytes, flush: true);

    final (width, height) = await _readImageDimensions(rawBytes);
    final basePage = ImageLearningPageData(
      pageId: pageId,
      imagePath: destination.path,
      width: width,
      height: height,
      sourceLanguage: sourceLanguage,
      regions: const [],
      createdAt: DateTime.now().toUtc().toIso8601String(),
    );
    return recognizePage(
      page: basePage,
      engine: engine,
      sourceLanguage: sourceLanguage,
    );
  }

  Future<ImageLearningPageData> _persistAndRecognizePage({
    required String sourcePath,
    required String sessionId,
    required String sourceLanguage,
    required int pageIndex,
    required ImageOcrEngine engine,
  }) async {
    final source = File(_filePath(sourcePath));
    if (!await source.exists()) {
      throw FileSystemException('Image file is unavailable', source.path);
    }
    final ext = _extensionFor(source.path);
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final pageId = 'img_${sessionId}_${timestamp}_$pageIndex';
    final directory = await _sessionMediaDir(sessionId);
    final destination = File('${directory.path}${Platform.pathSeparator}$pageId$ext');
    await source.copy(destination.path);

    final bytes = await destination.readAsBytes();
    final (width, height) = await _readImageDimensions(bytes);
    final basePage = ImageLearningPageData(
      pageId: pageId,
      imagePath: destination.path,
      width: width,
      height: height,
      sourceLanguage: sourceLanguage,
      regions: const [],
      createdAt: DateTime.now().toUtc().toIso8601String(),
    );
    return recognizePage(
      page: basePage,
      engine: engine,
      sourceLanguage: sourceLanguage,
    );
  }

  Future<ImageLearningPageData> recognizePage({
    required ImageLearningPageData page,
    required ImageOcrEngine engine,
    required String sourceLanguage,
  }) async {
    return switch (engine) {
      ImageOcrEngine.local =>
        isWindows
            ? _recognizeWithWindowsOcr(page, sourceLanguage)
            : _recognizeWithMlKit(page, sourceLanguage),
      ImageOcrEngine.rapidocr => _recognizeWithServer(
        page,
        engine: 'rapidocr',
        sourceLanguage: sourceLanguage,
      ),
      ImageOcrEngine.gemini => _recognizeWithServer(
        page,
        engine: 'gemini',
        sourceLanguage: sourceLanguage,
      ),
    };
  }

  Future<ImageLearningPageData> _recognizeWithMlKit(
    ImageLearningPageData page,
    String sourceLanguage,
  ) async {
    final stopwatch = Stopwatch()..start();
    final recognizer = TextRecognizer(script: _scriptFor(sourceLanguage));
    try {
      final recognized = await recognizer.processImage(
        InputImage.fromFilePath(page.imagePath),
      );
      final regions = <ImageTextRegion>[];
      final lines = <String>[];
      for (
        var blockIndex = 0;
        blockIndex < recognized.blocks.length;
        blockIndex++
      ) {
        final block = recognized.blocks[blockIndex];
        // Keep line-level regions with native blockIndex preserved so toggling
        // between Line and Paragraph modes requires no re-recognition.
        var emittedLine = false;
        for (var lineIndex = 0; lineIndex < block.lines.length; lineIndex++) {
          final line = block.lines[lineIndex];
          final text = line.text.trim();
          if (text.isEmpty) continue;
          emittedLine = true;
          final regionId = '${page.pageId}_b${blockIndex}_l$lineIndex';
          final rect = line.boundingBox;
          lines.add(text);
          regions.add(
            ImageTextRegion(
              regionId: regionId,
              segmentId: regionId,
              originalText: text,
              blockIndex: blockIndex,
              lineIndex: lineIndex,
              left: _normalized(rect.left, page.width),
              top: _normalized(rect.top, page.height),
              right: _normalized(rect.right, page.width),
              bottom: _normalized(rect.bottom, page.height),
              cornerPoints: line.cornerPoints
                  .map(
                    (point) => ImageLearningPoint(
                      x: _normalized(point.x.toDouble(), page.width),
                      y: _normalized(point.y.toDouble(), page.height),
                    ),
                  )
                  .toList(),
              confidence: line.confidence,
              language: line.recognizedLanguages.isEmpty
                  ? sourceLanguage
                  : line.recognizedLanguages.first,
            ),
          );
        }
        if (!emittedLine) {
          final text = block.text.trim();
          if (text.isEmpty) continue;
          final regionId = '${page.pageId}_b${blockIndex}_l0';
          final rect = block.boundingBox;
          lines.add(text);
          regions.add(
            ImageTextRegion(
              regionId: regionId,
              segmentId: regionId,
              originalText: text,
              blockIndex: blockIndex,
              lineIndex: 0,
              left: _normalized(rect.left, page.width),
              top: _normalized(rect.top, page.height),
              right: _normalized(rect.right, page.width),
              bottom: _normalized(rect.bottom, page.height),
              cornerPoints: block.cornerPoints
                  .map(
                    (point) => ImageLearningPoint(
                      x: _normalized(point.x.toDouble(), page.width),
                      y: _normalized(point.y.toDouble(), page.height),
                    ),
                  )
                  .toList(),
              language: block.recognizedLanguages.isEmpty
                  ? sourceLanguage
                  : block.recognizedLanguages.first,
            ),
          );
        }
      }
      stopwatch.stop();
      return page.copyWith(
        sourceLanguage: sourceLanguage,
        regions: regions,
        ocrEngine: 'local',
        ocrElapsedMs: stopwatch.elapsedMilliseconds,
        ocrFullText: lines.join('\n'),
      );
    } finally {
      await recognizer.close();
    }
  }

  Future<ImageLearningPageData> _recognizeWithWindowsOcr(
    ImageLearningPageData page,
    String sourceLanguage,
  ) async {
    final result = await _windowsOcrChannel.invokeMapMethod<String, dynamic>(
      'recognizeImage',
      {'imagePath': page.imagePath, 'language': sourceLanguage},
    );
    if (result == null) {
      throw StateError('Windows OCR returned an empty response');
    }
    final rawLines = result['lines'];
    final regions = <ImageTextRegion>[];
    final texts = <String>[];
    if (rawLines is List) {
      for (var i = 0; i < rawLines.length; i++) {
        final item = rawLines[i];
        if (item is! Map) continue;
        final rawText = (item['text'] ?? '').toString().trim();
        final text = _cleanCjkSpaces(rawText, sourceLanguage);
        if (text.isEmpty) continue;
        final left = ((item['left'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
        final top = ((item['top'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
        final right = ((item['right'] as num?)?.toDouble() ?? 1).clamp(0.0, 1.0);
        final bottom = ((item['bottom'] as num?)?.toDouble() ?? 1).clamp(0.0, 1.0);
        final regionId = '${page.pageId}_win_l$i';
        texts.add(text);
        regions.add(
          ImageTextRegion(
            regionId: regionId,
            segmentId: regionId,
            originalText: text,
            blockIndex: 0,
            lineIndex: i,
            left: left,
            top: top,
            right: right,
            bottom: bottom,
            cornerPoints: [
              ImageLearningPoint(x: left, y: top),
              ImageLearningPoint(x: right, y: top),
              ImageLearningPoint(x: right, y: bottom),
              ImageLearningPoint(x: left, y: bottom),
            ],
            language: (result['language'] ?? sourceLanguage).toString(),
          ),
        );
      }
    }
    return page.copyWith(
      width: (result['width'] as num?)?.toInt() ?? page.width,
      height: (result['height'] as num?)?.toInt() ?? page.height,
      sourceLanguage: sourceLanguage,
      regions: regions,
      ocrEngine: 'local',
      ocrElapsedMs: (result['elapsedMs'] as num?)?.toInt(),
      ocrFullText: texts.join('\n'),
    );
  }

  Future<ImageLearningPageData> _recognizeWithServer(
    ImageLearningPageData page, {
    required String engine,
    required String sourceLanguage,
  }) async {
    final file = File(page.imagePath);
    if (!await file.exists()) {
      throw FileSystemException('Image file is unavailable', file.path);
    }
    final bytes = await file.readAsBytes();
    final client = LearningClient();
    try {
      final response = await client.recognizeImage(
        engine: engine,
        imageBytes: bytes,
        mimeType: _mimeTypeFor(file.path),
        sourceLanguage: sourceLanguage,
      );
      final rawRegions = response['regions'];
      final regions = <ImageTextRegion>[];
      if (rawRegions is List) {
        for (var i = 0; i < rawRegions.length; i++) {
          final item = rawRegions[i];
          if (item is! Map) continue;
          final text = (item['text'] ?? '').toString().trim();
          if (text.isEmpty) continue;
          final regionId = '${page.pageId}_${engine}_l$i';
          final rawPoints = item['corner_points'];
          final points = rawPoints is List
              ? rawPoints
                    .whereType<Map>()
                    .map(
                      (pt) => ImageLearningPoint(
                        x: ((pt['x'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0),
                        y: ((pt['y'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0),
                      ),
                    )
                    .toList()
              : const <ImageLearningPoint>[];
          regions.add(
            ImageTextRegion(
              regionId: regionId,
              segmentId: regionId,
              originalText: text,
              blockIndex: 0,
              lineIndex: i,
              left: ((item['left'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0),
              top: ((item['top'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0),
              right: ((item['right'] as num?)?.toDouble() ?? 1).clamp(0.0, 1.0),
              bottom: ((item['bottom'] as num?)?.toDouble() ?? 1).clamp(0.0, 1.0),
              cornerPoints: points,
              confidence: (item['confidence'] as num?)?.toDouble(),
              language: (item['language'] ?? sourceLanguage).toString(),
            ),
          );
        }
      }
      final fullText = (response['full_text'] ?? '').toString().trim();
      return page.copyWith(
        width: (response['width'] as num?)?.toInt() ?? page.width,
        height: (response['height'] as num?)?.toInt() ?? page.height,
        sourceLanguage: sourceLanguage,
        regions: regions,
        ocrEngine: engine,
        ocrElapsedMs: (response['elapsed_ms'] as num?)?.toInt(),
        ocrFullText: fullText.isNotEmpty
            ? fullText
            : regions.map((r) => r.originalText).join('\n'),
      );
    } finally {
      client.close();
    }
  }

  Future<Directory> _sessionMediaDir(String sessionId) async {
    final documents = await SessionStorage.documentsDirectory;
    final directory = Directory(
      '${documents.path}${Platform.pathSeparator}FaceAgentMedia'
      '${Platform.pathSeparator}$sessionId',
    );
    await directory.create(recursive: true);
    return directory;
  }

  Future<(int, int)> _readImageDimensions(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final width = frame.image.width;
    final height = frame.image.height;
    frame.image.dispose();
    codec.dispose();
    return (width, height);
  }

  String _cleanCjkSpaces(String text, String language) {
    if (language == 'en') return text;
    // Windows OCR inserts spaces between adjacent CJK characters.
    return text.replaceAllMapped(
      RegExp(
        r'([\u3000-\u30ff\u3400-\u9fff\uf900-\ufaff])\s+([\u3000-\u30ff\u3400-\u9fff\uf900-\ufaff])',
      ),
      (m) => '${m[1]}${m[2]}',
    ).replaceAllMapped(
      RegExp(
        r'([\u3000-\u30ff\u3400-\u9fff\uf900-\ufaff])\s+([\u3000-\u30ff\u3400-\u9fff\uf900-\ufaff])',
      ),
      (m) => '${m[1]}${m[2]}',
    );
  }

  String _extensionFor(String path) {
    final lower = path.toLowerCase();
    for (final ext in const ['.png', '.webp', '.bmp', '.jpeg', '.jpg']) {
      if (lower.endsWith(ext)) return ext == '.jpeg' ? '.jpg' : ext;
    }
    return '.jpg';
  }

  String _mimeTypeFor(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.bmp')) return 'image/bmp';
    return 'image/jpeg';
  }

  TextRecognitionScript _scriptFor(String language) {
    return switch (language) {
      'zh' || 'zh-Hans' || 'zh-Hant' => TextRecognitionScript.chinese,
      'ja' => TextRecognitionScript.japanese,
      _ => TextRecognitionScript.latin,
    };
  }

  String _filePath(String rawPath) {
    final uri = Uri.tryParse(rawPath);
    if (uri != null && uri.scheme == 'file') return uri.toFilePath();
    return rawPath;
  }

  double _normalized(double value, int dimension) {
    if (dimension <= 0) return 0;
    return (value / dimension).clamp(0.0, 1.0).toDouble();
  }
}
