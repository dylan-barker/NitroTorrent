import 'package:flutter_test/flutter_test.dart';
import 'package:melon_libtorrent/melon_libtorrent.dart';
import 'package:nitro_torrent/data/torrent_engine/melon_torrent_engine.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';

TorrentInfo _info({
  int id = 1,
  String name = 'Debian ISO',
  String savePath = '/downloads',
  String errorMsg = '',
  TorrentState state = TorrentState.downloading,
  double progress = 0.5,
  int downloadRate = 1000,
  int uploadRate = 100,
  int totalDone = 500,
  int totalWanted = 1000,
  int totalUploaded = 200,
  int numPeers = 4,
  int numSeeds = 2,
  bool isPaused = false,
  bool isFinished = false,
  bool hasMetadata = true,
  int queuePosition = -1,
  int knownPeers = 8,
  int trackerCount = 3,
  int workingTrackers = 2,
  int failedTrackers = 1,
  int dhtNodes = 50,
}) {
  return TorrentInfo(
    id: id,
    name: name,
    savePath: savePath,
    errorMsg: errorMsg,
    state: state,
    progress: progress,
    downloadRate: downloadRate,
    uploadRate: uploadRate,
    totalDone: totalDone,
    totalWanted: totalWanted,
    totalUploaded: totalUploaded,
    numPeers: numPeers,
    numSeeds: numSeeds,
    isPaused: isPaused,
    isFinished: isFinished,
    hasMetadata: hasMetadata,
    queuePosition: queuePosition,
    knownPeers: knownPeers,
    trackerCount: trackerCount,
    workingTrackers: workingTrackers,
    failedTrackers: failedTrackers,
    dhtNodes: dhtNodes,
  );
}

void main() {
  group('mapMelonTorrentStatus', () {
    test('maps every native state to an app state', () {
      expect(
        mapMelonTorrentStatus(_info(state: TorrentState.checkingFiles)),
        TorrentStatus.checking,
      );
      expect(
        mapMelonTorrentStatus(_info(state: TorrentState.checkingResume)),
        TorrentStatus.checking,
      );
      expect(
        mapMelonTorrentStatus(_info(state: TorrentState.allocating)),
        TorrentStatus.checking,
      );
      expect(
        mapMelonTorrentStatus(_info(state: TorrentState.downloadingMetadata)),
        TorrentStatus.fetchingMetadata,
      );
      expect(
        mapMelonTorrentStatus(_info(state: TorrentState.downloading)),
        TorrentStatus.downloading,
      );
      expect(
        mapMelonTorrentStatus(
          _info(state: TorrentState.finished, isFinished: true),
        ),
        TorrentStatus.completed,
      );
      expect(
        mapMelonTorrentStatus(
          _info(state: TorrentState.seeding, isFinished: true),
        ),
        TorrentStatus.seeding,
      );
      expect(
        mapMelonTorrentStatus(_info(state: TorrentState.unknown)),
        TorrentStatus.unknown,
      );
    });

    test('error text and native error state map to error', () {
      expect(
        mapMelonTorrentStatus(
          _info(state: TorrentState.downloading, errorMsg: 'disk full'),
        ),
        TorrentStatus.error,
      );
      expect(
        mapMelonTorrentStatus(_info(state: TorrentState.error, isPaused: true)),
        TorrentStatus.error,
      );
    });

    test('pause overrides a non-error state', () {
      expect(
        mapMelonTorrentStatus(
          _info(state: TorrentState.seeding, isPaused: true),
        ),
        TorrentStatus.paused,
      );
    });
  });

  test('copies snapshot fields and clamps numeric edge cases', () {
    final snapshot = mapMelonTorrentInfo(
      _info(
        progress: 1.7,
        errorMsg: '  permission denied  ',
        dhtNodes: -1,
        trackerCount: 4,
        workingTrackers: 3,
        failedTrackers: 1,
      ),
    );

    expect(snapshot.id, 1);
    expect(snapshot.name, 'Debian ISO');
    expect(snapshot.savePath, '/downloads');
    expect(snapshot.status, TorrentStatus.error);
    expect(snapshot.progress, 1.0);
    expect(snapshot.downloadedBytes, 500);
    expect(snapshot.totalBytes, 1000);
    expect(snapshot.uploadedBytes, 200);
    expect(snapshot.downloadRateBps, 1000);
    expect(snapshot.uploadRateBps, 100);
    expect(snapshot.peers, 4);
    expect(snapshot.seeds, 2);
    expect(snapshot.knownPeers, 8);
    expect(snapshot.trackerCount, 4);
    expect(snapshot.workingTrackers, 3);
    expect(snapshot.failedTrackers, 1);
    expect(snapshot.dhtNodes, isNull);
    expect(snapshot.errorMessage, 'permission denied');
    expect(snapshot.hasMetadata, isTrue);
    expect(snapshot.isPaused, isFalse);
    expect(snapshot.isComplete, isFalse);
  });

  test(
    'empty error text becomes a null message and progress is clamped low',
    () {
      final snapshot = mapMelonTorrentInfo(
        _info(progress: -0.2, errorMsg: '   '),
      );

      expect(snapshot.status, TorrentStatus.downloading);
      expect(snapshot.progress, 0.0);
      expect(snapshot.errorMessage, isNull);
      expect(snapshot.dhtNodes, 50);
    },
  );
}
