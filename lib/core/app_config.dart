/// Clé OpenAI : ne pas la coller dans le dépôt.
/// flutter run --dart-define=OPENAI_API_KEY=ta_cle
/// flutter run --dart-define=OPENAI_MODEL=gpt-4.1-mini
class AppConfig {
  static const openaiApiKey = String.fromEnvironment(
    'OPENAI_API_KEY',
    defaultValue: '',
  );
  static const openaiModel = String.fromEnvironment(
    'OPENAI_MODEL',
    defaultValue: 'gpt-4.1-mini',
  );

  /// Web OAuth client ID from Google Cloud. Android also needs an Android
  /// client for package com.example.main_app and the debug SHA-1.
  static const googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '398876415878-tcp8anmiqvpd2datpfh7t47d4rgg4ipe.apps.googleusercontent.com',
  );

  static bool get hasOpenAiKey => openaiApiKey.trim().isNotEmpty;
  static bool get hasGoogleSignIn => googleServerClientId.trim().isNotEmpty;
}
