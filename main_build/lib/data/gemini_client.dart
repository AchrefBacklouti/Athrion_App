import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:main_build/config/app_environment.dart';

/// Minimal Gemini `generateContent` call with structured JSON output.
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
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': prompt},
          ],
        },
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'responseSchema': responseSchema,
      },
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
      if (last.statusCode == 200) {
        final json = jsonDecode(last.body) as Map<String, dynamic>;
        final parts = json['candidates'][0]['content']['parts'] as List;
        return parts[0]['text'] as String;
      }
      if (last.statusCode != 503) break;
    }
    throw Exception('Gemini request failed: HTTP ${last?.statusCode}');
  }
}
