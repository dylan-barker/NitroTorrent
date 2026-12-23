import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/persistence/preferences_store.dart';
import 'package:nitro_torrent/data/platform/directory_service.dart';
import 'package:nitro_torrent/features/downloads/presentation/downloads_screen.dart';
import 'package:nitro_torrent/features/onboarding/presentation/onboarding_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';

Future<void> _tapContinue(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('onboarding-primary')));
  await tester.pumpAndSettle();
}

Future<void> _goToSpeedStep(WidgetTester tester) async {
  await _tapContinue(tester); // Welcome -> Location
  await _tapContinue(tester); // Location -> Speed
}

void main() {
  testWidgets(
    'first launch walks through onboarding and finishes to Downloads',
    (tester) async {
      final prefs = await createTestPreferences();
      final directories = FakeDirectoryService();
      await pumpNitroTorrentApp(
        tester,
        preferences: prefs,
        directoryService: directories,
      );

      // Step 1: Welcome. Nothing is complete yet.
      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.byType(DownloadsScreen), findsNothing);
      expect(find.text('Welcome to NitroTorrent'), findsOneWidget);
      expect(find.text('Step 1 of 5'), findsOneWidget);
      expect(prefs.getBool(PreferenceKeys.onboardingComplete), isNull);

      await _tapContinue(tester);

      // Step 2: the default Downloads folder is suggested after checking access.
      expect(find.text('Choose your download folder'), findsOneWidget);
      expect(find.text('Step 2 of 5'), findsOneWidget);
      expect(find.text(defaultTestDirectory), findsOneWidget);
      expect(directories.validatedPaths, isEmpty);
      expect(prefs.getString(PreferenceKeys.downloadDirectory), isNull);

      // Continuing persists the folder before moving on.
      await _tapContinue(tester);
      expect(directories.validatedPaths, <String>[defaultTestDirectory]);
      expect(
        prefs.getString(PreferenceKeys.downloadDirectory),
        defaultTestDirectory,
      );
      expect(prefs.getBool(PreferenceKeys.onboardingComplete), isNull);

      // Step 3: speed limits, unlimited by default.
      expect(find.text('Set speed limits'), findsOneWidget);
      expect(
        find.text('Unlimited — no cap on transfer speed.'),
        findsNWidgets(2),
      );

      await tester.tap(
        find.byKey(const Key('onboarding-download-limit-switch')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('onboarding-download-limit-field')),
        '2.5',
      );
      await tester.tap(find.byKey(const Key('onboarding-upload-limit-switch')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('onboarding-upload-limit-field')),
        '1',
      );
      await _tapContinue(tester);
      expect(
        prefs.getInt(PreferenceKeys.downloadLimitBps),
        (2.5 * 1024 * 1024).round(),
      );
      expect(prefs.getInt(PreferenceKeys.uploadLimitBps), 1024 * 1024);
      expect(prefs.getBool(PreferenceKeys.onboardingComplete), isNull);

      // Step 4: appearance.
      expect(find.text('Choose how NitroTorrent looks'), findsOneWidget);
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      await _tapContinue(tester);
      expect(prefs.getString(PreferenceKeys.themeMode), 'dark');
      expect(prefs.getBool(PreferenceKeys.onboardingComplete), isNull);

      // Step 5: review shows the choices, still not complete until Finish.
      expect(find.text('Review your setup'), findsOneWidget);
      expect(find.text(defaultTestDirectory), findsOneWidget);
      expect(find.text('2.5 MB/s'), findsOneWidget);
      expect(find.text('1 MB/s'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
      expect(find.text('Finish'), findsOneWidget);
      expect(prefs.getBool(PreferenceKeys.onboardingComplete), isNull);

      await tester.tap(find.byKey(const Key('onboarding-primary')));
      await tester.pumpAndSettle();

      expect(find.byType(DownloadsScreen), findsOneWidget);
      expect(find.text('No torrents yet'), findsOneWidget);
      expect(prefs.getBool(PreferenceKeys.onboardingComplete), isTrue);
    },
  );

  testWidgets('completed onboarding survives a restart and opens Downloads', (
    tester,
  ) async {
    final prefs = await createTestPreferences();
    await pumpNitroTorrentApp(tester, preferences: prefs);

    await _tapContinue(tester); // Welcome
    await _tapContinue(tester); // Location
    await _tapContinue(tester); // Speed (unlimited defaults)
    await _tapContinue(tester); // Appearance (System default)

    expect(find.text('Step 5 of 5'), findsOneWidget);
    expect(find.text('Unlimited'), findsNWidgets(2));
    expect(find.text('System'), findsOneWidget);

    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();
    expect(find.byType(DownloadsScreen), findsOneWidget);

    // Fresh launch with the same persisted storage skips onboarding.
    final restartedPrefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpNitroTorrentApp(tester, preferences: restartedPrefs);

    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.byType(DownloadsScreen), findsOneWidget);
    expect(
      restartedPrefs.getString(PreferenceKeys.downloadDirectory),
      defaultTestDirectory,
    );
  });

  testWidgets('cannot leave the location step without a usable folder', (
    tester,
  ) async {
    final prefs = await createTestPreferences();
    final directories = FakeDirectoryService(
      suggestedDefault: null,
      validateWith: (path) => const DirectoryValidation.invalid(
        DirectoryProblem.missing,
        'No download folder is set. Choose a folder to continue.',
      ),
    );
    await pumpNitroTorrentApp(
      tester,
      preferences: prefs,
      directoryService: directories,
    );

    await _tapContinue(tester);
    expect(find.text('No folder selected'), findsOneWidget);

    await _tapContinue(tester);
    expect(find.text('Choose your download folder'), findsOneWidget);
    expect(
      find.text('Choose a folder for your downloads before continuing.'),
      findsOneWidget,
    );
    expect(prefs.getString(PreferenceKeys.downloadDirectory), isNull);
    expect(prefs.getBool(PreferenceKeys.onboardingComplete), isNull);
  });

  testWidgets(
    'permission denial explains the problem and allows a replacement',
    (tester) async {
      const protectedPath = '/protected/system';
      const allowedPath = '/home/tester/Allowed';
      final prefs = await createTestPreferences();
      final directories = FakeDirectoryService(
        suggestedDefault: protectedPath,
        validateWith: (path) {
          if (path == allowedPath) return const DirectoryValidation.valid();
          return const DirectoryValidation.invalid(
            DirectoryProblem.permissionDenied,
            'NitroTorrent doesn’t have permission to write to that folder. '
            'Choose a folder you can save files in.',
          );
        },
        pickWith: (initialDirectory) async => allowedPath,
      );
      await pumpNitroTorrentApp(
        tester,
        preferences: prefs,
        directoryService: directories,
      );

      await _tapContinue(tester); // Welcome -> Location
      expect(find.text(protectedPath), findsOneWidget);
      expect(find.textContaining('doesn’t have permission'), findsNothing);

      await _tapContinue(tester);
      expect(find.text('Choose your download folder'), findsOneWidget);
      expect(find.textContaining('doesn’t have permission'), findsOneWidget);
      expect(prefs.getString(PreferenceKeys.downloadDirectory), isNull);

      await tester.tap(find.byKey(const Key('download-directory-choose')));
      await tester.pumpAndSettle();

      expect(directories.pickCalls, 1);
      expect(directories.pickInitialDirectories.single, protectedPath);
      expect(find.text(allowedPath), findsOneWidget);
      expect(find.textContaining('doesn’t have permission'), findsNothing);

      await _tapContinue(tester);
      expect(find.text('Set speed limits'), findsOneWidget);
      expect(prefs.getString(PreferenceKeys.downloadDirectory), allowedPath);
    },
  );

  testWidgets(
    'picker and validation failures are shown inline and recoverable',
    (tester) async {
      var failPicker = true;
      const fallbackPath = '/home/tester/Fallback';
      final directories = FakeDirectoryService(
        pickWith: (initialDirectory) async {
          if (failPicker) throw StateError('dialog could not open');
          return fallbackPath;
        },
      );
      await pumpNitroTorrentApp(tester, directoryService: directories);

      await _tapContinue(tester);
      await tester.tap(find.byKey(const Key('download-directory-choose')));
      await tester.pumpAndSettle();

      expect(
        find.text('NitroTorrent couldn’t open the folder picker. Try again.'),
        findsOneWidget,
      );
      expect(find.text(defaultTestDirectory), findsOneWidget);

      failPicker = false;
      await tester.tap(find.byKey(const Key('download-directory-choose')));
      await tester.pumpAndSettle();

      expect(find.text(fallbackPath), findsOneWidget);
      expect(
        find.textContaining('couldn’t open the folder picker'),
        findsNothing,
      );
    },
  );

  testWidgets('invalid speed limits block Continue until fixed', (
    tester,
  ) async {
    final prefs = await createTestPreferences();
    await pumpNitroTorrentApp(tester, preferences: prefs);

    await _goToSpeedStep(tester);
    expect(find.text('Set speed limits'), findsOneWidget);

    await tester.tap(find.byKey(const Key('onboarding-download-limit-switch')));
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('onboarding-download-limit-field'));

    await tester.enterText(field, '');
    await _tapContinue(tester);
    expect(find.text('Set speed limits'), findsOneWidget);
    expect(
      find.text('Enter a speed limit, or turn on Unlimited.'),
      findsOneWidget,
    );

    await tester.enterText(field, '0');
    await _tapContinue(tester);
    expect(find.text('Set speed limits'), findsOneWidget);
    expect(find.text('Enter a number greater than 0.'), findsOneWidget);

    await tester.enterText(field, '5');
    await _tapContinue(tester);
    expect(find.text('Choose how NitroTorrent looks'), findsOneWidget);
    expect(prefs.getInt(PreferenceKeys.downloadLimitBps), 5 * 1024 * 1024);
    expect(prefs.getInt(PreferenceKeys.uploadLimitBps), 0);
    expect(prefs.getBool(PreferenceKeys.onboardingComplete), isNull);
  });

  testWidgets('completed earlier steps are restored when onboarding resumes', (
    tester,
  ) async {
    const savedPath = '/home/tester/Partial';
    final prefs = await createTestPreferences(<String, Object>{
      PreferenceKeys.downloadDirectory: savedPath,
      PreferenceKeys.downloadLimitBps: 3 * 1024 * 1024,
      PreferenceKeys.uploadLimitBps: 0,
      PreferenceKeys.themeMode: 'light',
    });
    final directories = FakeDirectoryService();
    await pumpNitroTorrentApp(
      tester,
      preferences: prefs,
      directoryService: directories,
    );

    // Welcome is still first, but saved values replace lookups/defaults.
    expect(find.text('Step 1 of 5'), findsOneWidget);
    await _tapContinue(tester);

    expect(find.text(savedPath), findsOneWidget);
    expect(directories.suggestCalls, 0);

    await _tapContinue(tester);
    expect(find.text('Set speed limits'), findsOneWidget);
    final downloadField = tester.widget<TextFormField>(
      find.byKey(const Key('onboarding-download-limit-field')),
    );
    expect(downloadField.controller?.text, '3');
    expect(find.text('Unlimited — no cap on transfer speed.'), findsOneWidget);

    await _tapContinue(tester);
    expect(find.text('Choose how NitroTorrent looks'), findsOneWidget);
    final selector = tester.widget<SegmentedButton<ThemeMode>>(
      find.byType(SegmentedButton<ThemeMode>),
    );
    expect(selector.selected, <ThemeMode>{ThemeMode.light});

    await _tapContinue(tester);
    expect(find.text('Review your setup'), findsOneWidget);
    expect(find.text(savedPath), findsOneWidget);
    expect(find.text('3 MB/s'), findsOneWidget);
    expect(find.text('Unlimited'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
  });

  testWidgets('Back navigation keeps earlier choices intact', (tester) async {
    final prefs = await createTestPreferences();
    await pumpNitroTorrentApp(tester, preferences: prefs);

    await _tapContinue(tester); // Welcome -> Location
    await _tapContinue(tester); // Location -> Speed
    await tester.tap(find.byKey(const Key('onboarding-download-limit-switch')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('onboarding-download-limit-field')),
      '4',
    );

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Choose your download folder'), findsOneWidget);
    expect(find.text(defaultTestDirectory), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to NitroTorrent'), findsOneWidget);

    await _tapContinue(tester);
    expect(find.text(defaultTestDirectory), findsOneWidget);
    await _tapContinue(tester);
    expect(find.text('Set speed limits'), findsOneWidget);
    final field = tester.widget<TextFormField>(
      find.byKey(const Key('onboarding-download-limit-field')),
    );
    expect(field.controller?.text, '4');
    expect(find.text('Unlimited — no cap on transfer speed.'), findsOneWidget);
  });
}
