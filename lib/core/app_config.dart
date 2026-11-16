/// Clé Gemini : https://aistudio.google.com/apikey
/// Soit elle est collée ici, soit tu lances :
/// flutter run --dart-define=GEMINI_API_KEY=ta_cle
/// flutter run --dart-define=GEMINI_MODEL=gemini-flash-latest
class AppConfig {
  static const geminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: '',
  );
  static const geminiModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-flash-latest',
  );

  /// Web OAuth client ID from Google Cloud. Android also needs an Android
  /// client for package com.example.main_app and the debug SHA-1.
  static const googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '398876415878-tcp8anmiqvpd2datpfh7t47d4rgg4ipe.apps.googleusercontent.com',
  );

  static bool get hasGeminiKey => geminiApiKey.trim().isNotEmpty;
  static bool get hasGoogleSignIn => googleServerClientId.trim().isNotEmpty;
}
