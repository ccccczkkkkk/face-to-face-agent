import 'package:face_agent/conversation_session.dart';
import 'package:face_agent/image_learning_models.dart';
import 'package:face_agent/learning_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('learning session round-trips structured data', () {
    final session = ConversationSession(
      id: '1700000000000',
      title: 'Learning Mode',
      outline: '',
      mode: SessionMode.learning,
      learningSegments: [
        LearningSegment(
          segmentId: 'seg_1',
          sourceText: '日本語です。',
          sourceLanguage: 'ja',
          sourceTokens: const [LearningToken(surface: '日本語', start: 0, end: 3)],
        ),
      ],
      learningLookups: const [
        LearningLookupSnapshot(
          lookupId: 'look_1',
          segmentId: 'seg_1',
          side: 'source',
          selectedText: '日本語',
          sentenceText: '日本語です。',
          start: 0,
          end: 3,
          sourceLanguage: 'ja',
          explanationLanguage: 'zh-Hans',
          source: 'dictionary_ai_grounded',
          result: {'translation': '日语'},
        ),
      ],
    );

    final restored = ConversationSession.fromJson(session.toJson());
    expect(restored.mode, SessionMode.subtitle);
    expect(restored.learningSegments.single.sourceText, '日本語です。');
    expect(restored.learningLookups.single.result['translation'], '日语');
  });

  test('image learning session round-trips page regions', () {
    final session = ConversationSession(
      id: '1700000000002',
      title: 'Image Learning',
      outline: '',
      mode: SessionMode.image,
      imageLearningPages: const [
        ImageLearningPageData(
          pageId: 'page_1',
          imagePath: 'image.jpg',
          width: 1200,
          height: 1600,
          sourceLanguage: 'ja',
          createdAt: '2026-11-18T00:00:00Z',
          regions: [
            ImageTextRegion(
              regionId: 'region_1',
              segmentId: 'region_1',
              originalText: '日本語です。',
              blockIndex: 0,
              lineIndex: 0,
              left: 0.1,
              top: 0.2,
              right: 0.8,
              bottom: 0.3,
            ),
          ],
        ),
      ],
    );

    final restored = ConversationSession.fromJson(session.toJson());
    expect(restored.mode, SessionMode.image);
    expect(
      restored.imageLearningPages.single.regions.single.segmentId,
      'region_1',
    );
  });

  test('retired conversation mode still migrates to subtitle', () {
    final restored = ConversationSession.fromJson({
      'id': '1700000000001',
      'title': 'Legacy',
      'outline': '',
      'mode': 'conversation',
    });
    expect(restored.mode, SessionMode.subtitle);
  });
}
