import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/persistence/preferences_store.dart';
import 'package:nitro_torrent/data/platform/directory_service.dart';
import 'package:nitro_torrent/features/settings/presentation/settings_screen.dart';

import '../helpers/fake_torrent_engine.dart';
import '../helpers/test_app.dart';

const Size _wideSurface = Size(1200, 2000);

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationRail),
      matching: find.byIcon(Icons.settings_outlined),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('download folder can be changed in Settings after validation', (
    tester,
  ) async {
    const newFolder = '/home/tester/Movies/Torrents';
    final prefs = await createOnboardedPreferences();
    final service = FakeDirectoryService(
      pickWith: (initialDirectory) async {
        expect(initialDirectory, defaultTestDirectory);
        return newFolder;
      },
    );
    await pumpNitroTorrentApp(
      tester,
      preferences: prefs,
      directoryService: service,
      surfaceSize: _wideSurface,
    );
    await _openSettings(tester);

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('Downloads'), findsWidgets);
    expect(find.text(defaultTestDirectory), findsOneWidget);

    await tester.tap(find.byKey(const Key('download-directory-choose')));
    await tester.pumpAndSettle();

    expect(prefs.getString(PreferenceKeys.downloadDirectory), newFolder);
    expect(find.text(newFolder), findsOneWidget);
    expect(find.text('Download folder saved.'), findsOneWidget);
  });

  testWidgets('Settings rejects a folder without write permission', (
    tester,
  ) async {
    const deniedPath = '/protected/system';
    final prefs = await createOnboardedPreferences();
    final service = FakeDirectoryService(
      validateWith: (path) => path == deniedPath
          ? const DirectoryValidation.invalid(
              DirectoryProblem.permissionDenied,
              'Write access is required to save downloads there.',
            )
          : const DirectoryValidation.valid(),
      pickWith: (initialDirectory) async => deniedPath,
    );
    await pumpNitroTorrentApp(
      tester,
      preferences: prefs,
      directoryService: service,
      surfaceSize: _wideSurface,
    );
    await _openSettings(tester);

    await tester.tap(find.byKey(const Key('download-directory-choose')));
    await tester.pumpAndSettle();

    expect(
      find.text('Write access is required to save downloads there.'),
      findsOneWidget,
    );
    expect(
      prefs.getString(PreferenceKeys.downloadDirectory),
      defaultTestDirectory,
    );
    expect(find.text(defaultTestDirectory), findsOneWidget);
  });

  testWidgets('speed limits validate, save, and reload into the form', (
    tester,
  ) async {
    final prefs = await createOnboardedPreferences();
    final engine = FakeTorrentEngine();
    await pumpNitroTorrentApp(
      tester,
      preferences: prefs,
      engine: engine,
      surfaceSize: _wideSurface,
    );
    await _openSettings(tester);

    // Defaults are unlimited.
    expect(
      find.text('Unlimited — no cap on transfer speed.'),
      findsNWidgets(2),
    );

    await tester.tap(find.byKey(const Key('settings-download-limit-switch')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('settings-download-limit-field')),
      '3.5',
    );
    await tester.tap(find.byKey(const Key('settings-upload-limit-switch')));
    await tester.pumpAndSettle();
    final uploadField = find.byKey(const Key('settings-upload-limit-field'));
    await tester.enterText(uploadField, '0');

    await tester.tap(find.byKey(const Key('settings-save-limits')));
    await tester.pumpAndSettle();

    // Invalid input is rejected and nothing is persisted.
    expect(find.text('Enter a number greater than 0.'), findsOneWidget);
    expect(prefs.getInt(PreferenceKeys.downloadLimitBps), isNull);
    expect(prefs.getInt(PreferenceKeys.uploadLimitBps), isNull);

    await tester.enterText(uploadField, '0.5');
    await tester.tap(find.byKey(const Key('settings-save-limits')));
    await tester.pumpAndSettle();

    final downloadBps = (3.5 * 1024 * 1024).round();
    const uploadBps = 512 * 1024;
    expect(prefs.getInt(PreferenceKeys.downloadLimitBps), downloadBps);
    expect(prefs.getInt(PreferenceKeys.uploadLimitBps), uploadBps);
    expect(engine.speedLimitCalls, hasLength(1));
    expect(engine.speedLimitCalls.single.downloadLimitBps, downloadBps);
    expect(engine.speedLimitCalls.single.uploadLimitBps, uploadBps);
    expect(find.text('Speed limits saved.'), findsOneWidget);

    // The save button disables again once there are no pending changes.
    final saveButton = tester.widget<FilledButton>(
      find.descendant(
        of: find.byKey(const Key('settings-save-limits')),
        matching: find.byType(FilledButton),
      ),
    );
    expect(saveButton.onPressed, isNull);
  });

  testWidgets('changing a speed limit back to unlimited persists zero', (
    tester,
  ) async {
    final prefs = await createOnboardedPreferences(
      values: <String, Object>{
        PreferenceKeys.downloadLimitBps: 2 * 1024 * 1024,
        PreferenceKeys.uploadLimitBps: 1024 * 1024,
      },
    );
    await pumpNitroTorrentApp(
      tester,
      preferences: prefs,
      surfaceSize: _wideSurface,
    );
    await _openSettings(tester);

    final downloadField = find.byKey(
      const Key('settings-download-limit-field'),
    );
    expect(tester.widget<TextFormField>(downloadField).controller?.text, '2');

    await tester.tap(find.byKey(const Key('settings-download-limit-switch')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-save-limits')));
    await tester.pumpAndSettle();

    expect(prefs.getInt(PreferenceKeys.downloadLimitBps), 0);
    expect(prefs.getInt(PreferenceKeys.uploadLimitBps), 1024 * 1024);
    expect(find.text('Unlimited — no cap on transfer speed.'), findsOneWidget);
  });
}
