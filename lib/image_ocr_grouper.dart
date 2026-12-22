import 'dart:math' as math;

import 'image_learning_models.dart';

const int _softMaxChars = 220;
const int _hardMaxChars = 320;
const int _softMaxLines = 6;
const int _hardMaxLines = 8;

final RegExp _cjkCharPattern = RegExp(
  r'[\u2e80-\u2eff\u3000-\u303f\u3040-\u309f\u30a0-\u30ff'
  r'\u31c0-\u31ef\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff'
  r'\ufe30-\ufe4f\uff00-\uffef]',
);

final RegExp _cjkSentenceEndPattern = RegExp(r'[。！？!?」』）\)]+$');
final RegExp _latinSentenceEndPattern = RegExp(r'[.!?]["\u201d\u2019\)\]]*$');
final RegExp _leadingIndentOrQuotePattern = RegExp(r'^[\u3000\s]*[「『（\(]');
final RegExp _leadingFullWidthSpacePattern = RegExp(r'^\u3000+');
final RegExp _trailingHyphenPattern = RegExp(r'[A-Za-z][-\u2010\u00ad]$');
final RegExp _leadingLowerAsciiPattern = RegExp(r'^[a-z]');
final RegExp _mlKitRegionIdPattern = RegExp(r'_b\d+_l\d+$');

enum _TextOrientation { vertical, horizontal, ambiguous }

/// Returns the regions to display for [page].
///
/// - When [groupParagraphs] is `false`, returns the raw line-level regions.
/// - For Gemini OCR (`ocrEngine == 'gemini'`), returns regions as-is because
///   Gemini already emits prompt-guided paragraph/bubble blocks.
/// - For Android ML Kit (`ocrEngine == 'local'` on Android or when regions
///   carry native `_b<block>_l<line>` IDs), groups strictly by native
///   [ImageTextRegion.blockIndex].
/// - For flat-line engines (Windows.Media.Ocr, RapidOCR, etc.), runs geometric
///   line-to-paragraph merging supporting both horizontal and vertical CJK.
List<ImageTextRegion> groupRegionsForDisplay(
  ImageLearningPageData page, {
  required bool groupParagraphs,
  required bool isAndroid,
}) {
  final raw = page.regions;
  if (!groupParagraphs || raw.length <= 1) return raw;

  final engine = page.ocrEngine.trim().toLowerCase();
  if (engine == 'gemini') return raw;

  if (engine == 'local' && (isAndroid || _looksLikeMlKitRegions(raw))) {
    return groupRegionsByBlockIndex(raw, sourceLanguage: page.sourceLanguage);
  }

  return groupRegionsIntoParagraphs(raw, sourceLanguage: page.sourceLanguage);
}

/// Groups line-level ML Kit regions within their native
/// [ImageTextRegion.blockIndex] boundaries, applying geometric paragraph
/// splitting and soft/hard caps inside each block so oversized ML Kit
/// TextBlocks stay compact and comparable to Windows OCR.
List<ImageTextRegion> groupRegionsByBlockIndex(
  List<ImageTextRegion> regions, {
  String sourceLanguage = '',
}) {
  if (regions.length <= 1) return regions;

  final grouped = <int, List<ImageTextRegion>>{};
  for (final region in regions) {
    if (region.originalText.trim().isEmpty) continue;
    grouped.putIfAbsent(region.blockIndex, () => []).add(region);
  }
  if (grouped.isEmpty) return const [];

  final blockIndices = grouped.keys.toList()..sort();
  final result = <ImageTextRegion>[];
  for (final blockIndex in blockIndices) {
    final members = grouped[blockIndex]!
      ..sort((a, b) => a.lineIndex.compareTo(b.lineIndex));
    if (members.length == 1) {
      result.add(members.first);
    } else {
      // Never merge across native ML Kit blockIndex boundaries, but still
      // split oversized blocks on gaps, indents, font changes, and caps.
      final subGroups = groupRegionsIntoParagraphs(
        members,
        sourceLanguage: sourceLanguage,
      );
      for (var subIndex = 0; subIndex < subGroups.length; subIndex++) {
        final chunk = subGroups[subIndex];
        result.add(
          ImageTextRegion(
            regionId: chunk.regionId,
            segmentId: chunk.segmentId,
            originalText: chunk.originalText,
            blockIndex: blockIndex,
            lineIndex: subIndex,
            left: chunk.left,
            top: chunk.top,
            right: chunk.right,
            bottom: chunk.bottom,
            cornerPoints: chunk.cornerPoints,
            confidence: chunk.confidence,
            language: chunk.language,
          ),
        );
      }
    }
  }
  return result;
}

/// Groups flat OCR line regions into coherent paragraph blocks.
///
/// Supports both horizontal text (top-to-bottom, left-to-right) and vertical
/// Japanese columns (right-to-left, top-to-bottom).
List<ImageTextRegion> groupRegionsIntoParagraphs(
  List<ImageTextRegion> regions, {
  String sourceLanguage = '',
}) {
  final nonEmpty = regions
      .where((r) => r.originalText.trim().isNotEmpty)
      .toList(growable: false);
  if (nonEmpty.length <= 1) return nonEmpty;

  final dominant = _detectDominantOrientation(nonEmpty);
  final vertical = <ImageTextRegion>[];
  final horizontal = <ImageTextRegion>[];

  for (final region in nonEmpty) {
    final orientation = _classifyRegion(region);
    final resolved = orientation == _TextOrientation.ambiguous
        ? dominant
        : orientation;
    if (resolved == _TextOrientation.vertical) {
      vertical.add(region);
    } else {
      horizontal.add(region);
    }
  }

  final verticalGroups = vertical.isEmpty
      ? const <List<ImageTextRegion>>[]
      : _groupDirectional(vertical, isVertical: true);
  final horizontalGroups = horizontal.isEmpty
      ? const <List<ImageTextRegion>>[]
      : _groupDirectional(horizontal, isVertical: false);

  final allGroups = <List<ImageTextRegion>>[];
  if (dominant == _TextOrientation.vertical) {
    allGroups
      ..addAll(verticalGroups)
      ..addAll(horizontalGroups);
  } else {
    allGroups
      ..addAll(horizontalGroups)
      ..addAll(verticalGroups);
  }

  final merged = <ImageTextRegion>[];
  for (var i = 0; i < allGroups.length; i++) {
    final members = allGroups[i];
    if (members.length == 1) {
      merged.add(members.first);
    } else {
      merged.add(
        _mergeGroup(members, blockIndex: i, sourceLanguage: sourceLanguage),
      );
    }
  }
  return merged;
}

/// Joins consecutive OCR lines belonging to the same paragraph cleanly.
///
/// - Seamless (no space/newline) when either side involves CJK characters.
/// - For English/Latin, de-hyphenates a trailing hyphen before a lowercase
///   continuation; otherwise joins with a single space.
String joinOcrLines(String previous, String next) {
  final prev = previous.trim();
  final curr = next.trim();
  if (prev.isEmpty) return curr;
  if (curr.isEmpty) return prev;

  if (_trailingHyphenPattern.hasMatch(prev) &&
      _leadingLowerAsciiPattern.hasMatch(curr)) {
    return '${prev.substring(0, prev.length - 1)}$curr';
  }

  final lastChar = prev.substring(prev.length - 1);
  final firstChar = curr.substring(0, 1);
  final prevIsCjk = _cjkCharPattern.hasMatch(lastChar);
  final currIsCjk = _cjkCharPattern.hasMatch(firstChar);

  if (prevIsCjk || currIsCjk) {
    return '$prev$curr';
  }
  return '$prev $curr';
}

bool _looksLikeMlKitRegions(List<ImageTextRegion> regions) {
  if (regions.isEmpty) return false;
  var hasMlKitId = false;
  for (final region in regions) {
    if (_mlKitRegionIdPattern.hasMatch(region.regionId)) {
      hasMlKitId = true;
      break;
    }
  }
  if (hasMlKitId) return true;
  final distinctBlocks = regions.map((r) => r.blockIndex).toSet();
  return distinctBlocks.length > 1;
}

double _width(ImageTextRegion r) => math.max(0.0, r.right - r.left);
double _height(ImageTextRegion r) => math.max(0.0, r.bottom - r.top);
double _centerX(ImageTextRegion r) => (r.left + r.right) / 2.0;
double _centerY(ImageTextRegion r) => (r.top + r.bottom) / 2.0;

_TextOrientation _classifyRegion(ImageTextRegion r) {
  final w = _width(r);
  final h = _height(r);
  if (w <= 0 || h <= 0) return _TextOrientation.ambiguous;
  if (h > w * 1.4) return _TextOrientation.vertical;
  if (w > h * 1.2) return _TextOrientation.horizontal;
  return _TextOrientation.ambiguous;
}

_TextOrientation _detectDominantOrientation(List<ImageTextRegion> regions) {
  var verticalWeight = 0;
  var horizontalWeight = 0;
  for (final r in regions) {
    final weight = math.max(1, r.originalText.trim().length);
    switch (_classifyRegion(r)) {
      case _TextOrientation.vertical:
        verticalWeight += weight;
      case _TextOrientation.horizontal:
        horizontalWeight += weight;
      case _TextOrientation.ambiguous:
        break;
    }
  }
  return verticalWeight > horizontalWeight
      ? _TextOrientation.vertical
      : _TextOrientation.horizontal;
}

double _median(List<double> values) {
  if (values.isEmpty) return 0;
  final sorted = List<double>.from(values)..sort();
  final mid = sorted.length ~/ 2;
  if (sorted.length.isOdd) return sorted[mid];
  return (sorted[mid - 1] + sorted[mid]) / 2.0;
}

bool _endsWithSentencePunctuation(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return false;
  return _cjkSentenceEndPattern.hasMatch(trimmed) ||
      _latinSentenceEndPattern.hasMatch(trimmed);
}

List<List<ImageTextRegion>> _groupDirectional(
  List<ImageTextRegion> regions, {
  required bool isVertical,
}) {
  final fontSizes = regions
      .map((r) => isVertical ? _width(r) : _height(r))
      .where((v) => v > 0)
      .toList();
  final baseSize = math.max(1e-4, _median(fontSizes));

  final ordered = _sortReadingOrder(
    regions,
    isVertical: isVertical,
    baseSize: baseSize,
  );

  // Reference body margin & span help detect paragraph indents and short ends.
  final refStart = _computeReferenceStart(ordered, isVertical: isVertical);
  final refLength = _computeReferenceLength(ordered, isVertical: isVertical);

  final groups = <List<ImageTextRegion>>[];
  var current = <ImageTextRegion>[ordered.first];
  var currentChars = ordered.first.originalText.trim().length;
  double? lastGap;

  for (var i = 1; i < ordered.length; i++) {
    final prev = current.last;
    final curr = ordered[i];
    final prevSize = math.max(1e-4, isVertical ? _width(prev) : _height(prev));
    final currSize = math.max(1e-4, isVertical ? _width(curr) : _height(curr));
    final groupRefSize = math.max(
      1e-4,
      _median(
        current
            .map((r) => isVertical ? _width(r) : _height(r))
            .where((v) => v > 0)
            .toList(),
      ),
    );

    final canMerge = _shouldMergeAdjacent(
      prev: prev,
      curr: curr,
      group: current,
      groupCharCount: currentChars,
      prevSize: prevSize,
      currSize: currSize,
      groupRefSize: groupRefSize,
      baseSize: baseSize,
      refStart: refStart,
      refLength: refLength,
      lastGap: lastGap,
      isVertical: isVertical,
    );

    if (canMerge) {
      lastGap = _lineGap(prev, curr, isVertical: isVertical);
      current.add(curr);
      currentChars += curr.originalText.trim().length;
    } else {
      groups.add(current);
      current = <ImageTextRegion>[curr];
      currentChars = curr.originalText.trim().length;
      lastGap = null;
    }
  }
  groups.add(current);
  return groups;
}

/// Strictly transitive reading-order sort via slot bucketing.
List<ImageTextRegion> _sortReadingOrder(
  List<ImageTextRegion> regions, {
  required bool isVertical,
  required double baseSize,
}) {
  if (regions.length <= 1) return regions;

  final byPrimary = List<ImageTextRegion>.from(regions)
    ..sort((a, b) {
      if (isVertical) {
        final cmp = _centerX(b).compareTo(_centerX(a));
        return cmp != 0 ? cmp : a.top.compareTo(b.top);
      }
      final cmp = _centerY(a).compareTo(_centerY(b));
      return cmp != 0 ? cmp : a.left.compareTo(b.left);
    });

  final slots = <List<ImageTextRegion>>[];
  final slotCenters = <double>[];
  final tolerance = baseSize * (isVertical ? 0.6 : 0.5);

  for (final region in byPrimary) {
    final center = isVertical ? _centerX(region) : _centerY(region);
    if (slots.isEmpty || (center - slotCenters.last).abs() > tolerance) {
      slots.add([region]);
      slotCenters.add(center);
    } else {
      final slot = slots.last;
      slot.add(region);
      final sum = slot.fold<double>(
        0,
        (acc, r) => acc + (isVertical ? _centerX(r) : _centerY(r)),
      );
      slotCenters[slotCenters.length - 1] = sum / slot.length;
    }
  }

  final ordered = <ImageTextRegion>[];
  for (final slot in slots) {
    slot.sort(
      (a, b) => isVertical ? a.top.compareTo(b.top) : a.left.compareTo(b.left),
    );
    ordered.addAll(slot);
  }
  return ordered;
}

double _computeReferenceStart(
  List<ImageTextRegion> regions, {
  required bool isVertical,
}) {
  final starts = regions.map((r) => isVertical ? r.top : r.left).toList()
    ..sort();
  if (starts.isEmpty) return 0;
  // Use the lower quartile-ish (smallest non-outlier) start margin.
  final idx = math.min(starts.length - 1, math.max(0, starts.length ~/ 6));
  return starts[idx];
}

double _computeReferenceLength(
  List<ImageTextRegion> regions, {
  required bool isVertical,
}) {
  final lengths = regions.map((r) => isVertical ? _height(r) : _width(r)).toList()
    ..sort();
  if (lengths.isEmpty) return 0;
  // 80th percentile approximates full line/column length without outliers.
  final idx = ((lengths.length - 1) * 0.8).round();
  return lengths[idx];
}

double _lineGap(
  ImageTextRegion prev,
  ImageTextRegion curr, {
  required bool isVertical,
}) {
  if (isVertical) {
    // Vertical columns progress right -> left.
    return prev.left - curr.right;
  }
  // Horizontal lines progress top -> bottom.
  return curr.top - prev.bottom;
}

bool _shouldMergeAdjacent({
  required ImageTextRegion prev,
  required ImageTextRegion curr,
  required List<ImageTextRegion> group,
  required int groupCharCount,
  required double prevSize,
  required double currSize,
  required double groupRefSize,
  required double baseSize,
  required double refStart,
  required double refLength,
  required double? lastGap,
  required bool isVertical,
}) {
  final s = math.max(1e-4, groupRefSize > 0 ? groupRefSize : baseSize);

  // 1. Font-size similarity (ratio <= 1.45 against both neighbor and group).
  final pairRatio = math.max(prevSize, currSize) / math.min(prevSize, currSize);
  final groupRatio =
      math.max(groupRefSize, currSize) / math.min(groupRefSize, currSize);
  if (pairRatio > 1.45 || groupRatio > 1.45) return false;

  // 2. Soft/hard paragraph cap, preferring breaks after sentence punctuation.
  final prevEndsSentence = _endsWithSentencePunctuation(prev.originalText);
  if (groupCharCount >= _hardMaxChars || group.length >= _hardMaxLines) {
    return false;
  }
  if ((groupCharCount >= _softMaxChars || group.length >= _softMaxLines) &&
      prevEndsSentence) {
    return false;
  }

  // Check if curr is a continuation within the exact same column/row slot
  // (e.g., a single line or vertical column split into two bounding boxes).
  final prevPrimary = isVertical ? _centerX(prev) : _centerY(prev);
  final currPrimary = isVertical ? _centerX(curr) : _centerY(curr);
  final sameSlot = (prevPrimary - currPrimary).abs() <= s * 0.55;
  if (sameSlot) {
    final inlineGap = isVertical
        ? curr.top - prev.bottom
        : curr.left - prev.right;
    if (inlineGap >= -s * 0.5 && inlineGap <= s * 1.5) {
      return true;
    }
    return false;
  }

  // 3. Adjacent line/column spacing limit.
  final gap = _lineGap(prev, curr, isVertical: isVertical);
  final maxGap = isVertical ? 1.5 * s : 1.2 * s;
  if (gap > maxGap || gap < -0.6 * s) return false;

  // Clear relative blank gap after a sentence end.
  if (prevEndsSentence &&
      lastGap != null &&
      lastGap > s * 0.05 &&
      gap > math.max(lastGap * 2.2, s * 0.85)) {
    return false;
  }

  // 4. Projection overlap or start-edge alignment (allowing ~1-2*s indent).
  final prevStart = isVertical ? prev.top : prev.left;
  final prevEnd = isVertical ? prev.bottom : prev.right;
  final currStart = isVertical ? curr.top : curr.left;
  final currEnd = isVertical ? curr.bottom : curr.right;
  final prevLen = math.max(0.0, prevEnd - prevStart);
  final currLen = math.max(0.0, currEnd - currStart);
  final minLen = math.min(prevLen, currLen);
  final overlap = math.min(prevEnd, currEnd) - math.max(prevStart, currStart);

  final hasOverlap = minLen > 0 && overlap >= minLen * 0.15;
  final startAligned =
      (currStart - prevStart).abs() <= 2.0 * s ||
      (currStart - group.firstStart(isVertical)).abs() <= 2.0 * s;
  if (!hasOverlap && !startAligned) return false;

  // 5. Natural paragraph break heuristics:
  //    a) Next line/column is indented relative to body margin (or prev line)
  //       after a sentence end.
  //    b) Previous line/column is noticeably shorter than typical line length
  //       and ends with sentence punctuation.
  final currRawText = curr.originalText;
  final currHasLeadingSpace = _leadingFullWidthSpacePattern.hasMatch(
    currRawText,
  );
  final currStartsQuote = _leadingIndentOrQuotePattern.hasMatch(currRawText);
  final indentFromMargin = currStart - refStart;
  final indentFromPrev = currStart - prevStart;
  final isIndented =
      currHasLeadingSpace ||
      (indentFromMargin >= s * 0.55 && indentFromMargin <= s * 2.5) ||
      (indentFromPrev >= s * 0.55 && indentFromPrev <= s * 2.5);

  final prevIsShort =
      refLength > 0 &&
      prevLen < refLength * 0.78 &&
      (refLength - prevLen) >= s * 1.8;
  final prevMuchShorterThanCurr =
      currLen > 0 && prevLen < currLen * 0.75 && (currLen - prevLen) >= s * 1.8;

  if (prevEndsSentence && isIndented) {
    return false;
  }
  if (prevEndsSentence && (prevIsShort || prevMuchShorterThanCurr)) {
    if (isIndented || currStartsQuote) return false;
    // Strong short-line break even if the OCR engine trimmed leading spaces.
    final veryShort =
        (refLength > 0 &&
            prevLen < refLength * 0.68 &&
            (refLength - prevLen) >= s * 2.4) ||
        (currLen > 0 &&
            prevLen < currLen * 0.68 &&
            (currLen - prevLen) >= s * 2.4);
    if (veryShort) return false;
  }

  return true;
}

extension on List<ImageTextRegion> {
  double firstStart(bool isVertical) {
    if (isEmpty) return 0;
    return isVertical ? first.top : first.left;
  }
}

ImageTextRegion _mergeGroup(
  List<ImageTextRegion> members, {
  required int blockIndex,
  required String sourceLanguage,
}) {
  final first = members.first;
  var left = first.left;
  var top = first.top;
  var right = first.right;
  var bottom = first.bottom;
  var text = first.originalText.trim();
  var confidenceSum = 0.0;
  var confidenceCount = 0;
  var language = first.language;

  if (first.confidence != null) {
    confidenceSum += first.confidence!;
    confidenceCount++;
  }

  for (var i = 1; i < members.length; i++) {
    final region = members[i];
    if (region.left < left) left = region.left;
    if (region.top < top) top = region.top;
    if (region.right > right) right = region.right;
    if (region.bottom > bottom) bottom = region.bottom;
    text = joinOcrLines(text, region.originalText);
    if (region.confidence != null) {
      confidenceSum += region.confidence!;
      confidenceCount++;
    }
    if (language.isEmpty && region.language.isNotEmpty) {
      language = region.language;
    }
  }

  final memberKey = members.map((r) => r.regionId).join('|');
  final id = 'para_${first.regionId}_${_fnv1aHex(memberKey)}';

  return ImageTextRegion(
    regionId: id,
    segmentId: id,
    originalText: text,
    blockIndex: blockIndex,
    lineIndex: 0,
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
    confidence: confidenceCount > 0 ? confidenceSum / confidenceCount : null,
    language: language.isNotEmpty ? language : sourceLanguage,
  );
}

String _fnv1aHex(String input) {
  var hash = 0x811c9dc5;
  for (final unit in input.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}
