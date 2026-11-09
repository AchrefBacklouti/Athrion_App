import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:main_build/config/app_environment.dart';

/// A non-200 reply from Gemini (after retries).
class GeminiHttpError implements Exception {
  const GeminiHttpError(this.statusCode);

  final int? statusCode;

  /// The key was rejected (400/401/403): waiting won't fix it.
  bool get keyRejected =>
      statusCode == 400 || statusCode == 401 || statusCode == 403;

  @override
  String toString() => 'Gemini request failed: HTTP $statusCode';
}

/// Minimal Gemini `generateContent` calls, shared by the chat, the
/// recovery check-in, the tip of the day and the exercise coach.
class GeminiClient {
  GeminiClient._();

  static const String _model = 'gemini-flash-latest';

  /// Sends one user [prompt] with a [system] instruction and returns the
  /// model's text, constrained to [responseSchema] (Gemini schema format).
  /// Retries up to 3 times on 503 (model overloaded) with back-off.
  static Future<String> generateJson({
    required String system,
    required String prompt,
    required Map<String, dynamic> responseSchema,
  }) {
    return generate(
      system: system,
      contents: [
        {
          'role': 'user',
          'parts': [
            {'text': prompt},
          ],
        },
      ],
      generationConfig: {
        'responseMimeType': 'application/json',
        'responseSchema': responseSchema,
      },
    );
  }

  /// Sends a conversation ([contents] in Gemini's role/parts form) with the
  /// [system] instruction and returns the reply text. Retries up to 3 times
  /// on 503 (model overloaded) with back-off; throws [GeminiHttpError] for
  /// any other failure.
  static Future<String> generate({
    required String system,
    required List<Map<String, dynamic>> contents,
    Map<String, dynamic>? generationConfig,
  }) async {
    final url = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/'
      '$_model:generateContent',
    );
    final body = jsonEncode({
      'system_instruction': {
        'parts': [
          {'text': system},
        ],
      },
      'contents': contents,
      if (generationConfig != null) 'generationConfig': generationConfig,
    });

    http.Response? last;
    for (var attempt = 0; attempt < 3; attempt++) {
      if (attempt > 0) await Future.delayed(Duration(seconds: attempt * 2));
      last = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'X-goog-api-key': AppEnvironment.require('GEMINI_API_KEY'),
            },
            body: body,
          )
          .timeout(const Duration(seconds: 30));
      if (last.statusCode == 200) return _replyText(last.body);
      if (last.statusCode != 503) break;
    }
    throw GeminiHttpError(last?.statusCode);
  }

  /// The text of the first candidate, leaving out any "thought" parts.
  static String _replyText(String body) {
    final json = jsonDecode(body) as Map<String, dynamic>;
    final parts = json['candidates'][0]['content']['parts'] as List;
    return parts
        .whereType<Map<String, dynamic>>()
        .where((p) => p['thought'] != true && p['text'] is String)
        .map((p) => p['text'] as String)
        .join();
  }
}
