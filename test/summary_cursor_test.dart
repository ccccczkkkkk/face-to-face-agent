import 'dart:convert';

import 'package:face_agent/conversation_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Retired conversation history survives subtitle migration', () {
    final legacy = ConversationSession.fromJson({
      'id': 'legacy_conversation',
      'mode': 'conversation',
      'title': 'Practice',
      'outline': 'original outline',
      'jaHistory': ['original transcript'],
      'zhHistory': ['original translation'],
      'suggestionHistory': ['original suggestion'],
    });
    final restored = ConversationSession.fromJson(
      jsonDecode(jsonEncode(legacy.toJson())) as Map<String, dynamic>,
    );
    expect(restored.mode, SessionMode.subtitle);
    expect(restored.title, 'Practice');
    expect(restored.outline, 'original outline');
    expect(restored.jaHistory, ['original transcript']);
    expect(restored.zhHistory, ['original translation']);
    expect(restored.suggestionHistory, ['original suggestion']);
    expect(
      restored.summaryHistory.single.textFor('source'),
      'original suggestion',
    );
  });

  test('Legacy sessions load without a summary cursor', () {
    final session = ConversationSession.fromJson({
      'id': 'old_session',
      'mode': 'subtitle',
      'jaHistory': ['old final'],
    });
    expect(session.summaryEndIndex, -1);
    expect(session.jaHistory, ['old final']);
  });

  test('Summary cursor survives the persisted session snapshot', () {
    final session = ConversationSession(
      id: 's',
      title: 'Notes',
      outline: '',
      mode: SessionMode.subtitle,
      jaHistory: ['first', 'second', 'not summarized yet'],
      summaryEndIndex: 2,
    );
    final restored = ConversationSession.fromJson(
      jsonDecode(jsonEncode(session.toJson())) as Map<String, dynamic>,
    );
    expect(restored.summaryEndIndex, 2);
    expect(restored.jaHistory.length, 3);
  });
}
