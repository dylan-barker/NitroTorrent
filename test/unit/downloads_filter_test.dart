import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';
import 'package:nitro_torrent/features/downloads/application/downloads_filter.dart';

TorrentSnapshot _torrent({
  required int id,
  required String name,
  required TorrentStatus status,
  double progress = 0,
  int totalBytes = 0,
}) {
  return TorrentSnapshot(
    id: id,
    name: name,
    savePath: '/downloads',
    status: status,
    progress: progress,
    downloadedBytes: 0,
    totalBytes: totalBytes,
    uploadedBytes: 0,
    downloadRateBps: 0,
    uploadRateBps: 0,
    peers: 0,
    seeds: 0,
    knownPeers: 0,
    trackerCount: 0,
    workingTrackers: 0,
    failedTrackers: 0,
    hasMetadata: totalBytes > 0,
    isPaused: status == TorrentStatus.paused,
    isComplete: status == TorrentStatus.completed,
  );
}

void main() {
  final torrents = <TorrentSnapshot>[
    _torrent(
      id: 1,
      name: 'zeta',
      status: TorrentStatus.completed,
      progress: 1,
      totalBytes: 100,
    ),
    _torrent(
      id: 2,
      name: 'alpha',
      status: TorrentStatus.downloading,
      progress: 0.2,
      totalBytes: 500,
    ),
    _torrent(id: 3, name: 'beta', status: TorrentStatus.paused, progress: 0.5),
    _torrent(id: 4, name: 'gamma', status: TorrentStatus.error, progress: 0.1),
    _torrent(id: 5, name: 'delta', status: TorrentStatus.queued),
  ];

  test('filters by status groups', () {
    List<int> ids(TorrentFilter filter) => selectTorrents(
      torrents,
      filter: filter,
      sort: TorrentSort.name,
    ).map((torrent) => torrent.id).toList();

    expect(ids(TorrentFilter.all), <int>[2, 3, 5, 4, 1]);
    expect(ids(TorrentFilter.active), <int>[2]);
    expect(ids(TorrentFilter.queued), <int>[5]);
    expect(ids(TorrentFilter.completed), <int>[1]);
    expect(ids(TorrentFilter.paused), <int>[3]);
    expect(ids(TorrentFilter.failed), <int>[4]);
  });

  test('sorts by status, name, progress and size', () {
    List<int> ids(TorrentSort sort) => selectTorrents(
      torrents,
      sort: sort,
    ).map((torrent) => torrent.id).toList();

    expect(ids(TorrentSort.status), <int>[2, 5, 1, 3, 4]);
    expect(ids(TorrentSort.name), <int>[2, 3, 5, 4, 1]);
    expect(ids(TorrentSort.progress), <int>[1, 3, 2, 4, 5]);
    expect(ids(TorrentSort.size), <int>[2, 1, 3, 5, 4]);
  });

  test('name sort places unnamed torrents last', () {
    final unnamed = <TorrentSnapshot>[
      _torrent(id: 9, name: '', status: TorrentStatus.fetchingMetadata),
      _torrent(id: 8, name: 'Arctic', status: TorrentStatus.downloading),
    ];
    expect(
      selectTorrents(
        unnamed,
        sort: TorrentSort.name,
      ).map((torrent) => torrent.id),
      <int>[8, 9],
    );
  });
}
