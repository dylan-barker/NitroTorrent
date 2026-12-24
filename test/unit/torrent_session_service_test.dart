import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/persistence/torrent_session_store.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';
import 'package:nitro_torrent/features/downloads/application/torrent_session_service.dart';

import '../helpers/fake_torrent_engine.dart';
import '../helpers/test_app.dart';

const String _magnet =
    'magnet:?xt=urn:btih:0123456789abcdef0123456789abcdef01234567';

Future<FakeTorrentEngine> _engine() async {
  final engine = FakeTorrentEngine();
  await engine.initialize(
    const TorrentEngineConfig(downloadDirectory: '/downloads'),
  );
  return engine;
}

void main() {
  test(
    'restores saved torrents once with saved folder and pause state',
    () async {
      final engine = await _engine();
      final store = FakeTorrentSessionStore(<SavedTorrentEntry>[
        const SavedTorrentEntry(
          key: 'magnet-entry',
          source: SavedTorrentSource.magnet,
          value: _magnet,
          savePath: '/downloads',
          paused: true,
        ),
        const SavedTorrentEntry(
          key: 'file-entry',
          source: SavedTorrentSource.torrentFile,
          value: '/app/torrents/one.torrent',
          savePath: '/other',
        ),
      ]);
      final service = TorrentSessionService(store, engine);

      await service.restore();
      await service.restore();

      expect(engine.addMagnetCalls, hasLength(1));
      expect(engine.addMagnetCalls.single.magnetUri, _magnet);
      expect(engine.addMagnetCalls.single.savePath, '/downloads');
      expect(engine.addMagnetCalls.single.startPaused, isTrue);
      expect(engine.addTorrentFileCalls, hasLength(1));
      expect(
        engine.addTorrentFileCalls.single.filePath,
        '/app/torrents/one.torrent',
      );
      expect(engine.addTorrentFileCalls.single.savePath, '/other');
      expect(engine.addTorrentFileCalls.single.startPaused, isFalse);
    },
  );

  test('records added magnets, pause state and removal', () async {
    final engine = await _engine();
    final store = FakeTorrentSessionStore();
    final service = TorrentSessionService(store, engine);

    await service.recordMagnetAdded(
      torrentId: 7,
      magnetUri: _magnet,
      savePath: '/downloads',
    );
    expect(store.entries, hasLength(1));
    expect(store.entries.single.source, SavedTorrentSource.magnet);
    expect(store.entries.single.value, _magnet);
    expect(store.entries.single.paused, isFalse);

    await service.setPaused(7, paused: true);
    expect(store.entries.single.paused, isTrue);
    await service.setPaused(7, paused: false);
    expect(store.entries.single.paused, isFalse);

    await service.forgetTorrent(7);
    expect(store.entries, isEmpty);
  });

  test('imports .torrent files when recording a file add', () async {
    final engine = await _engine();
    final store = FakeTorrentSessionStore();
    final service = TorrentSessionService(store, engine);

    await service.recordTorrentFileAdded(
      torrentId: 8,
      sourcePath: 'C:/picked/one.torrent',
      savePath: 'C:/downloads',
    );

    expect(store.importedFiles, <String>['C:/picked/one.torrent']);
    expect(store.entries, hasLength(1));
    expect(store.entries.single.source, SavedTorrentSource.torrentFile);
    expect(store.entries.single.value, contains('C:/picked/one.torrent'));
    expect(store.entries.single.savePath, 'C:/downloads');
  });

  test(
    'restores saved file selections after metadata and respects pause state',
    () async {
      final engine = await _engine();
      engine.files = <TorrentFile>[
        const TorrentFile(
          index: 0,
          name: 'keep.mkv',
          path: 'keep.mkv',
          size: 100,
          downloadedBytes: 0,
        ),
        const TorrentFile(
          index: 1,
          name: 'skip.txt',
          path: 'skip.txt',
          size: 10,
          downloadedBytes: 0,
        ),
      ];
      final store = FakeTorrentSessionStore(<SavedTorrentEntry>[
        const SavedTorrentEntry(
          key: 'paused-selection',
          source: SavedTorrentSource.magnet,
          value: _magnet,
          savePath: '/downloads',
          paused: true,
          selectedFiles: <int>{0},
        ),
        const SavedTorrentEntry(
          key: 'running-selection',
          source: SavedTorrentSource.torrentFile,
          value: '/app/torrents/two.torrent',
          savePath: '/downloads',
          selectedFiles: <int>{1},
        ),
        const SavedTorrentEntry(
          key: 'paused-all',
          source: SavedTorrentSource.magnet,
          value: _magnet,
          savePath: '/downloads',
          paused: true,
        ),
      ]);
      final service = TorrentSessionService(store, engine);

      await service.restore();

      expect(engine.addMagnetCalls, hasLength(2));
      // Restored magnets with a selection run unpaused to fetch metadata;
      // stop-when-ready would pause them before metadata arrives.
      expect(engine.addMagnetCalls.first.startPaused, isFalse);
      expect(engine.addMagnetCalls.first.stopWhenReady, isFalse);
      expect(engine.addMagnetCalls.last.startPaused, isTrue);
      expect(engine.addMagnetCalls.last.stopWhenReady, isFalse);
      expect(engine.addTorrentFileCalls.single.startPaused, isFalse);
      expect(engine.addTorrentFileCalls.single.stopWhenReady, isTrue);
      expect(service.selectionsByTorrentId, <int, Set<int>>{
        1: <int>{0},
        2: <int>{1},
      });
      expect(engine.setFilePrioritiesCalls, isEmpty);

      engine.setTorrents(<TorrentSnapshot>[
        for (final id in <int>[1, 2, 3])
          TorrentSnapshot(
            id: id,
            name: 'Torrent $id',
            savePath: '/downloads',
            status: TorrentStatus.paused,
            progress: 0,
            downloadedBytes: 0,
            totalBytes: 110,
            uploadedBytes: 0,
            downloadRateBps: 0,
            uploadRateBps: 0,
            peers: 0,
            seeds: 0,
            knownPeers: 0,
            trackerCount: 0,
            workingTrackers: 0,
            failedTrackers: 0,
            hasMetadata: true,
            isPaused: id != 2,
            isComplete: false,
          ),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(engine.setFilePrioritiesCalls, hasLength(2));
      expect(engine.setFilePrioritiesCalls[0].id, 1);
      expect(engine.setFilePrioritiesCalls[0].priorities, <int>[1, 0]);
      expect(engine.setFilePrioritiesCalls[1].id, 2);
      expect(engine.setFilePrioritiesCalls[1].priorities, <int>[0, 1]);
      // The engine resumes on priority changes, so the paused torrent is
      // paused again after its selection is applied.
      expect(engine.pauseCalls, <int>[1]);
    },
  );

  test('records, updates and forgets the file selection', () async {
    final engine = await _engine();
    final store = FakeTorrentSessionStore();
    final service = TorrentSessionService(store, engine);

    await service.recordTorrentFileAdded(
      torrentId: 4,
      sourcePath: 'C:/picked/one.torrent',
      savePath: 'C:/downloads',
      selectedFiles: <int>{0},
    );
    expect(store.entries.single.selectedFiles, <int>{0});
    expect(service.selectionFor(4), <int>{0});

    await service.setSelectedFiles(4, <int>{1, 2});
    expect(store.entries.single.selectedFiles, <int>{1, 2});
    expect(service.selectionFor(4), <int>{1, 2});

    await service.setSelectedFiles(4, null);
    expect(store.entries.single.selectedFiles, isNull);
    expect(service.selectionFor(4), isNull);

    await service.forgetTorrent(4);
    expect(store.entries, isEmpty);
    expect(service.selectionFor(4), isNull);
  });
}
