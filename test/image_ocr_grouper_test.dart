import 'package:face_agent/image_learning_models.dart';
import 'package:face_agent/image_ocr_grouper.dart';
import 'package:flutter_test/flutter_test.dart';

ImageTextRegion _region({
  required String id,
  required String text,
  required double left,
  required double top,
  required double right,
  required double bottom,
  int blockIndex = 0,
  int lineIndex = 0,
  double? confidence,
  String language = 'ja',
}) {
  return ImageTextRegion(
    regionId: id,
    segmentId: id,
    originalText: text,
    blockIndex: blockIndex,
    lineIndex: lineIndex,
    left: left,
    top: top,
    right: right,
    bottom: bottom,
    confidence: confidence,
    language: language,
  );
}

ImageLearningPageData _page({
  required List<ImageTextRegion> regions,
  String ocrEngine = 'local',
  String sourceLanguage = 'ja',
}) {
  return ImageLearningPageData(
    pageId: 'p1',
    imagePath: '/tmp/p1.jpg',
    width: 1000,
    height: 1400,
    sourceLanguage: sourceLanguage,
    regions: regions,
    createdAt: '2026-12-22T00:00:00Z',
    ocrEngine: ocrEngine,
  );
}

void main() {
  group('Japanese vertical novel columns', () {
    test('merges RTL columns into paragraphs and respects indent break', () {
      // Intentionally pass columns out of order to verify RTL sorting.
      final regions = [
        _region(
          id: 'p1_win_l3',
          text: 'やがて駅に着いた。',
          left: 0.62,
          top: 0.14, // indented start for paragraph 2
          right: 0.66,
          bottom: 0.72,
          lineIndex: 3,
        ),
        _region(
          id: 'p1_win_l1',
          text: '朝の光を浴びながら、',
          left: 0.74,
          top: 0.10,
          right: 0.78,
          bottom: 0.86,
          lineIndex: 1,
        ),
        _region(
          id: 'p1_win_l2',
          text: '静かに歩いた。',
          left: 0.68,
          top: 0.10,
          right: 0.72,
          bottom: 0.46, // short final column of paragraph 1
          lineIndex: 2,
        ),
        _region(
          id: 'p1_win_l0',
          text: '今日はいい天気だった',
          left: 0.80,
          top: 0.14, // indented start for paragraph 1
          right: 0.84,
          bottom: 0.86,
          lineIndex: 0,
        ),
      ];

      final grouped = groupRegionsIntoParagraphs(regions, sourceLanguage: 'ja');
      expect(grouped.length, 2);

      // Paragraph 1 merges columns 0 -> 1 -> 2 seamlessly.
      expect(grouped[0].originalText, '今日はいい天気だった朝の光を浴びながら、静かに歩いた。');
      expect(grouped[0].regionId, startsWith('para_p1_win_l0_'));
      expect(grouped[0].left, closeTo(0.68, 1e-6));
      expect(grouped[0].top, closeTo(0.10, 1e-6));
      expect(grouped[0].right, closeTo(0.84, 1e-6));
      expect(grouped[0].bottom, closeTo(0.86, 1e-6));
      expect(grouped[0].cornerPoints.length, 4);

      // Paragraph 2 remains a single region with its original ID preserved.
      expect(grouped[1].originalText, 'やがて駅に着いた。');
      expect(grouped[1].regionId, 'p1_win_l3');
    });

    test('joins cross-line Japanese seamlessly without spaces or newlines', () {
      final regions = [
        _region(
          id: 'p1_win_l0',
          text: '彼は窓の外を見つめ',
          left: 0.80,
          top: 0.10,
          right: 0.84,
          bottom: 0.85,
        ),
        _region(
          id: 'p1_win_l1',
          text: 'ながら静かに微笑んだ。',
          left: 0.74,
          top: 0.10,
          right: 0.78,
          bottom: 0.85,
        ),
      ];

      final grouped = groupRegionsIntoParagraphs(regions, sourceLanguage: 'ja');
      expect(grouped.length, 1);
      expect(grouped.first.originalText, '彼は窓の外を見つめながら静かに微笑んだ。');
      expect(grouped.first.originalText.contains('\n'), isFalse);
      expect(grouped.first.originalText.contains(' '), isFalse);
    });

    test('splits vertical columns on a wide blank gap', () {
      final regions = [
        _region(
          id: 'c0',
          text: '最初の段落の文章。',
          left: 0.80,
          top: 0.10,
          right: 0.84,
          bottom: 0.80,
        ),
        _region(
          id: 'c1',
          text: '離れた次の段落。',
          left: 0.66, // gap = 0.80 - 0.70 = 0.10 = 2.5 * s (> 1.5 * s)
          top: 0.10,
          right: 0.70,
          bottom: 0.80,
        ),
      ];

      final grouped = groupRegionsIntoParagraphs(regions, sourceLanguage: 'ja');
      expect(grouped.length, 2);
    });
  });

  group('Horizontal text merging and splitting', () {
    test('merges English lines with spaces and de-hyphenates trailing hyphen', () {
      final regions = [
        _region(
          id: 'e0',
          text: 'This is a trans-',
          left: 0.10,
          top: 0.10,
          right: 0.80,
          bottom: 0.14,
          language: 'en',
        ),
        _region(
          id: 'e1',
          text: 'lation example that wraps',
          left: 0.10,
          top: 0.16,
          right: 0.82,
          bottom: 0.20,
          language: 'en',
        ),
        _region(
          id: 'e2',
          text: 'across three lines.',
          left: 0.10,
          top: 0.22,
          right: 0.55,
          bottom: 0.26,
          language: 'en',
        ),
      ];

      final grouped = groupRegionsIntoParagraphs(regions, sourceLanguage: 'en');
      expect(grouped.length, 1);
      expect(
        grouped.first.originalText,
        'This is a translation example that wraps across three lines.',
      );
      expect(grouped.first.left, closeTo(0.10, 1e-6));
      expect(grouped.first.top, closeTo(0.10, 1e-6));
      expect(grouped.first.right, closeTo(0.82, 1e-6));
      expect(grouped.first.bottom, closeTo(0.26, 1e-6));
    });

    test('merges horizontal CJK lines seamlessly', () {
      final regions = [
        _region(
          id: 'zh0',
          text: '今天天气非常好，我决定去',
          left: 0.10,
          top: 0.10,
          right: 0.88,
          bottom: 0.14,
          language: 'zh-Hans',
        ),
        _region(
          id: 'zh1',
          text: '公园里散步并阅读小说。',
          left: 0.10,
          top: 0.16,
          right: 0.82,
          bottom: 0.20,
          language: 'zh-Hans',
        ),
      ];

      final grouped = groupRegionsIntoParagraphs(
        regions,
        sourceLanguage: 'zh-Hans',
      );
      expect(grouped.length, 1);
      expect(grouped.first.originalText, '今天天气非常好，我决定去公园里散步并阅读小说。');
    });

    test('splits long paragraphs at soft cap preferring sentence punctuation', () {
      final sentenceLines = List.generate(10, (i) {
        final text = i == 7
            ? 'This line finishes a complete sentence.'
            : 'Line number $i continues the same long block';
        return _region(
          id: 'l$i',
          text: text,
          left: 0.10,
          top: 0.05 + i * 0.05,
          right: 0.90,
          bottom: 0.08 + i * 0.05,
          language: 'en',
        );
      });

      final grouped = groupRegionsIntoParagraphs(
        sentenceLines,
        sourceLanguage: 'en',
      );
      expect(grouped.length, 2);
      expect(
        grouped.first.originalText.endsWith('complete sentence.'),
        isTrue,
      );
      expect(
        grouped.last.originalText,
        startsWith('Line number 8'),
      );
    });

    test('splits heading from body text on font size difference', () {
      final regions = [
        _region(
          id: 'h0',
          text: 'Chapter One',
          left: 0.10,
          top: 0.10,
          right: 0.65,
          bottom: 0.18, // height = 0.08 (2x body text)
          language: 'en',
        ),
        _region(
          id: 'b0',
          text: 'It was a bright cold day in April.',
          left: 0.10,
          top: 0.20,
          right: 0.85,
          bottom: 0.24, // height = 0.04
          language: 'en',
        ),
      ];

      final grouped = groupRegionsIntoParagraphs(regions, sourceLanguage: 'en');
      expect(grouped.length, 2);
      expect(grouped[0].originalText, 'Chapter One');
      expect(grouped[1].originalText, 'It was a bright cold day in April.');
    });

    test('produces deterministic IDs across repeated calls', () {
      final regions = [
        _region(
          id: 'r0',
          text: 'First line wraps',
          left: 0.10,
          top: 0.10,
          right: 0.80,
          bottom: 0.14,
          language: 'en',
        ),
        _region(
          id: 'r1',
          text: 'to second line.',
          left: 0.10,
          top: 0.16,
          right: 0.70,
          bottom: 0.20,
          language: 'en',
        ),
      ];
      final first = groupRegionsIntoParagraphs(regions, sourceLanguage: 'en');
      final second = groupRegionsIntoParagraphs(regions, sourceLanguage: 'en');
      expect(first.first.regionId, second.first.regionId);
      expect(first.first.segmentId, first.first.regionId);
    });
  });

  group('groupRegionsForDisplay routing', () {
    test('uses native ML Kit blockIndex on Android', () {
      final page = _page(
        ocrEngine: 'local',
        sourceLanguage: 'ja',
        regions: [
          _region(
            id: 'p1_b0_l0',
            text: '最初の',
            left: 0.10,
            top: 0.10,
            right: 0.40,
            bottom: 0.14,
            blockIndex: 0,
            lineIndex: 0,
          ),
          _region(
            id: 'p1_b0_l1',
            text: 'ブロックです。',
            left: 0.10,
            top: 0.16,
            right: 0.60,
            bottom: 0.20,
            blockIndex: 0,
            lineIndex: 1,
          ),
          // Intentionally close to block 0 to confirm native blockIndex wins.
          _region(
            id: 'p1_b1_l0',
            text: '別ブロック',
            left: 0.10,
            top: 0.21,
            right: 0.50,
            bottom: 0.25,
            blockIndex: 1,
            lineIndex: 0,
          ),
        ],
      );

      final grouped = groupRegionsForDisplay(
        page,
        groupParagraphs: true,
        isAndroid: true,
      );
      expect(grouped.length, 2);
      expect(grouped[0].originalText, '最初のブロックです。');
      expect(grouped[0].blockIndex, 0);
      expect(grouped[0].regionId, startsWith('para_p1_b0_l0_'));
      expect(grouped[1].originalText, '別ブロック');
      expect(grouped[1].blockIndex, 1);
      expect(grouped[1].regionId, 'p1_b1_l0');

      // Toggling off returns raw line-level regions without re-running OCR.
      final raw = groupRegionsForDisplay(
        page,
        groupParagraphs: false,
        isAndroid: true,
      );
      expect(raw.length, 3);
      expect(raw[0].regionId, 'p1_b0_l0');
    });

    test('passes Gemini regions through untouched', () {
      final geminiRegions = [
        _region(
          id: 'p1_gemini_l0',
          text: 'Block one line.',
          left: 0.10,
          top: 0.10,
          right: 0.80,
          bottom: 0.14,
          language: 'en',
        ),
        _region(
          id: 'p1_gemini_l1',
          text: 'Block two line.',
          left: 0.10,
          top: 0.16,
          right: 0.80,
          bottom: 0.20,
          language: 'en',
        ),
      ];
      final page = _page(
        ocrEngine: 'gemini',
        sourceLanguage: 'en',
        regions: geminiRegions,
      );

      final displayed = groupRegionsForDisplay(
        page,
        groupParagraphs: true,
        isAndroid: false,
      );
      expect(identical(displayed, geminiRegions), isTrue);
      expect(displayed.length, 2);
    });

    test('also respects synced ML Kit blockIndex when opened on Windows', () {
      final page = _page(
        ocrEngine: 'local',
        sourceLanguage: 'ja',
        regions: [
          _region(
            id: 'p1_b0_l0',
            text: 'あいう',
            left: 0.10,
            top: 0.10,
            right: 0.40,
            bottom: 0.14,
            blockIndex: 0,
            lineIndex: 0,
          ),
          _region(
            id: 'p1_b0_l1',
            text: 'えお',
            left: 0.10,
            top: 0.16,
            right: 0.30,
            bottom: 0.20,
            blockIndex: 0,
            lineIndex: 1,
          ),
          _region(
            id: 'p1_b1_l0',
            text: 'かきく',
            left: 0.10,
            top: 0.21,
            right: 0.40,
            bottom: 0.25,
            blockIndex: 1,
            lineIndex: 0,
          ),
        ],
      );

      final grouped = groupRegionsForDisplay(
        page,
        groupParagraphs: true,
        isAndroid: false,
      );
      expect(grouped.length, 2);
      expect(grouped[0].originalText, 'あいうえお');
      expect(grouped[1].originalText, 'かきく');
    });

    test(
      'splits oversized single ML Kit block while preserving blockIndex boundaries',
      () {
        // 12 lines inside native blockIndex 0: sentence ends at line 5 (6th line),
        // then a separate paragraph inside blockIndex 1 sits immediately below.
        final regions = [
          for (var i = 0; i < 10; i++)
            _region(
              id: 'p1_b0_l$i',
              text: i == 5
                  ? 'ここで最初の段落が綺麗に終わる。'
                  : 'これは非常に長い日本語ブロックの$i行目です',
              left: 0.10,
              top: 0.04 + i * 0.045,
              right: 0.88,
              bottom: 0.07 + i * 0.045,
              blockIndex: 0,
              lineIndex: i,
            ),
          _region(
            id: 'p1_b1_l0',
            text: '別ブロックの短い文章。',
            left: 0.10,
            top: 0.50,
            right: 0.65,
            bottom: 0.53,
            blockIndex: 1,
            lineIndex: 0,
          ),
        ];
        final page = _page(
          ocrEngine: 'local',
          sourceLanguage: 'ja',
          regions: regions,
        );

        final grouped = groupRegionsForDisplay(
          page,
          groupParagraphs: true,
          isAndroid: true,
        );
        // Oversized block 0 splits into 2 chunks (lines 0..5, lines 6..9),
        // and block 1 stays strictly separate.
        expect(grouped.length, 3);
        expect(grouped[0].blockIndex, 0);
        expect(grouped[0].lineIndex, 0);
        expect(grouped[0].originalText.endsWith('綺麗に終わる。'), isTrue);
        expect(grouped[1].blockIndex, 0);
        expect(grouped[1].lineIndex, 1);
        expect(grouped[1].originalText, startsWith('これは非常に長い日本語ブロックの6行目です'));
        expect(grouped[2].blockIndex, 1);
        expect(grouped[2].originalText, '別ブロックの短い文章。');
        expect(grouped[2].regionId, 'p1_b1_l0');

        // Line mode still returns all 11 raw lines without re-running OCR.
        final raw = groupRegionsForDisplay(
          page,
          groupParagraphs: false,
          isAndroid: true,
        );
        expect(raw.length, 11);
      },
    );

    test(
      'splits single ML Kit block on internal blank gap',
      () {
        final page = _page(
          ocrEngine: 'local',
          sourceLanguage: 'ja',
          regions: [
            _region(
              id: 'p1_b0_l0',
              text: '前半の段落。',
              left: 0.10,
              top: 0.10,
              right: 0.70,
              bottom: 0.14,
              blockIndex: 0,
              lineIndex: 0,
            ),
            _region(
              id: 'p1_b0_l1',
              text: '空白後の後半段落。',
              left: 0.10,
              top: 0.22, // gap = 0.08 = 2.0 * s (> 1.2 * s)
              right: 0.75,
              bottom: 0.26,
              blockIndex: 0,
              lineIndex: 1,
            ),
          ],
        );

        final grouped = groupRegionsForDisplay(
          page,
          groupParagraphs: true,
          isAndroid: true,
        );
        expect(grouped.length, 2);
        expect(grouped[0].blockIndex, 0);
        expect(grouped[1].blockIndex, 0);
        expect(grouped[0].originalText, '前半の段落。');
        expect(grouped[1].originalText, '空白後の後半段落。');
      },
    );
  });

  group('joinOcrLines', () {
    test('handles mixed CJK, English, and hyphenated words', () {
      expect(joinOcrLines('日本語の', '文章です'), '日本語の文章です');
      expect(joinOcrLines('Hello', 'world'), 'Hello world');
      expect(joinOcrLines('algo-', 'rithm'), 'algorithm');
      expect(joinOcrLines('COVID-', '19'), 'COVID- 19');
      expect(joinOcrLines('日本語と', 'English'), '日本語とEnglish');
      expect(joinOcrLines('Hello', '世界'), 'Hello世界');
    });
  });
}
