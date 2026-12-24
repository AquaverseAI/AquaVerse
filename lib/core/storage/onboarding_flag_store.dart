import 'package:shared_preferences/shared_preferences.dart';

/// Persistence store for onboarding flags and locale/role preferences.
class OnboardingFlagStore {
  static const String _keyHasOnboarded = 'has_onboarded';
  static const String _keySelectedLanguage = 'selected_language';
  static const String _keySelectedRole = 'selected_role';

  final SharedPreferences _prefs;

  OnboardingFlagStore(this._prefs);

  bool get hasOnboarded => _prefs.getBool(_keyHasOnboarded) ?? false;

  String get selectedLanguage => _prefs.getString(_keySelectedLanguage) ?? 'ta';

  String get selectedRole => _prefs.getString(_keySelectedRole) ?? 'farmer';

  Future<void> setHasOnboarded(bool value) async {
    await _prefs.setBool(_keyHasOnboarded, value);
  }

  Future<void> setSelectedLanguage(String languageCode) async {
    await _prefs.setString(_keySelectedLanguage, languageCode);
  }

  Future<void> setSelectedRole(String role) async {
    await _prefs.setString(_keySelectedRole, role);
  }
}
