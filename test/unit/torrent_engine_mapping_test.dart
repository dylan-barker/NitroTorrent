import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/torrent_engine/libtorrent_dart_engine.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';

EngineTorrentInfo _info({
  int id = 1,
  String name = 'Debian ISO',
  String savePath = '/downloads',
  String errorMsg = '',
  EngineTorrentState state = EngineTorrentState.downloading,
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
  int knownPeers = 8,
  int trackerCount = 3,
  int workingTrackers = 2,
  int failedTrackers = 1,
  int dhtNodes = 50,
}) {
  return EngineTorrentInfo(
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
    knownPeers: knownPeers,
    trackerCount: trackerCount,
    workingTrackers: workingTrackers,
    failedTrackers: failedTrackers,
    dhtNodes: dhtNodes,
  );
}

void main() {
  group('mapEngineTorrentStatus', () {
    test('maps every native state to an app state', () {
      expect(
        mapEngineTorrentStatus(_info(state: EngineTorrentState.checkingFiles)),
        TorrentStatus.checking,
      );
      expect(
        mapEngineTorrentStatus(_info(state: EngineTorrentState.checkingResume)),
        TorrentStatus.checking,
      );
      expect(
        mapEngineTorrentStatus(_info(state: EngineTorrentState.allocating)),
        TorrentStatus.checking,
      );
      expect(
        mapEngineTorrentStatus(
          _info(state: EngineTorrentState.downloadingMetadata),
        ),
        TorrentStatus.fetchingMetadata,
      );
      expect(
        mapEngineTorrentStatus(_info(state: EngineTorrentState.downloading)),
        TorrentStatus.downloading,
      );
      expect(
        mapEngineTorrentStatus(
          _info(state: EngineTorrentState.finished, isFinished: true),
        ),
        TorrentStatus.completed,
      );
      expect(
        mapEngineTorrentStatus(
          _info(state: EngineTorrentState.seeding, isFinished: true),
        ),
        TorrentStatus.completed,
      );
      expect(
        mapEngineTorrentStatus(_info(state: EngineTorrentState.unknown)),
        TorrentStatus.unknown,
      );
    });

    test('error text and native error state map to error', () {
      expect(
        mapEngineTorrentStatus(
          _info(state: EngineTorrentState.downloading, errorMsg: 'disk full'),
        ),
        TorrentStatus.error,
      );
      expect(
        mapEngineTorrentStatus(
          _info(state: EngineTorrentState.error, isPaused: true),
        ),
        TorrentStatus.error,
      );
    });

    test('pause overrides an unfinished native state', () {
      expect(
        mapEngineTorrentStatus(
          _info(
            state: EngineTorrentState.seeding,
            isFinished: false,
            isPaused: true,
          ),
        ),
        TorrentStatus.paused,
      );
    });

    test('finished wins over paused and seeding', () {
      expect(
        mapEngineTorrentStatus(
          _info(
            state: EngineTorrentState.seeding,
            isFinished: true,
            isPaused: true,
          ),
        ),
        TorrentStatus.completed,
      );
    });
  });

  test('copies snapshot fields and clamps numeric edge cases', () {
    final snapshot = mapEngineTorrentInfo(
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
      final snapshot = mapEngineTorrentInfo(
        _info(progress: -0.2, errorMsg: '   '),
      );

      expect(snapshot.status, TorrentStatus.downloading);
      expect(snapshot.progress, 0.0);
      expect(snapshot.errorMessage, isNull);
      expect(snapshot.dhtNodes, 50);
    },
  );
}
