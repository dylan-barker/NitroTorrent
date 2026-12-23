import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/app/app_preferences_controller.dart';
import 'package:nitro_torrent/data/persistence/app_preferences.dart';
import 'package:nitro_torrent/data/persistence/preferences_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;

  Future<ProviderContainer> createContainer([
    Map<String, Object> values = const <String, Object>{},
  ]) async {
    SharedPreferences.setMockInitialValues(values);
    prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: <Override>[sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('starts with defaults when nothing is stored', () async {
    final container = await createContainer();

    expect(container.read(appPreferencesProvider), const AppPreferences());
    expect(container.read(themeModeProvider), ThemeMode.system);
  });

  test('loads all persisted preferences', () async {
    final container = await createContainer(<String, Object>{
      PreferenceKeys.themeMode: 'light',
      PreferenceKeys.downloadDirectory: '  /downloads/videos  ',
      PreferenceKeys.downloadLimitBps: 123456,
      PreferenceKeys.uploadLimitBps: 654321,
      PreferenceKeys.onboardingComplete: true,
    });

    final preferences = container.read(appPreferencesProvider);
    expect(preferences.themeMode, ThemeMode.light);
    expect(preferences.downloadDirectory, '/downloads/videos');
    expect(preferences.downloadLimitBps, 123456);
    expect(preferences.uploadLimitBps, 654321);
    expect(preferences.onboardingComplete, isTrue);
  });

  test('setThemeMode updates state and persists it', () async {
    final container = await createContainer();
    final controller = container.read(appPreferencesProvider.notifier);

    await controller.setThemeMode(ThemeMode.dark);

    expect(container.read(appPreferencesProvider).themeMode, ThemeMode.dark);
    expect(container.read(themeModeProvider), ThemeMode.dark);
    expect(prefs.getString(PreferenceKeys.themeMode), 'dark');
  });

  test('setDownloadDirectory trims and persists the path', () async {
    final container = await createContainer();
    final controller = container.read(appPreferencesProvider.notifier);

    await controller.setDownloadDirectory('  /tmp/torrents  ');

    expect(
      container.read(appPreferencesProvider).downloadDirectory,
      '/tmp/torrents',
    );
    expect(prefs.getString(PreferenceKeys.downloadDirectory), '/tmp/torrents');
  });

  test('setDownloadDirectory rejects empty paths', () async {
    final container = await createContainer();
    final controller = container.read(appPreferencesProvider.notifier);

    await expectLater(
      controller.setDownloadDirectory('   '),
      throwsArgumentError,
    );
    expect(container.read(appPreferencesProvider).downloadDirectory, isNull);
    expect(prefs.getString(PreferenceKeys.downloadDirectory), isNull);
  });

  test('setSpeedLimits persists both limits together', () async {
    final container = await createContainer();
    final controller = container.read(appPreferencesProvider.notifier);

    await controller.setSpeedLimits(
      downloadLimitBps: 1048576,
      uploadLimitBps: 0,
    );

    final preferences = container.read(appPreferencesProvider);
    expect(preferences.downloadLimitBps, 1048576);
    expect(preferences.uploadLimitBps, 0);
    expect(prefs.getInt(PreferenceKeys.downloadLimitBps), 1048576);
    expect(prefs.getInt(PreferenceKeys.uploadLimitBps), 0);
  });

  test('setSpeedLimits rejects negative limits', () async {
    final container = await createContainer();
    final controller = container.read(appPreferencesProvider.notifier);

    await expectLater(
      controller.setSpeedLimits(downloadLimitBps: -1, uploadLimitBps: 0),
      throwsArgumentError,
    );
    await expectLater(
      controller.setSpeedLimits(downloadLimitBps: 0, uploadLimitBps: -5),
      throwsArgumentError,
    );
    expect(container.read(appPreferencesProvider).downloadLimitBps, 0);
    expect(container.read(appPreferencesProvider).uploadLimitBps, 0);
  });

  test('completeOnboarding only flips the completion flag', () async {
    final container = await createContainer();
    final controller = container.read(appPreferencesProvider.notifier);

    await controller.setDownloadDirectory('/data');
    await controller.completeOnboarding();

    expect(container.read(appPreferencesProvider).onboardingComplete, isTrue);
    expect(prefs.getBool(PreferenceKeys.onboardingComplete), isTrue);
    expect(prefs.getString(PreferenceKeys.downloadDirectory), '/data');
  });
}
