class ImageLearningPoint {
  const ImageLearningPoint({required this.x, required this.y});

  final double x;
  final double y;

  factory ImageLearningPoint.fromJson(Map<String, dynamic> json) {
    return ImageLearningPoint(
      x: (json['x'] as num?)?.toDouble() ?? 0,
      y: (json['y'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {'x': x, 'y': y};
}

class ImageTextRegion {
  const ImageTextRegion({
    required this.regionId,
    required this.segmentId,
    required this.originalText,
    required this.blockIndex,
    required this.lineIndex,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    this.cornerPoints = const [],
    this.confidence,
    this.language = '',
  });

  final String regionId;
  final String segmentId;
  final String originalText;
  final int blockIndex;
  final int lineIndex;
  final double left;
  final double top;
  final double right;
  final double bottom;
  final List<ImageLearningPoint> cornerPoints;
  final double? confidence;
  final String language;

  factory ImageTextRegion.fromJson(Map<String, dynamic> json) {
    final points = json['cornerPoints'];
    return ImageTextRegion(
      regionId: (json['regionId'] ?? '').toString(),
      segmentId: (json['segmentId'] ?? '').toString(),
      originalText: (json['originalText'] ?? '').toString(),
      blockIndex: (json['blockIndex'] as num?)?.toInt() ?? 0,
      lineIndex: (json['lineIndex'] as num?)?.toInt() ?? 0,
      left: (json['left'] as num?)?.toDouble() ?? 0,
      top: (json['top'] as num?)?.toDouble() ?? 0,
      right: (json['right'] as num?)?.toDouble() ?? 0,
      bottom: (json['bottom'] as num?)?.toDouble() ?? 0,
      cornerPoints: points is List
          ? points
                .whereType<Map>()
                .map(
                  (point) => ImageLearningPoint.fromJson(
                    Map<String, dynamic>.from(point),
                  ),
                )
                .toList()
          : const [],
      confidence: (json['confidence'] as num?)?.toDouble(),
      language: (json['language'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'regionId': regionId,
    'segmentId': segmentId,
    'originalText': originalText,
    'blockIndex': blockIndex,
    'lineIndex': lineIndex,
    'left': left,
    'top': top,
    'right': right,
    'bottom': bottom,
    'cornerPoints': cornerPoints.map((point) => point.toJson()).toList(),
    'confidence': confidence,
    'language': language,
  };
}

enum ImageOcrEngine {
  local,
  rapidocr,
  gemini;

  static ImageOcrEngine fromName(String? raw) {
    return switch ((raw ?? '').trim().toLowerCase()) {
      'rapidocr' => ImageOcrEngine.rapidocr,
      'gemini' => ImageOcrEngine.gemini,
      _ => ImageOcrEngine.local,
    };
  }
}

class ImageLearningPageData {
  const ImageLearningPageData({
    required this.pageId,
    required this.imagePath,
    required this.width,
    required this.height,
    required this.sourceLanguage,
    required this.regions,
    required this.createdAt,
    this.imageUploaded = false,
    this.ocrEngine = '',
    this.ocrElapsedMs,
    this.ocrFullText = '',
  });

  final String pageId;
  final String imagePath;
  final int width;
  final int height;
  final String sourceLanguage;
  final List<ImageTextRegion> regions;
  final String createdAt;
  final bool imageUploaded;
  final String ocrEngine;
  final int? ocrElapsedMs;
  final String ocrFullText;

  String get effectiveFullText {
    if (ocrFullText.trim().isNotEmpty) return ocrFullText;
    return regions.map((r) => r.originalText).where((t) => t.isNotEmpty).join('\n');
  }

  ImageLearningPageData copyWith({
    String? imagePath,
    bool? imageUploaded,
    int? width,
    int? height,
    String? sourceLanguage,
    List<ImageTextRegion>? regions,
    String? ocrEngine,
    int? ocrElapsedMs,
    String? ocrFullText,
  }) {
    return ImageLearningPageData(
      pageId: pageId,
      imagePath: imagePath ?? this.imagePath,
      width: width ?? this.width,
      height: height ?? this.height,
      sourceLanguage: sourceLanguage ?? this.sourceLanguage,
      regions: regions ?? this.regions,
      createdAt: createdAt,
      imageUploaded: imageUploaded ?? this.imageUploaded,
      ocrEngine: ocrEngine ?? this.ocrEngine,
      ocrElapsedMs: ocrElapsedMs ?? this.ocrElapsedMs,
      ocrFullText: ocrFullText ?? this.ocrFullText,
    );
  }

  factory ImageLearningPageData.fromJson(Map<String, dynamic> json) {
    final regions = json['regions'];
    return ImageLearningPageData(
      pageId: (json['pageId'] ?? '').toString(),
      imagePath: (json['imagePath'] ?? '').toString(),
      width: (json['width'] as num?)?.toInt() ?? 0,
      height: (json['height'] as num?)?.toInt() ?? 0,
      sourceLanguage: (json['sourceLanguage'] ?? 'ja').toString(),
      regions: regions is List
          ? regions
                .whereType<Map>()
                .map(
                  (region) => ImageTextRegion.fromJson(
                    Map<String, dynamic>.from(region),
                  ),
                )
                .toList()
          : const [],
      createdAt: (json['createdAt'] ?? '').toString(),
      imageUploaded: json['imageUploaded'] == true,
      ocrEngine: (json['ocrEngine'] ?? '').toString(),
      ocrElapsedMs: (json['ocrElapsedMs'] as num?)?.toInt(),
      ocrFullText: (json['ocrFullText'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'pageId': pageId,
    'imagePath': imagePath,
    'width': width,
    'height': height,
    'sourceLanguage': sourceLanguage,
    'regions': regions.map((region) => region.toJson()).toList(),
    'createdAt': createdAt,
    'imageUploaded': imageUploaded,
    'ocrEngine': ocrEngine,
    'ocrElapsedMs': ocrElapsedMs,
    'ocrFullText': ocrFullText,
  };
}
