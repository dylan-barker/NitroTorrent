import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/torrent_engine/torrent_engine.dart';
import 'downloads_controller.dart';
import 'downloads_filter.dart';

/// The list filter and sort chosen on the Downloads screen.
@immutable
class DownloadsQuery {
  const DownloadsQuery({
    this.filter = TorrentFilter.all,
    this.sort = TorrentSort.status,
  });

  final TorrentFilter filter;
  final TorrentSort sort;

  DownloadsQuery copyWith({TorrentFilter? filter, TorrentSort? sort}) {
    return DownloadsQuery(
      filter: filter ?? this.filter,
      sort: sort ?? this.sort,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is DownloadsQuery && other.filter == filter && other.sort == sort;
  }

  @override
  int get hashCode => Object.hash(filter, sort);
}

class DownloadsQueryController extends Notifier<DownloadsQuery> {
  @override
  DownloadsQuery build() => const DownloadsQuery();

  void setFilter(TorrentFilter filter) {
    if (state.filter == filter) return;
    state = state.copyWith(filter: filter);
  }

  void setSort(TorrentSort sort) {
    if (state.sort == sort) return;
    state = state.copyWith(sort: sort);
  }
}

final downloadsQueryProvider =
    NotifierProvider<DownloadsQueryController, DownloadsQuery>(
      DownloadsQueryController.new,
    );

enum DownloadsViewPhase { loading, error, data }

/// Only the parts of engine state the Downloads screen needs to rebuild for:
/// which torrents to show and in which order. Per-torrent values are read by
/// each row through [torrentSnapshotProvider].
@immutable
class DownloadsViewState {
  const DownloadsViewState.loading()
    : phase = DownloadsViewPhase.loading,
      error = null,
      visibleIds = const <int>[],
      totalCount = 0;

  const DownloadsViewState.error(Object this.error)
    : phase = DownloadsViewPhase.error,
      visibleIds = const <int>[],
      totalCount = 0;

  const DownloadsViewState.data({
    required this.visibleIds,
    required this.totalCount,
  }) : phase = DownloadsViewPhase.data,
       error = null;

  final DownloadsViewPhase phase;
  final Object? error;
  final List<int> visibleIds;
  final int totalCount;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is DownloadsViewState &&
            other.phase == phase &&
            other.error == error &&
            other.totalCount == totalCount &&
            listEquals(other.visibleIds, visibleIds);
  }

  @override
  int get hashCode =>
      Object.hash(phase, error, totalCount, Object.hashAll(visibleIds));
}

/// Derived Downloads list state. Engine polls that change only torrent rates or
/// progress produce an equal state here, so the screen does not rebuild; the
/// affected row updates on its own through [torrentSnapshotProvider].
final downloadsViewProvider = Provider<DownloadsViewState>((ref) {
  final downloads = ref.watch(downloadsControllerProvider);
  if (downloads.isLoading && !downloads.hasValue) {
    return const DownloadsViewState.loading();
  }
  if (downloads.hasError) {
    return DownloadsViewState.error(downloads.error!);
  }

  final torrents = downloads.value ?? const <int, TorrentSnapshot>{};
  final query = ref.watch(downloadsQueryProvider);
  final visible = selectTorrents(
    torrents.values,
    filter: query.filter,
    sort: query.sort,
  );
  return DownloadsViewState.data(
    visibleIds: List<int>.unmodifiable(visible.map((torrent) => torrent.id)),
    totalCount: torrents.length,
  );
});

/// One torrent's current snapshot, watched independently by its list row.
final torrentSnapshotProvider = Provider.autoDispose
    .family<TorrentSnapshot?, int>((ref, id) {
      return ref.watch(
        downloadsControllerProvider.select((state) => state.value?[id]),
      );
    });
