import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/enums.dart';

/// Wird in `main.dart` mit der geladenen Instanz überschrieben.
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) =>
      throw UnimplementedError('sharedPrefsProvider muss überschrieben werden'),
);

@immutable
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.localeCode,
    this.sortMode = SortMode.modified,
    this.sortAscending = false,
  });

  final ThemeMode themeMode;

  /// `null` = Systemsprache.
  final String? localeCode;
  final SortMode sortMode;
  final bool sortAscending;

  Locale? get locale => localeCode == null ? null : Locale(localeCode!);

  AppSettings copyWith({
    ThemeMode? themeMode,
    String? Function()? localeCode,
    SortMode? sortMode,
    bool? sortAscending,
  }) => AppSettings(
    themeMode: themeMode ?? this.themeMode,
    localeCode: localeCode != null ? localeCode() : this.localeCode,
    sortMode: sortMode ?? this.sortMode,
    sortAscending: sortAscending ?? this.sortAscending,
  );
}

class SettingsNotifier extends Notifier<AppSettings> {
  SharedPreferences get _prefs => ref.read(sharedPrefsProvider);

  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPrefsProvider);
    return AppSettings(
      themeMode:
          ThemeMode.values[(prefs.getInt('themeMode') ?? 0).clamp(
            0,
            ThemeMode.values.length - 1,
          )],
      localeCode: prefs.getString('locale'),
      sortMode:
          SortMode.values[(prefs.getInt('sortMode') ?? 0).clamp(
            0,
            SortMode.values.length - 1,
          )],
      sortAscending: prefs.getBool('sortAscending') ?? false,
    );
  }

  void setThemeMode(ThemeMode mode) {
    _prefs.setInt('themeMode', mode.index);
    state = state.copyWith(themeMode: mode);
  }

  void setLocale(String? code) {
    if (code == null) {
      _prefs.remove('locale');
    } else {
      _prefs.setString('locale', code);
    }
    state = state.copyWith(localeCode: () => code);
  }

  void setSort(SortMode mode) {
    // Erneutes Tippen auf dieselbe Sortierung kehrt die Richtung um.
    final ascending = mode == state.sortMode
        ? !state.sortAscending
        : mode == SortMode.title;
    _prefs.setInt('sortMode', mode.index);
    _prefs.setBool('sortAscending', ascending);
    state = state.copyWith(sortMode: mode, sortAscending: ascending);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);
