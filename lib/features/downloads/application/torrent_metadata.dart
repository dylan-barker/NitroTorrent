import 'dart:async';

import '../../../data/torrent_engine/torrent_engine.dart';

/// Waits until the torrent with [torrentId] has metadata (a file list), or
/// until the torrent or engine session disappears.
///
/// Returns false when the torrent is gone before metadata arrived.
Future<bool> waitForTorrentMetadata(TorrentEngine engine, int torrentId) async {
  bool hasMetadata(Map<int, TorrentSnapshot> torrents) {
    final snapshot = torrents[torrentId];
    return snapshot != null && snapshot.hasMetadata;
  }

  if (hasMetadata(engine.currentTorrents)) return true;
  final completer = Completer<bool>();
  late final StreamSubscription<Map<int, TorrentSnapshot>> subscription;
  void finish(bool ready) {
    if (!completer.isCompleted) completer.complete(ready);
  }

  subscription = engine.snapshots.listen(
    (torrents) {
      if (hasMetadata(torrents)) {
        finish(true);
      } else if (!torrents.containsKey(torrentId)) {
        finish(false);
      }
    },
    onError: (Object error, StackTrace stackTrace) => finish(false),
    onDone: () => finish(false),
  );
  // Metadata may have arrived between the initial check and listening.
  if (hasMetadata(engine.currentTorrents)) finish(true);
  final ready = await completer.future;
  // Cancelling broadcast subscriptions can return a future that never
  // completes in some listeners, and cleanup is already synchronous.
  unawaited(subscription.cancel());
  return ready;
}
