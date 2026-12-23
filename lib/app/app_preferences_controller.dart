import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/persistence/app_preferences.dart';
import '../data/persistence/preferences_store.dart';

/// Holds the locally persisted preferences and writes every change through.
class AppPreferencesController extends Notifier<AppPreferences> {
  @override
  AppPreferences build() {
    return ref.watch(preferencesStoreProvider).readAll();
  }

  PreferencesStore get _store => ref.read(preferencesStoreProvider);

  Future<void> setThemeMode(ThemeMode mode) async {
    if (state.themeMode == mode) return;
    state = state.copyWith(themeMode: mode);
    await _store.writeThemeMode(mode);
  }

  Future<void> setDownloadDirectory(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        path,
        'path',
        'Download directory cannot be empty.',
      );
    }
    if (state.downloadDirectory == trimmed) return;
    state = state.copyWith(downloadDirectory: trimmed);
    await _store.writeDownloadDirectory(trimmed);
  }

  /// Sets both global limits in bytes per second; 0 means unlimited.
  Future<void> setSpeedLimits({
    required int downloadLimitBps,
    required int uploadLimitBps,
  }) async {
    if (downloadLimitBps < 0 || uploadLimitBps < 0) {
      throw ArgumentError('Speed limits cannot be negative.');
    }
    if (state.downloadLimitBps == downloadLimitBps &&
        state.uploadLimitBps == uploadLimitBps) {
      return;
    }
    state = state.copyWith(
      downloadLimitBps: downloadLimitBps,
      uploadLimitBps: uploadLimitBps,
    );
    await _store.writeDownloadLimitBps(downloadLimitBps);
    await _store.writeUploadLimitBps(uploadLimitBps);
  }

  Future<void> completeOnboarding() async {
    if (state.onboardingComplete) return;
    state = state.copyWith(onboardingComplete: true);
    await _store.writeOnboardingComplete(true);
  }
}

final appPreferencesProvider =
    NotifierProvider<AppPreferencesController, AppPreferences>(
      AppPreferencesController.new,
    );

/// Convenience selector for `MaterialApp.themeMode`.
final themeModeProvider = Provider<ThemeMode>((ref) {
  return ref.watch(
    appPreferencesProvider.select((preferences) => preferences.themeMode),
  );
});
