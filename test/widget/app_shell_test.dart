import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';
import 'package:nitro_torrent/features/settings/presentation/settings_screen.dart';
import 'package:nitro_torrent/features/shell/presentation/widgets/app_sidebar.dart';

import '../helpers/fake_torrent_engine.dart';
import '../helpers/test_app.dart';

Future<void> _sendDropCall(
  WidgetTester tester,
  String method,
  Object? arguments,
) async {
  final message = const StandardMethodCodec().encodeMethodCall(
    MethodCall(method, arguments),
  );
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage('desktop_drop', message, (_) {});
  await tester.pump();
}

Future<void> _dropPaths(WidgetTester tester, List<String> paths) async {
  final dpr = tester.view.devicePixelRatio;
  await _sendDropCall(tester, 'entered', <double>[100 * dpr, 100 * dpr]);
  await _sendDropCall(tester, 'performOperation', paths);
}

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
      expect(find.byType(AppSidebar), findsNothing);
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

    testWidgets('medium layout uses a desktop sidebar', (tester) async {
      await pumpNitroTorrentApp(
        tester,
        preferences: await createOnboardedPreferences(),
        surfaceSize: const Size(900, 800),
      );

      expect(find.byType(AppSidebar), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Downloads'), findsWidgets);
      expect(find.text('Settings'), findsOneWidget);

      await tester.tap(find.byKey(const Key('sidebar-nav-settings')));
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

      final sidebar = tester.widget<AppSidebar>(find.byType(AppSidebar));
      expect(sidebar.expanded, isTrue);
      expect(
        tester.getSize(find.byKey(const Key('sidebar-nav-downloads'))).height,
        greaterThanOrEqualTo(64),
      );
      expect(find.text('NitroTorrent'), findsWidgets);
      expect(find.text('Downloads'), findsWidgets);
      expect(find.text('Settings'), findsOneWidget);
    });
  });

  group('Drag and drop', () {
    testWidgets('shows a drop overlay while dragging over the window', (
      tester,
    ) async {
      await pumpNitroTorrentApp(
        tester,
        preferences: await createOnboardedPreferences(),
        surfaceSize: const Size(800, 900),
      );
      final dpr = tester.view.devicePixelRatio;

      await _sendDropCall(tester, 'entered', <double>[100 * dpr, 100 * dpr]);
      expect(find.byKey(const Key('torrent-drop-overlay')), findsOneWidget);
      expect(find.text('Drop .torrent files to add'), findsOneWidget);

      await _sendDropCall(tester, 'exited', null);
      expect(find.byKey(const Key('torrent-drop-overlay')), findsNothing);
    });

    testWidgets(
      'dropping a .torrent file from Settings adds and opens Downloads',
      (tester) async {
        final engine = FakeTorrentEngine()
          ..files = <TorrentFile>[
            const TorrentFile(
              index: 0,
              name: 'debian.iso',
              path: 'debian.iso',
              size: 1024,
              downloadedBytes: 0,
            ),
          ];
        final store = FakeTorrentSessionStore();
        await pumpNitroTorrentApp(
          tester,
          preferences: await createOnboardedPreferences(),
          engine: engine,
          sessionStore: store,
          surfaceSize: const Size(800, 900),
        );

        await tester.tap(find.byIcon(Icons.settings_outlined));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsScreen), findsOneWidget);

        await _dropPaths(tester, <String>['C:/torrents/debian.torrent']);
        await tester.pumpAndSettle();

        expect(engine.addTorrentFileCalls, hasLength(1));
        expect(
          engine.addTorrentFileCalls.single.filePath,
          'C:/torrents/debian.torrent',
        );
        expect(engine.setFilePrioritiesCalls, hasLength(1));
        expect(store.entries, hasLength(1));
        expect(find.byType(SettingsScreen), findsNothing);
        expect(find.text('No torrents yet'), findsOneWidget);
        expect(find.text('Torrent added.'), findsOneWidget);
      },
    );

    testWidgets('dropping multiple .torrent files queues them all', (
      tester,
    ) async {
      final engine = FakeTorrentEngine()
        ..files = <TorrentFile>[
          const TorrentFile(
            index: 0,
            name: 'debian.iso',
            path: 'debian.iso',
            size: 1024,
            downloadedBytes: 0,
          ),
        ];
      final store = FakeTorrentSessionStore();
      await pumpNitroTorrentApp(
        tester,
        preferences: await createOnboardedPreferences(),
        engine: engine,
        sessionStore: store,
        surfaceSize: const Size(800, 900),
      );

      await _dropPaths(tester, <String>[
        'C:/torrents/one.torrent',
        'C:/torrents/two.torrent',
      ]);
      await tester.pumpAndSettle();

      expect(engine.addTorrentFileCalls.map((call) => call.filePath), <String>[
        'C:/torrents/one.torrent',
        'C:/torrents/two.torrent',
      ]);
      expect(engine.setFilePrioritiesCalls.map((call) => call.id), <int>[1, 2]);
      expect(store.entries, hasLength(2));
      expect(find.byKey(const Key('file-picker-dialog')), findsNothing);
    });

    testWidgets('dropping an unsupported file shows an error toast', (
      tester,
    ) async {
      final engine = FakeTorrentEngine();
      await pumpNitroTorrentApp(
        tester,
        preferences: await createOnboardedPreferences(),
        engine: engine,
        surfaceSize: const Size(800, 900),
      );

      await _dropPaths(tester, <String>['C:/files/readme.txt']);
      await tester.pumpAndSettle();

      expect(engine.addTorrentFileCalls, isEmpty);
      expect(find.text('Choose a file ending in .torrent.'), findsOneWidget);
    });
  });
}
