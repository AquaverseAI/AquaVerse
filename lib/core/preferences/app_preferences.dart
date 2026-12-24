import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';
import '../providers/shared_preferences_provider.dart';

/// The language of the app and of spoken text: ta, en, te or hi.
class LanguageNotifier extends Notifier<String> {
  @override
  String build() => ref.watch(onboardingFlagsProvider).selectedLanguage;

  Future<void> set(String code) async {
    state = code;
    await ref.read(onboardingFlagsProvider).setSelectedLanguage(code);
  }
}

final languageProvider = NotifierProvider<LanguageNotifier, String>(LanguageNotifier.new);

/// Shown in their own script, so anyone can find theirs.
const languageNames = {'ta': 'தமிழ்', 'en': 'English', 'te': 'తెలుగు', 'hi': 'हिन्दी'};

class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() =>
      ThemeMode.values.asNameMap()[ref.watch(sharedPreferencesProvider).getString(_key)] ??
      ThemeMode.system;

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await ref.read(sharedPreferencesProvider).setString(_key, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);
