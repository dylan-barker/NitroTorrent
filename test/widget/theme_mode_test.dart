import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/persistence/preferences_store.dart';
import 'package:nitro_torrent/features/settings/presentation/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';

Brightness _visibleBrightness(WidgetTester tester) {
  final context = tester.element(find.byType(Scaffold).first);
  return Theme.of(context).brightness;
}

Future<void> _openAppearanceSettings(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.settings_outlined));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text('Dark'),
    200,
    scrollable: find
        .descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('defaults to System and follows platform brightness', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await pumpNitroTorrentApp(
      tester,
      preferences: await createOnboardedPreferences(),
    );

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.system,
    );
    expect(_visibleBrightness(tester), Brightness.dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();

    expect(_visibleBrightness(tester), Brightness.light);
  });

  testWidgets('loads a persisted light theme on startup', (tester) async {
    final prefs = await createOnboardedPreferences(
      values: <String, Object>{PreferenceKeys.themeMode: 'light'},
    );
    await pumpNitroTorrentApp(tester, preferences: prefs);

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );
    expect(_visibleBrightness(tester), Brightness.light);
  });

  testWidgets('selecting Dark in Settings applies and persists the theme', (
    tester,
  ) async {
    final prefs = await createOnboardedPreferences();
    await pumpNitroTorrentApp(tester, preferences: prefs);

    await _openAppearanceSettings(tester);
    await tester.tap(find.text('Dark').last);
    await tester.pumpAndSettle();

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    expect(_visibleBrightness(tester), Brightness.dark);
    expect(prefs.getString(PreferenceKeys.themeMode), 'dark');

    final selector = tester.widget<SegmentedButton<ThemeMode>>(
      find.byType(SegmentedButton<ThemeMode>),
    );
    expect(selector.selected, <ThemeMode>{ThemeMode.dark});
  });

  testWidgets('selected mode survives an app restart', (tester) async {
    final prefs = await createOnboardedPreferences();
    await pumpNitroTorrentApp(tester, preferences: prefs);

    await _openAppearanceSettings(tester);
    await tester.tap(find.text('Light').last);
    await tester.pumpAndSettle();
    expect(prefs.getString(PreferenceKeys.themeMode), 'light');

    // Simulate a fresh launch reading the same local storage.
    final restartedPrefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpNitroTorrentApp(tester, preferences: restartedPrefs);

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );
    expect(_visibleBrightness(tester), Brightness.light);
  });
}
