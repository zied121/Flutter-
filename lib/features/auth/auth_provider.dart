import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_session.dart';
import 'auth_repository.dart';
import 'google_auth.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._repo, {GoogleAuth? google})
    : _google = google ?? GoogleAuth();

  static const _sessionKey = 'auth_user_id';

  final AuthRepository _repo;
  final GoogleAuth _google;
  AppUser? _user;
  bool _ready = false;

  AppUser? get user => _user;
  bool get ready => _ready;
  bool get isSignedIn => _user != null;

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getInt(_sessionKey);
    final user = id == null ? null : await _repo.findById(id);
    if (user == null) {
      await prefs.remove(_sessionKey);
      _user = null;
      AppSession.userId = null;
    } else {
      _user = user;
      AppSession.userId = user.id;
    }
    _ready = true;
    notifyListeners();
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final user = await _repo.signUp(
      name: name,
      email: email,
      password: password,
    );
    await _keep(user);
  }

  Future<void> signIn({required String email, required String password}) async {
    final user = await _repo.signIn(email: email, password: password);
    await _keep(user);
  }

  Future<void> resetPassword({
    required String email,
    required String password,
  }) async {
    final user = await _repo.resetPassword(email: email, password: password);
    await _keep(user);
  }

  Future<void> signInWithGoogle() async {
    final profile = await _google.signIn();
    if (profile == null) return;
    final user = await _repo.signInWithGoogle(
      googleId: profile.id,
      email: profile.email,
      name: profile.name,
    );
    await _keep(user);
  }

  Future<void> signOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    _user = null;
    AppSession.userId = null;
    await _google.signOut();
    notifyListeners();
  }

  Future<void> _keep(AppUser user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_sessionKey, user.id);
    _user = user;
    AppSession.userId = user.id;
    notifyListeners();
  }
}
