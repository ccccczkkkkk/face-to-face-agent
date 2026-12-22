import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'app_config.dart';
import 'learning_models.dart';

class LearningClient {
  LearningClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<LearningSegment> tokenizeSegment({
    required String sessionId,
    required String segmentId,
    required String text,
    required String sourceLanguage,
    required String translationLanguage,
  }) async {
    final json = await _request(
      'POST',
      '/tokenize',
      body: {
        'session_id': sessionId,
        'segment_id': segmentId,
        'text': text,
        'source_language': sourceLanguage,
        'translation_language': translationLanguage,
      },
    );
    return LearningSegment.fromJson(json);
  }

  Future<LearningLookupSnapshot> lookup({
    required String requestId,
    required String sessionId,
    required String segmentId,
    required String side,
    required String selectedText,
    required String normalizedText,
    required String sentenceText,
    required String nearbyContext,
    required int start,
    required int end,
    required int tokenCount,
    required String sourceLanguage,
    required String explanationLanguage,
  }) async {
    final body = {
      'request_id': requestId,
      'session_id': sessionId,
      'segment_id': segmentId,
      'side': side,
      'selected_text': selectedText,
      'normalized_text': normalizedText,
      'sentence_text': sentenceText,
      'nearby_context': nearbyContext,
      'start': start,
      'end': end,
      'token_count': tokenCount,
      'source_language': sourceLanguage,
      'explanation_language': explanationLanguage,
    };
    final json = await _request('POST', '/lookup', body: body);
    json.addAll({
      'session_id': sessionId,
      'segment_id': segmentId,
      'side': side,
      'selected_text': selectedText,
      'sentence_text': sentenceText,
      'start': start,
      'end': end,
      'source_language': sourceLanguage,
      'explanation_language': explanationLanguage,
    });
    return LearningLookupSnapshot.fromJson(json);
  }

  Future<LearningFollowup> followup({
    required String lookupId,
    required String promptType,
    String promptText = '',
  }) async {
    final json = await _request(
      'POST',
      '/lookups/${Uri.encodeComponent(lookupId)}/followups',
      body: {'prompt_type': promptType, 'prompt_text': promptText},
    );
    return LearningFollowup.fromJson(json);
  }

  Future<LearningSegment> updateTranscriptSegment({
    required String sessionId,
    required LearningSegment segment,
  }) async {
    final json = await _request(
      'PUT',
      '/segments/${Uri.encodeComponent(sessionId)}/${Uri.encodeComponent(segment.segmentId)}/transcript',
      body: {
        'original_text': segment.originalSourceText,
        'edited_text': segment.sourceText,
        'source_tokens': segment.sourceTokens
            .map((token) => token.toJson())
            .toList(),
      },
    );
    return LearningSegment.fromJson({...segment.toJson(), ...json});
  }

  Future<
    ({List<LearningSegment> segments, List<LearningLookupSnapshot> lookups})
  >
  getSession(String sessionId) async {
    final json = await _request(
      'GET',
      '/sessions/${Uri.encodeComponent(sessionId)}',
    );
    final segments = (json['segments'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (item) => LearningSegment.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
    final lookups = (json['lookups'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (item) =>
              LearningLookupSnapshot.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
    return (segments: segments, lookups: lookups);
  }

  Future<List<LearningStudyItem>> getStudyItems({String sessionId = ''}) async {
    final query = sessionId.trim().isEmpty
        ? ''
        : '?session_id=${Uri.encodeQueryComponent(sessionId)}';
    final json = await _request('GET', '/study-items$query');
    return (json['items'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (item) => LearningStudyItem.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<LearningStudyItemDetail> getStudyItem(String entryId) async {
    final json = await _request(
      'GET',
      '/study-items/${Uri.encodeComponent(entryId)}',
    );
    return LearningStudyItemDetail.fromJson(json);
  }

  Future<Map<String, dynamic>> recognizeImage({
    required String engine,
    required Uint8List imageBytes,
    required String mimeType,
    required String sourceLanguage,
  }) async {
    return _request(
      'POST',
      '/ocr',
      timeout: const Duration(seconds: 120),
      body: {
        'engine': engine,
        'image_base64': base64Encode(imageBytes),
        'mime_type': mimeType,
        'source_language': sourceLanguage,
      },
    );
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration? timeout,
  }) async {
    Object? lastError;
    for (final baseUrl in AppConfig.learningUrls) {
      try {
        final uri = Uri.parse('$baseUrl$path');
        final response = switch (method) {
          'GET' =>
            await _client
                .get(uri)
                .timeout(timeout ?? const Duration(seconds: 12)),
          'PUT' =>
            await _client
                .put(
                  uri,
                  headers: const {'content-type': 'application/json'},
                  body: jsonEncode(body),
                )
                .timeout(timeout ?? const Duration(seconds: 90)),
          _ =>
            await _client
                .post(
                  uri,
                  headers: const {'content-type': 'application/json'},
                  body: jsonEncode(body),
                )
                .timeout(timeout ?? const Duration(seconds: 90)),
        };
        if (response.statusCode < 200 || response.statusCode >= 300) {
          String detail = response.body;
          try {
            final errorBody = jsonDecode(response.body);
            if (errorBody is Map && errorBody['detail'] != null) {
              detail = errorBody['detail'].toString();
            }
          } catch (_) {
            // Keep raw body text when error response is not JSON.
          }
          throw StateError('HTTP ${response.statusCode}: $detail');
        }
        final decoded = jsonDecode(response.body);
        if (decoded is! Map) {
          throw const FormatException('Learning API returned invalid JSON');
        }
        return Map<String, dynamic>.from(decoded);
      } catch (error) {
        lastError = error;
      }
    }
    throw StateError(
      AppConfig.learningUrls.isEmpty
          ? 'Learning API URL is not configured'
          : 'Learning API request failed: $lastError',
    );
  }

  void close() => _client.close();
}
