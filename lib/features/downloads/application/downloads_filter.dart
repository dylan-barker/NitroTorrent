import '../../../data/torrent_engine/torrent_engine.dart';

/// Filters available above the Downloads list.
enum TorrentFilter { all, active, queued, completed, paused, failed }

/// Sort orders available above the Downloads list.
enum TorrentSort { status, name, progress, size }

bool matchesTorrentFilter(TorrentSnapshot torrent, TorrentFilter filter) {
  return switch (filter) {
    TorrentFilter.all => true,
    TorrentFilter.active =>
      torrent.status == TorrentStatus.downloading ||
          torrent.status == TorrentStatus.fetchingMetadata ||
          torrent.status == TorrentStatus.checking,
    TorrentFilter.queued => torrent.status == TorrentStatus.queued,
    TorrentFilter.completed =>
      torrent.status == TorrentStatus.completed ||
          torrent.status == TorrentStatus.seeding,
    TorrentFilter.paused => torrent.status == TorrentStatus.paused,
    TorrentFilter.failed => torrent.status == TorrentStatus.error,
  };
}

/// Filters [torrents] and returns them in the selected [sort] order.
List<TorrentSnapshot> selectTorrents(
  Iterable<TorrentSnapshot> torrents, {
  TorrentFilter filter = TorrentFilter.all,
  TorrentSort sort = TorrentSort.status,
}) {
  final selected = torrents
      .where((torrent) => matchesTorrentFilter(torrent, filter))
      .toList();
  selected.sort((a, b) {
    final primary = switch (sort) {
      TorrentSort.status => _statusRank(
        a.status,
      ).compareTo(_statusRank(b.status)),
      TorrentSort.name => _compareNames(a, b),
      TorrentSort.progress => b.progress.compareTo(a.progress),
      TorrentSort.size => b.totalBytes.compareTo(a.totalBytes),
    };
    return primary != 0 ? primary : _compareNames(a, b);
  });
  return selected;
}

int _compareNames(TorrentSnapshot a, TorrentSnapshot b) {
  final aName = a.name.trim();
  final bName = b.name.trim();
  if (aName.isEmpty && bName.isEmpty) return a.id.compareTo(b.id);
  if (aName.isEmpty) return 1;
  if (bName.isEmpty) return -1;
  final byName = aName.toLowerCase().compareTo(bName.toLowerCase());
  return byName != 0 ? byName : a.id.compareTo(b.id);
}

int _statusRank(TorrentStatus status) {
  return switch (status) {
    TorrentStatus.downloading => 0,
    TorrentStatus.fetchingMetadata => 1,
    TorrentStatus.checking => 2,
    TorrentStatus.queued => 3,
    TorrentStatus.seeding => 4,
    TorrentStatus.completed => 5,
    TorrentStatus.paused => 6,
    TorrentStatus.error => 7,
    TorrentStatus.unknown => 8,
  };
}
