import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/app_session.dart';
import 'user_profile.dart';

class ProfileProvider extends ChangeNotifier {
  UserProfile? _profile;
  bool _loading = true;

  UserProfile? get profile => _profile;
  bool get loading => _loading;

  String _key(String name) => 'u${signedInUserId}_$name';

  Future<void> bindSession() async {
    _profile = null;
    _loading = AppSession.userId != null;
    notifyListeners();
    if (AppSession.userId == null) {
      _loading = false;
      notifyListeners();
      return;
    }
    await load();
  }

  Future<void> load() async {
    if (AppSession.userId == null) return;
    final prefs = await SharedPreferences.getInstance();
    final sex = prefs.getString(_key('p_sex'));
    if (sex != null) {
      _profile = UserProfile(
        sex: Sex.values.byName(sex),
        age: prefs.getInt(_key('p_age')) ?? 30,
        heightCm: prefs.getDouble(_key('p_height')) ?? 170,
        activity: ActivityLevel.values
            .byName(prefs.getString(_key('p_activity')) ?? 'light'),
        preferences: _preferences(prefs.getString(_key('p_prefs'))),
      );
    }
    _loading = false;
    notifyListeners();
  }

  Set<FoodPreference> _preferences(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const {};
    final found = <FoodPreference>{};
    for (final part in raw.split(',')) {
      for (final pref in FoodPreference.values) {
        if (pref.name == part.trim()) found.add(pref);
      }
    }
    return found;
  }

  Future<void> save(UserProfile p) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key('p_sex'), p.sex.name);
    await prefs.setInt(_key('p_age'), p.age);
    await prefs.setDouble(_key('p_height'), p.heightCm);
    await prefs.setString(_key('p_activity'), p.activity.name);
    await prefs.setString(
      _key('p_prefs'),
      p.preferences.map((item) => item.name).join(','),
    );
    _profile = p;
    notifyListeners();
  }
}