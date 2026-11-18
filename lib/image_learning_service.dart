import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';

import 'image_learning_models.dart';

class ImageLearningService {
  bool get isSupported => !kIsWeb && Platform.isAndroid;

  Future<List<ImageLearningPageData>> scanAndRecognize({
    required String sessionId,
    required String sourceLanguage,
  }) async {
    if (!isSupported) {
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
          ),
        );
      }
      return pages;
    } finally {
      await scanner.close();
    }
  }

  Future<ImageLearningPageData> _persistAndRecognizePage({
    required String sourcePath,
    required String sessionId,
    required String sourceLanguage,
    required int pageIndex,
  }) async {
    final source = File(_filePath(sourcePath));
    if (!await source.exists()) {
      throw FileSystemException('Scanned image is unavailable', source.path);
    }
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final pageId = 'img_${sessionId}_${timestamp}_$pageIndex';
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory(
      '${documents.path}${Platform.pathSeparator}FaceAgentMedia'
      '${Platform.pathSeparator}$sessionId',
    );
    await directory.create(recursive: true);
    final destination = File(
      '${directory.path}${Platform.pathSeparator}$pageId.jpg',
    );
    await source.copy(destination.path);

    final bytes = await destination.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final width = frame.image.width;
    final height = frame.image.height;
    frame.image.dispose();
    codec.dispose();

    final recognizer = TextRecognizer(script: _scriptFor(sourceLanguage));
    try {
      final recognized = await recognizer.processImage(
        InputImage.fromFilePath(destination.path),
      );
      final regions = <ImageTextRegion>[];
      for (
        var blockIndex = 0;
        blockIndex < recognized.blocks.length;
        blockIndex++
      ) {
        final block = recognized.blocks[blockIndex];
        for (var lineIndex = 0; lineIndex < block.lines.length; lineIndex++) {
          final line = block.lines[lineIndex];
          final text = line.text.trim();
          if (text.isEmpty) continue;
          final regionId = '${pageId}_b${blockIndex}_l$lineIndex';
          final rect = line.boundingBox;
          regions.add(
            ImageTextRegion(
              regionId: regionId,
              segmentId: regionId,
              originalText: text,
              blockIndex: blockIndex,
              lineIndex: lineIndex,
              left: _normalized(rect.left, width),
              top: _normalized(rect.top, height),
              right: _normalized(rect.right, width),
              bottom: _normalized(rect.bottom, height),
              cornerPoints: line.cornerPoints
                  .map(
                    (point) => ImageLearningPoint(
                      x: _normalized(point.x.toDouble(), width),
                      y: _normalized(point.y.toDouble(), height),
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
      }
      return ImageLearningPageData(
        pageId: pageId,
        imagePath: destination.path,
        width: width,
        height: height,
        sourceLanguage: sourceLanguage,
        regions: regions,
        createdAt: DateTime.now().toUtc().toIso8601String(),
      );
    } finally {
      await recognizer.close();
    }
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
