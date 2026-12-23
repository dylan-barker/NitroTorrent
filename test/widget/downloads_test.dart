import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/core/theme/app_theme.dart';
import 'package:nitro_torrent/data/persistence/preferences_store.dart';
import 'package:nitro_torrent/data/persistence/torrent_session_store.dart';
import 'package:nitro_torrent/data/platform/torrent_file_picker.dart';
import 'package:nitro_torrent/data/torrent_engine/engine_probe.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';
import 'package:nitro_torrent/features/downloads/presentation/downloads_screen.dart';

import '../helpers/fake_torrent_engine.dart';
import '../helpers/test_app.dart';

const String _validMagnet =
    'magnet:?xt=urn:btih:0123456789abcdef0123456789abcdef01234567';

TorrentSnapshot _snapshot({
  required int id,
  required String name,
  required TorrentStatus status,
  double progress = 0,
  bool hasMetadata = true,
  int totalBytes = 0,
  int downloadedBytes = 0,
  int uploadedBytes = 0,
  int downloadRateBps = 0,
  int uploadRateBps = 0,
  int peers = 0,
  int seeds = 0,
  int knownPeers = 0,
  int trackerCount = 0,
  int workingTrackers = 0,
  int failedTrackers = 0,
  int? dhtNodes = 0,
  String? errorMessage,
}) {
  return TorrentSnapshot(
    id: id,
    name: name,
    savePath: defaultTestDirectory,
    status: status,
    progress: progress,
    downloadedBytes: downloadedBytes,
    totalBytes: totalBytes,
    uploadedBytes: uploadedBytes,
    downloadRateBps: downloadRateBps,
    uploadRateBps: uploadRateBps,
    peers: peers,
    seeds: seeds,
    knownPeers: knownPeers,
    trackerCount: trackerCount,
    workingTrackers: workingTrackers,
    failedTrackers: failedTrackers,
    dhtNodes: dhtNodes,
    hasMetadata: hasMetadata,
    isPaused: status == TorrentStatus.paused,
    isComplete: status == TorrentStatus.completed,
    errorMessage: errorMessage,
  );
}

Future<void> _pumpDownloads(
  WidgetTester tester,
  FakeTorrentEngine engine, {
  FakeTorrentFilePicker? filePicker,
  TorrentSessionStore? sessionStore,
  bool settle = true,
}) async {
  final prefs = await createOnboardedPreferences();
  final picker = filePicker ?? FakeTorrentFilePicker();
  final store = sessionStore ?? FakeTorrentSessionStore();
  await tester.binding.setSurfaceSize(const Size(800, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        sharedPreferencesProvider.overrideWithValue(prefs),
        torrentEngineProvider.overrideWithValue(engine),
        torrentFilePickerProvider.overrideWithValue(picker),
        torrentSessionStoreProvider.overrideWithValue(store),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const DownloadsScreen(),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

double _top(WidgetTester tester, String name) {
  return tester.getTopLeft(find.text(name)).dy;
}

Future<void> _openDetails(
  WidgetTester tester,
  FakeTorrentEngine engine,
  TorrentSnapshot torrent,
) async {
  await pumpNitroTorrentApp(
    tester,
    preferences: await createOnboardedPreferences(),
    engine: engine,
    surfaceSize: const Size(900, 2400),
  );
  engine.setTorrents(<TorrentSnapshot>[torrent]);
  await tester.pumpAndSettle();
  await tester.tap(find.text(torrent.name));
  await tester.pumpAndSettle();
  expect(find.text('Torrent details'), findsOneWidget);
}

void main() {
  group('Downloads list', () {
    testWidgets('starts with saved speed limits and restores the session', (
      tester,
    ) async {
      final engine = FakeTorrentEngine();
      final store = FakeTorrentSessionStore(<SavedTorrentEntry>[
        const SavedTorrentEntry(
          key: 'saved-magnet',
          source: SavedTorrentSource.magnet,
          value: _validMagnet,
          savePath: defaultTestDirectory,
          paused: true,
        ),
      ]);
      final prefs = await createOnboardedPreferences(
        values: <String, Object>{
          PreferenceKeys.downloadLimitBps: 4096,
          PreferenceKeys.uploadLimitBps: 2048,
        },
      );
      await pumpNitroTorrentApp(
        tester,
        preferences: prefs,
        engine: engine,
        sessionStore: store,
        surfaceSize: const Size(800, 1400),
      );

      expect(engine.lastConfig?.downloadLimitBps, 4096);
      expect(engine.lastConfig?.uploadLimitBps, 2048);
      expect(engine.addMagnetCalls, hasLength(1));
      expect(engine.addMagnetCalls.single.magnetUri, _validMagnet);
      expect(engine.addMagnetCalls.single.savePath, defaultTestDirectory);
      expect(engine.addMagnetCalls.single.startPaused, isTrue);
    });

    testWidgets('shows a loading state while the engine starts', (
      tester,
    ) async {
      final gate = Completer<void>();
      final engine = FakeTorrentEngine()..initializeGate = gate;
      await _pumpDownloads(tester, engine, settle: false);
      await tester.pump();

      expect(find.text('Starting torrent engine…'), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();

      expect(find.text('Starting torrent engine…'), findsNothing);
      expect(find.text('No torrents yet'), findsOneWidget);
    });

    testWidgets('shows an engine error and recovers on retry', (tester) async {
      final engine = FakeTorrentEngine()
        ..initializeError = const TorrentEngineException(
          TorrentEngineErrorKind.initializationFailed,
          'The torrent engine could not be started.',
        );
      await _pumpDownloads(tester, engine);

      expect(find.text('Torrent engine unavailable'), findsOneWidget);
      expect(
        find.text('The torrent engine could not be started.'),
        findsOneWidget,
      );

      engine.initializeError = null;
      await tester.tap(find.byKey(const Key('downloads-retry')));
      await tester.pumpAndSettle();

      expect(find.text('No torrents yet'), findsOneWidget);
      expect(engine.initializeCalls, 2);
    });

    testWidgets('renders live progress, size and speeds from the engine', (
      tester,
    ) async {
      final engine = FakeTorrentEngine();
      await _pumpDownloads(tester, engine);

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
      await tester.pump();
      await tester.pump();

      expect(find.text('Debian ISO'), findsOneWidget);
      expect(find.text('Downloading'), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);
      expect(find.text('1 MB / 4 MB'), findsOneWidget);
      expect(find.text('1.5 KB/s'), findsOneWidget);
      expect(find.text('512 B/s'), findsOneWidget);
    });

    testWidgets('shows metadata fetching without inventing size or percent', (
      tester,
    ) async {
      final engine = FakeTorrentEngine();
      await _pumpDownloads(tester, engine);

      engine.setTorrents(<TorrentSnapshot>[
        _snapshot(
          id: 1,
          name: '',
          status: TorrentStatus.fetchingMetadata,
          hasMetadata: false,
        ),
      ]);
      await tester.pump();
      await tester.pump();

      expect(find.text('Fetching torrent info…'), findsOneWidget);
      expect(find.text('0%'), findsNothing);
      expect(find.text('0 B / 0 B'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
    });

    testWidgets('shows engine error text and stream failure state', (
      tester,
    ) async {
      final engine = FakeTorrentEngine();
      await _pumpDownloads(tester, engine);

      engine.setTorrents(<TorrentSnapshot>[
        _snapshot(
          id: 1,
          name: 'Broken',
          status: TorrentStatus.error,
          errorMessage: 'disk full',
        ),
      ]);
      await tester.pumpAndSettle();

      expect(find.text('Error'), findsNWidgets(2));
      expect(find.text('disk full'), findsOneWidget);

      engine.emitStreamError(
        const TorrentEngineException(
          TorrentEngineErrorKind.streamFailed,
          'The torrent engine stopped sending updates.',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Torrent engine unavailable'), findsOneWidget);
      expect(
        find.text('The torrent engine stopped sending updates.'),
        findsOneWidget,
      );
    });

    testWidgets('filters and sorts torrents', (tester) async {
      final engine = FakeTorrentEngine();
      await _pumpDownloads(tester, engine);
      engine.setTorrents(<TorrentSnapshot>[
        _snapshot(
          id: 1,
          name: 'zeta',
          status: TorrentStatus.completed,
          progress: 1,
          totalBytes: 100,
        ),
        _snapshot(
          id: 2,
          name: 'alpha',
          status: TorrentStatus.downloading,
          progress: 0.2,
          totalBytes: 500,
        ),
        _snapshot(
          id: 3,
          name: 'beta',
          status: TorrentStatus.paused,
          progress: 0.5,
        ),
      ]);
      await tester.pumpAndSettle();

      expect(_top(tester, 'alpha'), lessThan(_top(tester, 'zeta')));
      expect(_top(tester, 'zeta'), lessThan(_top(tester, 'beta')));

      await tester.tap(find.byKey(const Key('downloads-filter-completed')));
      await tester.pumpAndSettle();

      expect(find.text('alpha'), findsNothing);
      expect(find.text('zeta'), findsOneWidget);
      expect(find.text('beta'), findsNothing);

      await tester.tap(find.byKey(const Key('downloads-filter-all')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('downloads-sort')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();

      expect(_top(tester, 'alpha'), lessThan(_top(tester, 'beta')));
      expect(_top(tester, 'beta'), lessThan(_top(tester, 'zeta')));
    });

    testWidgets('row menu pauses and removes with keep-files choice', (
      tester,
    ) async {
      final engine = FakeTorrentEngine();
      await _pumpDownloads(tester, engine);
      engine.setTorrents(<TorrentSnapshot>[
        _snapshot(
          id: 1,
          name: 'Debian ISO',
          status: TorrentStatus.downloading,
          progress: 0.25,
          totalBytes: 1000,
          downloadedBytes: 250,
        ),
      ]);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('torrent-menu-1')));
      await tester.pumpAndSettle();
      expect(find.text('Pause'), findsOneWidget);
      expect(find.text('Recheck'), findsOneWidget);
      expect(find.text('Remove'), findsOneWidget);
      await tester.tap(find.text('Pause'));
      await tester.pumpAndSettle();
      expect(engine.pauseCalls, <int>[1]);
      expect(find.text('Torrent paused.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('torrent-menu-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(find.text('Remove torrent?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('remove-keep-files')));
      await tester.pumpAndSettle();

      expect(engine.removeCalls, hasLength(1));
      expect(engine.removeCalls.single.id, 1);
      expect(engine.removeCalls.single.deleteFiles, isFalse);
      expect(find.text('No torrents yet'), findsOneWidget);
      expect(
        find.text('Torrent removed. Downloaded files kept.'),
        findsOneWidget,
      );
    });
  });

  group('Add torrent', () {
    testWidgets('validates a magnet link and adds a valid one', (tester) async {
      final engine = FakeTorrentEngine();
      final store = FakeTorrentSessionStore();
      await _pumpDownloads(tester, engine, sessionStore: store);

      await tester.tap(find.byKey(const Key('downloads-add-empty')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('add-torrent-magnet-field')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('add-torrent-magnet-field')),
        'not-a-magnet',
      );
      await tester.tap(find.byKey(const Key('add-torrent-submit')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('add-torrent-error')),
          matching: find.textContaining('magnet:?'),
        ),
        findsOneWidget,
      );
      expect(engine.addMagnetCalls, isEmpty);

      await tester.enterText(
        find.byKey(const Key('add-torrent-magnet-field')),
        _validMagnet,
      );
      await tester.tap(find.byKey(const Key('add-torrent-submit')));
      await tester.pumpAndSettle();

      expect(engine.addMagnetCalls, hasLength(1));
      expect(engine.addMagnetCalls.single.magnetUri, _validMagnet);
      expect(engine.addMagnetCalls.single.savePath, defaultTestDirectory);
      expect(store.entries, hasLength(1));
      expect(store.entries.single.source, SavedTorrentSource.magnet);
      expect(store.entries.single.value, _validMagnet);
      expect(store.entries.single.savePath, defaultTestDirectory);
      expect(find.byKey(const Key('add-torrent-magnet-field')), findsNothing);
      expect(find.text('Torrent added.'), findsOneWidget);
    });

    testWidgets('shows duplicate engine errors inline without closing', (
      tester,
    ) async {
      final engine = FakeTorrentEngine()
        ..addMagnetError = const TorrentEngineException(
          TorrentEngineErrorKind.duplicateTorrent,
          'That torrent is already in the download list.',
        );
      await _pumpDownloads(tester, engine);

      await tester.tap(find.byKey(const Key('downloads-add-empty')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('add-torrent-magnet-field')),
        _validMagnet,
      );
      await tester.tap(find.byKey(const Key('add-torrent-submit')));
      await tester.pumpAndSettle();

      expect(
        find.text('That torrent is already in the download list.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('add-torrent-submit')), findsOneWidget);
      expect(engine.addMagnetCalls, hasLength(1));
    });

    testWidgets('picks a .torrent file and adds it through the engine', (
      tester,
    ) async {
      final engine = FakeTorrentEngine();
      final picker = FakeTorrentFilePicker(path: 'C:/torrents/debian.torrent');
      await _pumpDownloads(tester, engine, filePicker: picker);

      await tester.tap(find.byKey(const Key('downloads-add-empty')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('.torrent file'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add-torrent-choose-file')));
      await tester.pumpAndSettle();

      expect(picker.calls, 1);
      expect(find.text('debian.torrent'), findsOneWidget);

      await tester.tap(find.byKey(const Key('add-torrent-submit')));
      await tester.pumpAndSettle();

      expect(engine.addTorrentFileCalls, hasLength(1));
      expect(
        engine.addTorrentFileCalls.single.filePath,
        'C:/torrents/debian.torrent',
      );
      expect(engine.addTorrentFileCalls.single.savePath, defaultTestDirectory);
      expect(find.text('Torrent added.'), findsOneWidget);
    });

    testWidgets('rejects a picked file without a .torrent extension and '
        'picker errors', (tester) async {
      final engine = FakeTorrentEngine();
      final picker = FakeTorrentFilePicker(path: 'C:/files/readme.txt');
      await _pumpDownloads(tester, engine, filePicker: picker);

      await tester.tap(find.byKey(const Key('downloads-add-empty')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('.torrent file'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add-torrent-choose-file')));
      await tester.pumpAndSettle();

      expect(find.text('Choose a file ending in .torrent.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('add-torrent-submit')));
      await tester.pumpAndSettle();
      expect(engine.addTorrentFileCalls, isEmpty);

      picker
        ..error = StateError('picker failed')
        ..path = null;
      await tester.tap(find.byKey(const Key('add-torrent-choose-file')));
      await tester.pumpAndSettle();

      expect(
        find.text('Could not open the file picker. Try again.'),
        findsOneWidget,
      );
    });
  });

  group('Torrent details and controls', () {
    final torrent = _snapshot(
      id: 1,
      name: 'Debian ISO',
      status: TorrentStatus.downloading,
      progress: 0.25,
      totalBytes: 4 * 1024 * 1024,
      downloadedBytes: 1024 * 1024,
      uploadedBytes: 512 * 1024,
      downloadRateBps: 1536,
      uploadRateBps: 512,
      peers: 4,
      seeds: 2,
      knownPeers: 8,
      trackerCount: 3,
      workingTrackers: 2,
      failedTrackers: 1,
      dhtNodes: 12,
    );

    testWidgets('shows overview, files, tracker/peer counts and limits', (
      tester,
    ) async {
      final engine = FakeTorrentEngine()
        ..files = <TorrentFile>[
          const TorrentFile(
            index: 0,
            name: 'video.mkv',
            path: 'folder/video.mkv',
            size: 2048,
            downloadedBytes: 1024,
          ),
        ];
      await _openDetails(tester, engine, torrent);

      expect(find.text('Overview'), findsOneWidget);
      expect(find.text('4 MB'), findsOneWidget);
      expect(find.text('1 MB'), findsOneWidget);
      expect(find.text('512 KB'), findsOneWidget);
      expect(find.text('0.50'), findsOneWidget);
      expect(find.text('1.5 KB/s'), findsOneWidget);
      expect(find.text('512 B/s'), findsOneWidget);

      expect(find.text('video.mkv'), findsOneWidget);
      expect(find.text('folder/video.mkv'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('2 KB'), findsOneWidget);
      expect(engine.getFilesCalls, <int>[1]);

      expect(find.text('Trackers'), findsOneWidget);
      expect(
        find.textContaining('Named tracker addresses are not exposed'),
        findsOneWidget,
      );
      expect(find.text('Connected peers'), findsOneWidget);
      expect(find.text('DHT nodes'), findsOneWidget);
      expect(
        find.textContaining('Peer addresses are not exposed'),
        findsOneWidget,
      );
      expect(find.text('Save folder'), findsOneWidget);
      expect(find.text('Engine torrent id'), findsOneWidget);
      expect(find.text('Pause'), findsOneWidget);
    });

    testWidgets('pauses, resumes and rechecks through the engine', (
      tester,
    ) async {
      final engine = FakeTorrentEngine();
      await _openDetails(tester, engine, torrent);

      await tester.tap(find.byKey(const Key('details-pause-resume')));
      await tester.pumpAndSettle();
      expect(engine.pauseCalls, <int>[1]);
      expect(find.text('Torrent paused.'), findsOneWidget);

      engine.setTorrents(<TorrentSnapshot>[
        _snapshot(
          id: 1,
          name: 'Debian ISO',
          status: TorrentStatus.paused,
          progress: 0.25,
          totalBytes: 4 * 1024 * 1024,
          downloadedBytes: 1024 * 1024,
        ),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Resume'), findsOneWidget);
      await tester.tap(find.byKey(const Key('details-pause-resume')));
      await tester.pumpAndSettle();
      expect(engine.resumeCalls, <int>[1]);
      expect(find.text('Torrent resumed.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('details-recheck')));
      await tester.pumpAndSettle();
      expect(engine.recheckCalls, <int>[1]);
      expect(find.text('Recheck requested.'), findsOneWidget);
    });

    testWidgets('control and removal failures are reported', (tester) async {
      final engine = FakeTorrentEngine();
      await _openDetails(tester, engine, torrent);

      engine.controlError = const TorrentEngineException(
        TorrentEngineErrorKind.controlFailed,
        'Could not pause.',
      );
      await tester.tap(find.byKey(const Key('details-pause-resume')));
      await tester.pumpAndSettle();
      expect(find.text('Could not pause.'), findsOneWidget);

      engine.controlError = const TorrentEngineException(
        TorrentEngineErrorKind.controlFailed,
        'Could not remove.',
      );
      await tester.tap(find.byKey(const Key('details-remove')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('remove-keep-files')));
      await tester.pumpAndSettle();

      expect(find.text('Could not remove.'), findsOneWidget);
      expect(find.text('Torrent details'), findsOneWidget);
      expect(engine.removeCalls, hasLength(1));
    });

    testWidgets('remove from details keeps files by explicit choice', (
      tester,
    ) async {
      final engine = FakeTorrentEngine();
      await _openDetails(tester, engine, torrent);

      await tester.tap(find.byKey(const Key('details-remove')));
      await tester.pumpAndSettle();
      expect(find.text('Remove torrent?'), findsOneWidget);
      expect(find.byKey(const Key('remove-delete-files')), findsOneWidget);

      await tester.tap(find.byKey(const Key('remove-keep-files')));
      await tester.pumpAndSettle();

      expect(engine.removeCalls, hasLength(1));
      expect(engine.removeCalls.single.deleteFiles, isFalse);
      expect(find.text('Torrent details'), findsNothing);
      expect(find.text('No torrents yet'), findsOneWidget);
      expect(
        find.text('Torrent removed. Downloaded files kept.'),
        findsOneWidget,
      );
    });

    testWidgets('deleting files needs a second confirmation', (tester) async {
      final engine = FakeTorrentEngine();
      await _openDetails(tester, engine, torrent);

      await tester.tap(find.byKey(const Key('details-remove')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('remove-delete-files')));
      await tester.pumpAndSettle();

      expect(find.text('Delete downloaded files?'), findsOneWidget);
      expect(find.textContaining('This cannot be undone.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('delete-cancel')));
      await tester.pumpAndSettle();
      expect(engine.removeCalls, isEmpty);
      expect(find.text('Torrent details'), findsOneWidget);

      await tester.tap(find.byKey(const Key('details-remove')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('remove-delete-files')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delete-confirm')));
      await tester.pumpAndSettle();

      expect(engine.removeCalls, hasLength(1));
      expect(engine.removeCalls.single.deleteFiles, isTrue);
      expect(find.text('Torrent details'), findsNothing);
      expect(
        find.text('Torrent and downloaded files removed.'),
        findsOneWidget,
      );
    });

    testWidgets('files error has a retry', (tester) async {
      final engine = FakeTorrentEngine()
        ..filesError = const TorrentEngineException(
          TorrentEngineErrorKind.filesFailed,
          'Files unavailable.',
        );
      await _openDetails(tester, engine, torrent);
      expect(find.text('Files unavailable.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('metadata absence is explicit and files are not requested', (
      tester,
    ) async {
      final engine = FakeTorrentEngine();
      final fetching = _snapshot(
        id: 2,
        name: 'Magnet name',
        status: TorrentStatus.fetchingMetadata,
        hasMetadata: false,
      );
      await pumpNitroTorrentApp(
        tester,
        preferences: await createOnboardedPreferences(),
        engine: engine,
        surfaceSize: const Size(900, 2400),
      );
      engine.setTorrents(<TorrentSnapshot>[fetching]);
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('Magnet name'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Torrent details'), findsOneWidget);
      expect(
        find.text('The engine is still fetching torrent metadata.'),
        findsOneWidget,
      );
      expect(
        find.text('Files will appear when the file list is available.'),
        findsOneWidget,
      );
      expect(engine.getFilesCalls, isEmpty);
    });
  });
}
