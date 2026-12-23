import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:melon_libtorrent/melon_libtorrent.dart';
import 'package:nitro_torrent/data/persistence/preferences_store.dart';
import 'package:nitro_torrent/data/torrent_engine/engine_probe.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';
import 'package:nitro_torrent/features/settings/presentation/settings_screen.dart';
import 'package:nitro_torrent/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final end = DateTime.now().add(timeout);
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(end)) {
      fail('Timed out waiting for $finder');
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
}

Future<void> _tapOnboardingPrimary(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('onboarding-primary')));
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'real app completes onboarding, initializes the engine and persists setup',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      await app.main();
      await _pumpUntilFound(tester, find.text('Welcome to NitroTorrent'));

      // First launch opens onboarding, not the main app.
      expect(find.text('Step 1 of 5'), findsOneWidget);
      expect(find.text('No torrents yet'), findsNothing);
      expect(prefs.getBool(PreferenceKeys.onboardingComplete), isNull);

      await _tapOnboardingPrimary(tester);
      await _pumpUntilFound(tester, find.text('Choose your download folder'));
      await _pumpUntilFound(tester, find.text('Selected folder'));
      expect(prefs.getString(PreferenceKeys.downloadDirectory), isNull);

      // Continuing checks write access and persists the folder.
      await _tapOnboardingPrimary(tester);
      await _pumpUntilFound(tester, find.text('Set speed limits'));
      final selectedDirectory =
          prefs.getString(PreferenceKeys.downloadDirectory) ?? '';
      expect(selectedDirectory, isNotEmpty);
      expect(prefs.getBool(PreferenceKeys.onboardingComplete), isNull);

      // Set both limits to non-default values.
      final downloadSwitch = find.byKey(
        const Key('onboarding-download-limit-switch'),
      );
      await tester.ensureVisible(downloadSwitch);
      await tester.tap(downloadSwitch);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('onboarding-download-limit-field')),
        '2.5',
      );

      final uploadSwitch = find.byKey(
        const Key('onboarding-upload-limit-switch'),
      );
      await tester.ensureVisible(uploadSwitch);
      await tester.tap(uploadSwitch);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('onboarding-upload-limit-field')),
        '1',
      );

      await _tapOnboardingPrimary(tester);
      await _pumpUntilFound(tester, find.text('Choose how NitroTorrent looks'));
      expect(
        prefs.getInt(PreferenceKeys.downloadLimitBps),
        (2.5 * 1024 * 1024).round(),
      );
      expect(prefs.getInt(PreferenceKeys.uploadLimitBps), 1024 * 1024);
      expect(prefs.getBool(PreferenceKeys.onboardingComplete), isNull);

      // Choose Dark, persist it on Continue, then review still gates Finish.
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      await _tapOnboardingPrimary(tester);
      await _pumpUntilFound(tester, find.text('Review your setup'));
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );
      expect(prefs.getString(PreferenceKeys.themeMode), 'dark');
      expect(prefs.getBool(PreferenceKeys.onboardingComplete), isNull);
      expect(find.text(selectedDirectory), findsOneWidget);
      expect(find.text('2.5 MB/s'), findsOneWidget);
      expect(find.text('1 MB/s'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);

      await tester.tap(find.byKey(const Key('onboarding-primary')));
      await _pumpUntilFound(tester, find.text('No torrents yet'));
      expect(prefs.getBool(PreferenceKeys.onboardingComplete), isTrue);

      // Settings stays editable and reloads onboarding choices.
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await _pumpUntilFound(tester, find.byType(SettingsScreen));
      expect(find.text(selectedDirectory), findsOneWidget);

      final settingsScrollable = find
          .descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first;

      final downloadField = find.byKey(
        const Key('settings-download-limit-field'),
      );
      await tester.scrollUntilVisible(
        downloadField,
        200,
        scrollable: settingsScrollable,
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextFormField>(downloadField).controller?.text,
        '2.5',
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const Key('settings-upload-limit-field')),
            )
            .controller
            ?.text,
        '1',
      );

      await tester.scrollUntilVisible(
        find.byType(SegmentedButton<ThemeMode>),
        200,
        scrollable: settingsScrollable,
      );
      await tester.pumpAndSettle();
      final selector = tester.widget<SegmentedButton<ThemeMode>>(
        find.byType(SegmentedButton<ThemeMode>),
      );
      expect(selector.selected, <ThemeMode>{ThemeMode.dark});

      // Appearance remains editable after onboarding.
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(prefs.getString(PreferenceKeys.themeMode), 'light');
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.light,
      );
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(prefs.getString(PreferenceKeys.themeMode), 'dark');

      // The real engine probe initializes through melon_libtorrent and the
      // Settings diagnostics show the result.
      await tester.scrollUntilVisible(
        find.text('Engine'),
        300,
        scrollable: settingsScrollable,
      );
      await tester.pumpAndSettle();
      await _pumpUntilFound(tester, find.text('Engine initialized'));
      expect(find.textContaining('libtorrent 2.1'), findsOneWidget);

      // The app adapter owns the real session and exposes mapped state.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      );
      final engine = container.read(torrentEngineProvider);
      expect(engine.isInitialized, isTrue);
      final session = await engine.initialize(
        TorrentEngineConfig(downloadDirectory: selectedDirectory),
      );
      expect(session.libraryVersion, isNotEmpty);
      expect(session.downloadDirectory, selectedDirectory);
      expect(engine.currentTorrents, isEmpty);
      final firstUpdate = await engine.snapshots.first.timeout(
        const Duration(seconds: 5),
      );
      expect(firstUpdate, isEmpty);

      // The probe API reports the verified capability groups.
      final capabilities = await container.read(engineProbeProvider).probe();
      expect(isEnginePlatformSupported, isTrue);
      expect(capabilities.error, isNull, reason: capabilities.error ?? '');
      expect(capabilities.initialized, isTrue);
      expect(capabilities.libraryVersion, isNotNull);
      expect(capabilities.libraryVersion, isNotEmpty);
      expect(capabilities.supportedFeatures, isNotEmpty);
      expect(capabilities.unsupportedFeatures, isNotEmpty);
      debugPrint('Engine probe: ${capabilities.summary}');

      await tester.tap(find.byIcon(Icons.download_outlined));
      await tester.pumpAndSettle();
      expect(find.text('No torrents yet'), findsOneWidget);

      // Leave local preferences tidy for the next launch, and shut the
      // session down gracefully (this keeps downloaded files; none exist).
      for (final key in <String>[
        PreferenceKeys.themeMode,
        PreferenceKeys.downloadDirectory,
        PreferenceKeys.downloadLimitBps,
        PreferenceKeys.uploadLimitBps,
        PreferenceKeys.onboardingComplete,
      ]) {
        await prefs.remove(key);
      }
      await engine.shutdown();
      expect(MelonLibtorrent.isInitialized, isFalse);
    },
  );
}
