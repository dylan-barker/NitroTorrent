import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_preferences.dart';

/// Keys for values stored in local preferences.
abstract final class PreferenceKeys {
  static const String themeMode = 'appearance.theme_mode';
  static const String downloadDirectory = 'downloads.directory';
  static const String downloadLimitBps = 'speed.download_limit_bps';
  static const String uploadLimitBps = 'speed.upload_limit_bps';
  static const String onboardingComplete = 'onboarding.complete';
  static const String torrentSession = 'torrents.session';
}

/// Typed access to persisted app preferences.
class PreferencesStore {
  const PreferencesStore(this._preferences);

  final SharedPreferences _preferences;

  AppPreferences readAll() {
    return AppPreferences(
      themeMode: readThemeMode(),
      downloadDirectory: readDownloadDirectory(),
      downloadLimitBps: readDownloadLimitBps(),
      uploadLimitBps: readUploadLimitBps(),
      onboardingComplete: readOnboardingComplete(),
    );
  }

  ThemeMode readThemeMode() {
    return switch (_preferences.getString(PreferenceKeys.themeMode)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> writeThemeMode(ThemeMode mode) {
    return _preferences.setString(PreferenceKeys.themeMode, switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
  }

  String? readDownloadDirectory() {
    final stored = _preferences.getString(PreferenceKeys.downloadDirectory);
    if (stored == null) return null;
    final trimmed = stored.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> writeDownloadDirectory(String path) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        path,
        'path',
        'Download directory cannot be empty.',
      );
    }
    return _preferences.setString(PreferenceKeys.downloadDirectory, trimmed);
  }

  int readDownloadLimitBps() => _readLimit(PreferenceKeys.downloadLimitBps);

  int readUploadLimitBps() => _readLimit(PreferenceKeys.uploadLimitBps);

  Future<void> writeDownloadLimitBps(int bytesPerSecond) {
    _requireValidLimit(bytesPerSecond, 'bytesPerSecond');
    return _preferences.setInt(PreferenceKeys.downloadLimitBps, bytesPerSecond);
  }

  Future<void> writeUploadLimitBps(int bytesPerSecond) {
    _requireValidLimit(bytesPerSecond, 'bytesPerSecond');
    return _preferences.setInt(PreferenceKeys.uploadLimitBps, bytesPerSecond);
  }

  bool readOnboardingComplete() {
    return _preferences.getBool(PreferenceKeys.onboardingComplete) ?? false;
  }

  Future<void> writeOnboardingComplete(bool completed) {
    return _preferences.setBool(PreferenceKeys.onboardingComplete, completed);
  }

  int _readLimit(String key) {
    final stored = _preferences.getInt(key);
    if (stored == null || stored < 0) return 0;
    return stored;
  }

  void _requireValidLimit(int bytesPerSecond, String name) {
    if (bytesPerSecond < 0) {
      throw ArgumentError.value(
        bytesPerSecond,
        name,
        'Must be zero or greater.',
      );
    }
  }
}

/// Overridden during app bootstrap (and in tests) with a real instance.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden before use.',
  );
});

final preferencesStoreProvider = Provider<PreferencesStore>((ref) {
  return PreferencesStore(ref.watch(sharedPreferencesProvider));
});
