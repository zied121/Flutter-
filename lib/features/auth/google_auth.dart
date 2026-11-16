import 'package:google_sign_in/google_sign_in.dart';

import '../../core/app_config.dart';
import 'auth_repository.dart';

class GoogleProfile {
  final String id;
  final String email;
  final String name;

  const GoogleProfile({
    required this.id,
    required this.email,
    required this.name,
  });
}

/// Google account picker. Returns null when the person cancels.
class GoogleAuth {
  static Future<void>? _ready;

  Future<GoogleProfile?> signIn() async {
    final serverClientId = AppConfig.googleServerClientId.trim();
    if (serverClientId.isEmpty) {
      throw const AuthException(
        'La connexion Google n\'est pas encore activée sur cette application.',
      );
    }
    try {
      _ready ??= GoogleSignIn.instance.initialize(
        serverClientId: serverClientId,
      );
      await _ready;
    } catch (_) {
      _ready = null;
      throw const AuthException('Impossible de préparer la connexion Google.');
    }
    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw const AuthException(
        'Google n\'est pas disponible sur cet appareil.',
      );
    }
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final email = account.email.trim();
      if (email.isEmpty) {
        throw const AuthException('Google n\'a pas fourni d\'e-mail.');
      }
      final name = (account.displayName ?? '').trim();
      return GoogleProfile(
        id: account.id,
        email: email,
        name: name.isEmpty ? email.split('@').first : name,
      );
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled ||
          error.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      if (error.code == GoogleSignInExceptionCode.clientConfigurationError ||
          error.code == GoogleSignInExceptionCode.providerConfigurationError) {
        throw const AuthException(
          'La connexion Google est mal configurée pour cette application.',
        );
      }
      throw const AuthException('La connexion Google a échoué.');
    }
  }

  Future<void> signOut() async {
    if (_ready == null) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}
