import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/persistence/app_preferences.dart';
import 'package:nitro_torrent/data/persistence/preferences_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<SharedPreferences> createPreferences([
    Map<String, Object> values = const <String, Object>{},
  ]) async {
    SharedPreferences.setMockInitialValues(values);
    return SharedPreferences.getInstance();
  }

  group('PreferencesStore theme mode', () {
    test('defaults to system when nothing is stored', () async {
      final prefs = await createPreferences();
      expect(PreferencesStore(prefs).readThemeMode(), ThemeMode.system);
    });

    test('reads stored values', () async {
      for (final (stored, expected) in <(String, ThemeMode)>[
        ('light', ThemeMode.light),
        ('dark', ThemeMode.dark),
        ('system', ThemeMode.system),
      ]) {
        final prefs = await createPreferences(<String, Object>{
          PreferenceKeys.themeMode: stored,
        });
        expect(PreferencesStore(prefs).readThemeMode(), expected);
      }
    });

    test('falls back to system for unknown values', () async {
      final prefs = await createPreferences(<String, Object>{
        PreferenceKeys.themeMode: 'sepia',
      });
      expect(PreferencesStore(prefs).readThemeMode(), ThemeMode.system);
    });

    test('writes and reads back every mode', () async {
      final prefs = await createPreferences();
      final store = PreferencesStore(prefs);

      for (final mode in ThemeMode.values) {
        await store.writeThemeMode(mode);
        expect(store.readThemeMode(), mode);
        expect(prefs.getString(PreferenceKeys.themeMode), mode.name);
      }
    });
  });

  group('PreferencesStore download directory', () {
    test('is null when absent, blank or whitespace-only', () async {
      for (final values in <Map<String, Object>>[
        <String, Object>{},
        <String, Object>{PreferenceKeys.downloadDirectory: ''},
        <String, Object>{PreferenceKeys.downloadDirectory: '   '},
      ]) {
        final prefs = await createPreferences(values);
        expect(PreferencesStore(prefs).readDownloadDirectory(), isNull);
      }
    });

    test('trims and persists paths', () async {
      final prefs = await createPreferences();
      final store = PreferencesStore(prefs);

      await store.writeDownloadDirectory('  /home/user/Downloads  ');

      expect(store.readDownloadDirectory(), '/home/user/Downloads');
      expect(
        prefs.getString(PreferenceKeys.downloadDirectory),
        '/home/user/Downloads',
      );
    });

    test('refuses empty paths', () async {
      final prefs = await createPreferences();
      final store = PreferencesStore(prefs);

      expect(() => store.writeDownloadDirectory('   '), throwsArgumentError);
      expect(store.readDownloadDirectory(), isNull);
    });
  });

  group('PreferencesStore speed limits', () {
    test('default to unlimited and ignore invalid stored values', () async {
      final prefs = await createPreferences(<String, Object>{
        PreferenceKeys.downloadLimitBps: -5,
        PreferenceKeys.uploadLimitBps: -1,
      });
      final store = PreferencesStore(prefs);

      expect(store.readDownloadLimitBps(), 0);
      expect(store.readUploadLimitBps(), 0);
    });

    test('persist and read back limits, including unlimited', () async {
      final prefs = await createPreferences();
      final store = PreferencesStore(prefs);

      await store.writeDownloadLimitBps(2048);
      await store.writeUploadLimitBps(0);
      await store.writeUploadLimitBps(512);

      expect(store.readDownloadLimitBps(), 2048);
      expect(store.readUploadLimitBps(), 512);
      expect(prefs.getInt(PreferenceKeys.downloadLimitBps), 2048);
      expect(prefs.getInt(PreferenceKeys.uploadLimitBps), 512);
    });

    test('refuse negative limits', () async {
      final prefs = await createPreferences();
      final store = PreferencesStore(prefs);

      expect(() => store.writeDownloadLimitBps(-1), throwsArgumentError);
      expect(() => store.writeUploadLimitBps(-1), throwsArgumentError);
      expect(store.readDownloadLimitBps(), 0);
      expect(store.readUploadLimitBps(), 0);
    });
  });

  group('PreferencesStore onboarding', () {
    test('defaults to incomplete', () async {
      final prefs = await createPreferences();
      expect(PreferencesStore(prefs).readOnboardingComplete(), isFalse);
    });

    test('persists completion and reads all values together', () async {
      final prefs = await createPreferences();
      final store = PreferencesStore(prefs);

      await store.writeThemeMode(ThemeMode.light);
      await store.writeDownloadDirectory('/downloads');
      await store.writeDownloadLimitBps(1024);
      await store.writeUploadLimitBps(2048);
      await store.writeOnboardingComplete(true);

      expect(
        store.readAll(),
        const AppPreferences(
          themeMode: ThemeMode.light,
          downloadDirectory: '/downloads',
          downloadLimitBps: 1024,
          uploadLimitBps: 2048,
          onboardingComplete: true,
        ),
      );
    });

    test('re-reading after a fresh instance uses the stored flag', () async {
      final prefs = await createPreferences(<String, Object>{
        PreferenceKeys.onboardingComplete: true,
      });
      expect(PreferencesStore(prefs).readOnboardingComplete(), isTrue);
    });
  });
}
