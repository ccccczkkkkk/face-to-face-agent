import 'package:face_agent/conversation_session.dart';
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
    expect(restored.mode, SessionMode.learning);
    expect(restored.learningSegments.single.sourceText, '日本語です。');
    expect(restored.learningLookups.single.result['translation'], '日语');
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
