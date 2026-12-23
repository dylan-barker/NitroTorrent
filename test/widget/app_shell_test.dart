import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/features/settings/presentation/settings_screen.dart';

import '../helpers/test_app.dart';

void main() {
  group('App shell and navigation', () {
    testWidgets('compact layout opens Downloads with bottom navigation', (
      tester,
    ) async {
      await pumpNitroTorrentApp(
        tester,
        preferences: await createOnboardedPreferences(),
        surfaceSize: const Size(390, 844),
      );

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.widgetWithText(AppBar, 'NitroTorrent'), findsOneWidget);
      expect(find.text('No torrents yet'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Add torrent'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Add torrent opens the add-torrent sheet', (tester) async {
      await pumpNitroTorrentApp(
        tester,
        preferences: await createOnboardedPreferences(),
        surfaceSize: const Size(390, 844),
      );

      await tester.tap(find.text('Add torrent'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('add-torrent-magnet-field')), findsOneWidget);
      expect(find.byKey(const Key('add-torrent-cancel')), findsOneWidget);
    });

    testWidgets('compact navigation switches between Downloads and Settings', (
      tester,
    ) async {
      await pumpNitroTorrentApp(
        tester,
        preferences: await createOnboardedPreferences(),
        surfaceSize: const Size(390, 844),
      );

      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();

      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);
      expect(find.text('Speed limits'), findsOneWidget);

      final settingsScrollable = find
          .descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Appearance'),
        200,
        scrollable: settingsScrollable,
      );
      expect(find.text('Appearance'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Engine'),
        300,
        scrollable: settingsScrollable,
      );
      expect(find.text('Engine'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.download_outlined));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(AppBar, 'NitroTorrent'), findsOneWidget);
      expect(find.text('No torrents yet'), findsOneWidget);
    });

    testWidgets('medium layout uses a navigation rail', (tester) async {
      await pumpNitroTorrentApp(
        tester,
        preferences: await createOnboardedPreferences(),
        surfaceSize: const Size(900, 800),
      );

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Downloads'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.byIcon(Icons.settings_outlined),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('wide layout expands the rail into a sidebar', (tester) async {
      await pumpNitroTorrentApp(
        tester,
        preferences: await createOnboardedPreferences(),
        surfaceSize: const Size(1440, 900),
      );

      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.extended, isTrue);
      expect(find.text('NitroTorrent'), findsWidgets);
      expect(find.text('Downloads'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });
  });
}
