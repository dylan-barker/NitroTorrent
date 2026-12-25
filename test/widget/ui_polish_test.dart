import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/core/widgets/app_logo.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';
import 'package:nitro_torrent/features/downloads/presentation/widgets/torrent_list_item.dart';
import 'package:nitro_torrent/features/settings/presentation/settings_screen.dart';

import '../helpers/fake_torrent_engine.dart';
import '../helpers/test_app.dart';

TorrentSnapshot _snapshot({
  required int id,
  required String name,
  required TorrentStatus status,
  double progress = 0,
  int totalBytes = 0,
  int downloadedBytes = 0,
  int downloadRateBps = 0,
  int uploadRateBps = 0,
  bool hasMetadata = true,
  bool? isPaused,
  bool? isComplete,
}) {
  return TorrentSnapshot(
    id: id,
    name: name,
    savePath: defaultTestDirectory,
    status: status,
    progress: progress,
    downloadedBytes: downloadedBytes,
    totalBytes: totalBytes,
    uploadedBytes: 0,
    downloadRateBps: downloadRateBps,
    uploadRateBps: uploadRateBps,
    peers: 0,
    seeds: 0,
    knownPeers: 0,
    trackerCount: 0,
    workingTrackers: 0,
    failedTrackers: 0,
    hasMetadata: hasMetadata,
    isPaused: isPaused ?? status == TorrentStatus.paused,
    isComplete: isComplete ?? status == TorrentStatus.completed,
  );
}

TorrentListItem _rowFor(WidgetTester tester, String name) {
  return tester.widget<TorrentListItem>(
    find.ancestor(of: find.text(name), matching: find.byType(TorrentListItem)),
  );
}

void main() {
  testWidgets('app chrome uses the bundled NitroTorrent logo asset', (
    tester,
  ) async {
    await pumpNitroTorrentApp(
      tester,
      preferences: await createOnboardedPreferences(),
      surfaceSize: const Size(900, 800),
    );

    final logo = find.descendant(
      of: find.byType(AppLogo),
      matching: find.byType(Image),
    );
    expect(logo, findsOneWidget);
    final image = tester.widget<Image>(logo);
    expect(
      image.image,
      isA<AssetImage>().having(
        (asset) => asset.assetName,
        'assetName',
        'assets/images/logo.webp',
      ),
    );
  });

  testWidgets('torrent row is one labelled control with a separate menu', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final engine = FakeTorrentEngine();
    await pumpNitroTorrentApp(
      tester,
      preferences: await createOnboardedPreferences(),
      engine: engine,
      surfaceSize: const Size(800, 1200),
    );
    engine.setTorrents(<TorrentSnapshot>[
      _snapshot(
        id: 1,
        name: 'Debian ISO',
        status: TorrentStatus.downloading,
        progress: 0.25,
        totalBytes: 4 * 1024 * 1024,
        downloadedBytes: 1024 * 1024,
        downloadRateBps: 1536,
        uploadRateBps: 512,
      ),
    ]);
    await tester.pumpAndSettle();

    final row = find.bySemanticsLabel(
      'Debian ISO. Downloading. 25 percent. '
      'Downloaded 1 MB of 4 MB. '
      'Download speed 1.5 KB/s. '
      'Upload speed 512 B/s.',
    );
    expect(row, findsOneWidget);
    expect(
      tester.getSemantics(row).getSemanticsData().hint,
      'Opens torrent details',
    );
    expect(find.byTooltip('Torrent actions'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('progress on one torrent rebuilds only that row', (tester) async {
    final engine = FakeTorrentEngine();
    await pumpNitroTorrentApp(
      tester,
      preferences: await createOnboardedPreferences(),
      engine: engine,
      surfaceSize: const Size(800, 1200),
    );
    final stable = _snapshot(
      id: 1,
      name: 'Stable',
      status: TorrentStatus.downloading,
      progress: 0.1,
      totalBytes: 1000,
      downloadedBytes: 100,
    );
    final changing = _snapshot(
      id: 2,
      name: 'Changing',
      status: TorrentStatus.downloading,
      progress: 0.2,
      totalBytes: 1000,
      downloadedBytes: 200,
    );
    engine.setTorrents(<TorrentSnapshot>[stable, changing]);
    await tester.pumpAndSettle();

    final stableBefore = _rowFor(tester, 'Stable');
    final changingBefore = _rowFor(tester, 'Changing');

    engine.setTorrents(<TorrentSnapshot>[
      stable,
      _snapshot(
        id: 2,
        name: 'Changing',
        status: TorrentStatus.downloading,
        progress: 0.3,
        totalBytes: 1000,
        downloadedBytes: 300,
      ),
    ]);
    await tester.pumpAndSettle();

    expect(identical(stableBefore, _rowFor(tester, 'Stable')), isTrue);
    expect(identical(changingBefore, _rowFor(tester, 'Changing')), isFalse);
    expect(find.text('30%'), findsOneWidget);
  });

  testWidgets('completed torrent stops, shows Completed and announces once', (
    tester,
  ) async {
    final engine = FakeTorrentEngine();
    await pumpNitroTorrentApp(
      tester,
      preferences: await createOnboardedPreferences(),
      engine: engine,
      surfaceSize: const Size(800, 1200),
    );

    engine.setTorrents(<TorrentSnapshot>[
      _snapshot(
        id: 1,
        name: 'Debian ISO',
        status: TorrentStatus.completed,
        progress: 1,
        totalBytes: 1000,
        downloadedBytes: 1000,
      ),
    ]);
    await tester.pumpAndSettle();

    expect(engine.pauseCalls, <int>[1]);
    expect(
      find.descendant(
        of: find.byType(TorrentListItem),
        matching: find.text('Completed'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('torrent-pause-resume-1')),
      findsNothing,
    );
    expect(find.text('Download completed: Debian ISO'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('torrent-menu-1')));
    await tester.pumpAndSettle();
    expect(find.text('Resume'), findsNothing);
    expect(find.text('Pause'), findsNothing);
    expect(find.text('Recheck'), findsOneWidget);
  });

  testWidgets(
    'completed torrent stays Completed and hides controls when paused',
    (tester) async {
      final engine = FakeTorrentEngine();
      await pumpNitroTorrentApp(
        tester,
        preferences: await createOnboardedPreferences(),
        engine: engine,
        surfaceSize: const Size(800, 1200),
      );

      engine.setTorrents(<TorrentSnapshot>[
        _snapshot(
          id: 1,
          name: 'Debian ISO',
          status: TorrentStatus.completed,
          progress: 1,
          totalBytes: 1000,
          downloadedBytes: 1000,
          isPaused: true,
        ),
      ]);
      await tester.pumpAndSettle();

      expect(engine.pauseCalls, isEmpty);
      expect(
        find.descendant(
          of: find.byType(TorrentListItem),
          matching: find.text('Completed'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(TorrentListItem),
          matching: find.text('Paused'),
        ),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('torrent-pause-resume-1')),
        findsNothing,
      );
      expect(find.text('Download completed: Debian ISO'), findsNothing);
    },
  );

  testWidgets('narrow windows and larger text keep core screens usable', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final engine = FakeTorrentEngine();
    await pumpNitroTorrentApp(
      tester,
      preferences: await createOnboardedPreferences(),
      engine: engine,
      surfaceSize: const Size(320, 640),
    );
    engine.setTorrents(<TorrentSnapshot>[
      _snapshot(
        id: 1,
        name: 'A torrent with a reasonably long display name',
        status: TorrentStatus.downloading,
        progress: 0.5,
        totalBytes: 1024 * 1024,
        downloadedBytes: 512 * 1024,
      ),
    ]);
    await tester.pumpAndSettle();

    expect(find.byType(TorrentListItem), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('downloads-add')));
    await tester.pumpAndSettle();
    expect(find.text('Add torrent'), findsWidgets);
    expect(tester.takeException(), isNull);
    final cancel = find.byKey(const Key('add-torrent-cancel'));
    await tester.ensureVisible(cancel);
    await tester.pumpAndSettle();
    await tester.tap(cancel);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('onboarding fits a narrow window with larger text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpNitroTorrentApp(
      tester,
      preferences: await createTestPreferences(),
      surfaceSize: const Size(320, 640),
    );

    expect(find.text('Welcome to NitroTorrent'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();
    expect(find.text('Choose your download folder'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();
    expect(find.text('Set speed limits'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();
    expect(find.text('Choose how NitroTorrent looks'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('torrent details fit a narrow window with larger text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final engine = FakeTorrentEngine();
    await pumpNitroTorrentApp(
      tester,
      preferences: await createOnboardedPreferences(),
      engine: engine,
      surfaceSize: const Size(320, 640),
    );
    engine.setTorrents(<TorrentSnapshot>[
      _snapshot(
        id: 1,
        name: 'Debian ISO',
        status: TorrentStatus.downloading,
        progress: 0.25,
        totalBytes: 4 * 1024 * 1024,
        downloadedBytes: 1024 * 1024,
        downloadRateBps: 1536,
        uploadRateBps: 512,
      ),
    ]);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Debian ISO'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Debian ISO'));
    await tester.pumpAndSettle();

    expect(find.text('Torrent details'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
