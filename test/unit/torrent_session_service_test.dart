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
}
