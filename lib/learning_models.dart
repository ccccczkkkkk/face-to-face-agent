class LearningToken {
  final String surface;
  final int start;
  final int end;
  final String lemma;
  final String normalized;
  final String reading;
  final String partOfSpeech;
  final bool selectable;

  const LearningToken({
    required this.surface,
    required this.start,
    required this.end,
    this.lemma = '',
    this.normalized = '',
    this.reading = '',
    this.partOfSpeech = '',
    this.selectable = true,
  });

  LearningToken copyWith({
    String? surface,
    int? start,
    int? end,
    String? lemma,
    String? normalized,
    String? reading,
    String? partOfSpeech,
    bool? selectable,
  }) {
    return LearningToken(
      surface: surface ?? this.surface,
      start: start ?? this.start,
      end: end ?? this.end,
      lemma: lemma ?? this.lemma,
      normalized: normalized ?? this.normalized,
      reading: reading ?? this.reading,
      partOfSpeech: partOfSpeech ?? this.partOfSpeech,
      selectable: selectable ?? this.selectable,
    );
  }

  factory LearningToken.fromJson(Map<String, dynamic> json) {
    return LearningToken(
      surface: (json['surface'] ?? '').toString(),
      start: (json['start'] as num?)?.toInt() ?? 0,
      end: (json['end'] as num?)?.toInt() ?? 0,
      lemma: (json['lemma'] ?? '').toString(),
      normalized: (json['normalized'] ?? '').toString(),
      reading: (json['reading'] ?? '').toString(),
      partOfSpeech: (json['part_of_speech'] ?? '').toString(),
      selectable: json['selectable'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'surface': surface,
    'start': start,
    'end': end,
    'lemma': lemma,
    'normalized': normalized,
    'reading': reading,
    'part_of_speech': partOfSpeech,
    'selectable': selectable,
  };
}

class LearningSegment {
  final String segmentId;
  String captureId;
  int? startMs;
  int? endMs;
  int? finalAudioProcMs;
  String timingSource;
  String boundaryReason;
  List<Map<String, dynamic>> sttTokens;
  String sourceText;
  String originalSourceText;
  String editedSourceText;
  String editedAt;
  String translationText;
  String sourceLanguage;
  String translationLanguage;
  List<LearningToken> sourceTokens;
  List<LearningToken> translationTokens;

  LearningSegment({
    required this.segmentId,
    this.captureId = '',
    this.startMs,
    this.endMs,
    this.finalAudioProcMs,
    this.timingSource = '',
    this.boundaryReason = '',
    List<Map<String, dynamic>>? sttTokens,
    this.sourceText = '',
    this.originalSourceText = '',
    this.editedSourceText = '',
    this.editedAt = '',
    this.translationText = '',
    this.sourceLanguage = 'auto',
    this.translationLanguage = 'zh-Hans',
    List<LearningToken>? sourceTokens,
    List<LearningToken>? translationTokens,
  }) : sttTokens = sttTokens ?? [],
       sourceTokens = sourceTokens ?? [],
       translationTokens = translationTokens ?? [];

  factory LearningSegment.fromJson(Map<String, dynamic> json) {
    return LearningSegment(
      segmentId: (json['segment_id'] ?? json['segmentId'] ?? '').toString(),
      captureId: (json['capture_id'] ?? json['captureId'] ?? '').toString(),
      startMs: ((json['start_ms'] ?? json['startMs']) as num?)?.toInt(),
      endMs: ((json['end_ms'] ?? json['endMs']) as num?)?.toInt(),
      finalAudioProcMs:
          ((json['final_audio_proc_ms'] ?? json['finalAudioProcMs']) as num?)
              ?.toInt(),
      timingSource: (json['timing_source'] ?? json['timingSource'] ?? '')
          .toString(),
      boundaryReason: (json['boundary_reason'] ?? json['boundaryReason'] ?? '')
          .toString(),
      sttTokens: _maps(json['stt_tokens'] ?? json['sttTokens']),
      sourceText: (json['source_text'] ?? json['sourceText'] ?? '').toString(),
      originalSourceText:
          (json['original_source_text'] ?? json['originalSourceText'] ?? '')
              .toString(),
      editedSourceText:
          (json['edited_source_text'] ?? json['editedSourceText'] ?? '')
              .toString(),
      editedAt: (json['edited_at'] ?? json['editedAt'] ?? '').toString(),
      translationText:
          (json['translation_text'] ?? json['translationText'] ?? '')
              .toString(),
      sourceLanguage:
          (json['source_language'] ?? json['sourceLanguage'] ?? 'auto')
              .toString(),
      translationLanguage:
          (json['translation_language'] ??
                  json['translationLanguage'] ??
                  'zh-Hans')
              .toString(),
      sourceTokens: _tokens(json['source_tokens'] ?? json['sourceTokens']),
      translationTokens: _tokens(
        json['translation_tokens'] ?? json['translationTokens'],
      ),
    );
  }

  static List<LearningToken> _tokens(dynamic value) {
    if (value is! List) return [];
    return value
        .whereType<Map>()
        .map((item) => LearningToken.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  static List<Map<String, dynamic>> _maps(dynamic value) {
    if (value is! List) return [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Map<String, dynamic> toJson() => {
    'segment_id': segmentId,
    'capture_id': captureId,
    'start_ms': startMs,
    'end_ms': endMs,
    'final_audio_proc_ms': finalAudioProcMs,
    'timing_source': timingSource,
    'boundary_reason': boundaryReason,
    'stt_tokens': sttTokens,
    'source_text': sourceText,
    'original_source_text': originalSourceText,
    'edited_source_text': editedSourceText,
    'edited_at': editedAt,
    'translation_text': translationText,
    'source_language': sourceLanguage,
    'translation_language': translationLanguage,
    'source_tokens': sourceTokens.map((item) => item.toJson()).toList(),
    'translation_tokens': translationTokens
        .map((item) => item.toJson())
        .toList(),
  };
}

class LearningFollowup {
  final String followupId;
  final String promptType;
  final String promptText;
  final Map<String, dynamic> result;
  final String createdAt;

  const LearningFollowup({
    required this.followupId,
    required this.promptType,
    this.promptText = '',
    this.result = const {},
    this.createdAt = '',
  });

  factory LearningFollowup.fromJson(Map<String, dynamic> json) {
    return LearningFollowup(
      followupId: (json['followup_id'] ?? '').toString(),
      promptType: (json['prompt_type'] ?? '').toString(),
      promptText: (json['prompt_text'] ?? '').toString(),
      result: _stringMap(json['result']),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'followup_id': followupId,
    'prompt_type': promptType,
    'prompt_text': promptText,
    'result': result,
    'created_at': createdAt,
  };
}

class LearningLookupSnapshot {
  final String lookupId;
  final String entryId;
  final String occurrenceId;
  final String sessionId;
  final String segmentId;
  final String side;
  final String selectedText;
  final String sentenceText;
  final int start;
  final int end;
  final String sourceLanguage;
  final String explanationLanguage;
  final String source;
  final Map<String, dynamic> result;
  final List<LearningFollowup> followups;

  const LearningLookupSnapshot({
    required this.lookupId,
    this.entryId = '',
    this.occurrenceId = '',
    this.sessionId = '',
    required this.segmentId,
    required this.side,
    required this.selectedText,
    required this.sentenceText,
    required this.start,
    required this.end,
    required this.sourceLanguage,
    required this.explanationLanguage,
    required this.source,
    required this.result,
    this.followups = const [],
  });

  factory LearningLookupSnapshot.fromJson(Map<String, dynamic> json) {
    final rawFollowups = json['followups'];
    return LearningLookupSnapshot(
      lookupId: (json['lookup_id'] ?? '').toString(),
      entryId: (json['entry_id'] ?? '').toString(),
      occurrenceId: (json['occurrence_id'] ?? '').toString(),
      sessionId: (json['session_id'] ?? '').toString(),
      segmentId: (json['segment_id'] ?? '').toString(),
      side: (json['side'] ?? 'source').toString(),
      selectedText: (json['selected_text'] ?? '').toString(),
      sentenceText: (json['sentence_text'] ?? '').toString(),
      start: (json['start'] as num?)?.toInt() ?? 0,
      end: (json['end'] as num?)?.toInt() ?? 0,
      sourceLanguage: (json['source_language'] ?? 'auto').toString(),
      explanationLanguage: (json['explanation_language'] ?? 'en').toString(),
      source: (json['source'] ?? 'ai').toString(),
      result: _stringMap(json['result']),
      followups: rawFollowups is List
          ? rawFollowups
                .whereType<Map>()
                .map(
                  (item) => LearningFollowup.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList()
          : const [],
    );
  }

  LearningLookupSnapshot withFollowup(LearningFollowup followup) {
    final updated = [...followups];
    final index = updated.indexWhere(
      (item) => item.followupId == followup.followupId,
    );
    if (index >= 0) {
      updated[index] = followup;
    } else {
      updated.add(followup);
    }
    return copyWith(followups: updated);
  }

  LearningLookupSnapshot copyWith({
    String? explanationLanguage,
    Map<String, dynamic>? result,
    List<LearningFollowup>? followups,
  }) {
    return LearningLookupSnapshot(
      lookupId: lookupId,
      entryId: entryId,
      occurrenceId: occurrenceId,
      sessionId: sessionId,
      segmentId: segmentId,
      side: side,
      selectedText: selectedText,
      sentenceText: sentenceText,
      start: start,
      end: end,
      sourceLanguage: sourceLanguage,
      explanationLanguage: explanationLanguage ?? this.explanationLanguage,
      source: source,
      result: result ?? this.result,
      followups: followups ?? this.followups,
    );
  }

  Map<String, dynamic> toJson() => {
    'lookup_id': lookupId,
    'entry_id': entryId,
    'occurrence_id': occurrenceId,
    'session_id': sessionId,
    'segment_id': segmentId,
    'side': side,
    'selected_text': selectedText,
    'sentence_text': sentenceText,
    'start': start,
    'end': end,
    'source_language': sourceLanguage,
    'explanation_language': explanationLanguage,
    'source': source,
    'result': result,
    'followups': followups.map((item) => item.toJson()).toList(),
  };
}

class LearningStudyItem {
  final String entryId;
  final String displayText;
  final String sourceLanguage;
  final String unitType;
  final int queryCount;
  final String lastSeenAt;

  const LearningStudyItem({
    required this.entryId,
    required this.displayText,
    this.sourceLanguage = '',
    this.unitType = '',
    this.queryCount = 0,
    this.lastSeenAt = '',
  });

  factory LearningStudyItem.fromJson(Map<String, dynamic> json) {
    return LearningStudyItem(
      entryId: (json['entry_id'] ?? '').toString(),
      displayText: (json['display_text'] ?? '').toString(),
      sourceLanguage: (json['source_language'] ?? '').toString(),
      unitType: (json['unit_type'] ?? '').toString(),
      queryCount: (json['query_count'] as num?)?.toInt() ?? 0,
      lastSeenAt: (json['last_seen_at'] ?? '').toString(),
    );
  }
}

class LearningStudyItemDetail {
  final LearningStudyItem item;
  final List<LearningLookupSnapshot> lookups;

  const LearningStudyItemDetail({required this.item, this.lookups = const []});

  factory LearningStudyItemDetail.fromJson(Map<String, dynamic> json) {
    final rawEntry = json['entry'];
    final rawLookups = json['lookups'];
    return LearningStudyItemDetail(
      item: LearningStudyItem.fromJson(
        rawEntry is Map
            ? Map<String, dynamic>.from(rawEntry)
            : const <String, dynamic>{},
      ),
      lookups: rawLookups is List
          ? rawLookups
                .whereType<Map>()
                .map(
                  (item) => LearningLookupSnapshot.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList()
          : const [],
    );
  }
}

Map<String, dynamic> _stringMap(dynamic value) {
  return value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
}
