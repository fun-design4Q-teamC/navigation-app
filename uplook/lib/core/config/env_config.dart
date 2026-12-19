import 'package:flutter_dotenv/flutter_dotenv.dart';

/// `.env` から API キーを読む。値の直書きはしない。
abstract final class EnvConfig {
  static String get googleMapsApiKey => _read('GOOGLE_MAPS_API_KEY');

  static String get geminiApiKey => _read('GEMINI_API_KEY');

  static String _read(String key) {
    if (!dotenv.isInitialized) {
      return '';
    }
    final value = dotenv.env[key]?.trim() ?? '';
    if (value.isEmpty || value.startsWith('your_')) {
      return '';
    }
    return value;
  }
}
