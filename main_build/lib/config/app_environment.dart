import 'package:flutter/services.dart';

class AppEnvironment {
  static final Map<String, String> _values = {};

  static Future<void> load() async {
    _values.clear();

    final contents = await rootBundle.loadString('.env');
    for (final rawLine in contents.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;

      final separator = line.indexOf('=');
      if (separator <= 0) continue;

      final key = line.substring(0, separator).trim();
      var value = line.substring(separator + 1).trim();
      if (value.length >= 2 &&
          ((value.startsWith('"') && value.endsWith('"')) ||
              (value.startsWith("'") && value.endsWith("'")))) {
        value = value.substring(1, value.length - 1);
      }
      _values[key] = value;
    }
  }

  static String require(String key) {
    final value = _values[key]?.trim();
    if (value == null || value.isEmpty) {
      throw StateError(
        'Missing $key in main_build/.env. Copy .env.example to .env and set it.',
      );
    }
    return value;
  }
}
