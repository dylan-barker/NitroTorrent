import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/persistence/torrent_session_store.dart';
import '../../../data/torrent_engine/engine_probe.dart'
    show torrentEngineProvider;
import '../../../data/torrent_engine/torrent_engine.dart';

/// Remembers added torrents so the session can be restored after a restart.
class TorrentSessionService {
  TorrentSessionService(this._store, this._engine);

  final TorrentSessionStore _store;
  final TorrentEngine _engine;

  List<SavedTorrentEntry>? _entries;
  Future<void>? _restoring;
  final Map<int, String> _keysByTorrentId = <int, String>{};
  int _sequence = 0;

  /// Restores remembered torrents once for this engine instance.
  Future<void> restore() => _restoring ??= _restore();

  Future<void> _restore() async {
    final entries = await _load();
    for (final entry in entries) {
      try {
        final id = switch (entry.source) {
          SavedTorrentSource.magnet => await _engine.addMagnet(
            entry.value,
            savePath: entry.savePath,
            startPaused: entry.paused,
          ),
          SavedTorrentSource.torrentFile => await _engine.addTorrentFile(
            entry.value,
            savePath: entry.savePath,
            startPaused: entry.paused,
          ),
        };
        _keysByTorrentId[id] = entry.key;
      } catch (error) {
        debugPrint(
          '[NitroTorrent] Could not restore saved torrent ${entry.key}: $error',
        );
      }
    }
  }

  Future<void> recordMagnetAdded({
    required int torrentId,
    required String magnetUri,
    required String savePath,
  }) async {
    final entries = await _load();
    final key = _newKey();
    entries.add(
      SavedTorrentEntry(
        key: key,
        source: SavedTorrentSource.magnet,
        value: magnetUri,
        savePath: savePath,
      ),
    );
    _keysByTorrentId[torrentId] = key;
    await _persist(entries);
  }

  Future<void> recordTorrentFileAdded({
    required int torrentId,
    required String sourcePath,
    required String savePath,
  }) async {
    String storedPath;
    try {
      storedPath = await _store.importTorrentFile(sourcePath);
    } catch (error) {
      debugPrint(
        '[NitroTorrent] Could not keep a copy of the torrent file: $error',
      );
      storedPath = sourcePath;
    }
    final entries = await _load();
    final key = _newKey();
    entries.add(
      SavedTorrentEntry(
        key: key,
        source: SavedTorrentSource.torrentFile,
        value: storedPath,
        savePath: savePath,
      ),
    );
    _keysByTorrentId[torrentId] = key;
    await _persist(entries);
  }

  Future<void> setPaused(int torrentId, {required bool paused}) async {
    final key = _keysByTorrentId[torrentId];
    if (key == null) return;
    final entries = await _load();
    final index = entries.indexWhere((entry) => entry.key == key);
    if (index < 0 || entries[index].paused == paused) return;
    entries[index] = entries[index].copyWith(paused: paused);
    await _persist(entries);
  }

  Future<void> forgetTorrent(int torrentId) async {
    final key = _keysByTorrentId.remove(torrentId);
    if (key == null) return;
    final entries = await _load();
    final before = entries.length;
    entries.removeWhere((entry) => entry.key == key);
    if (entries.length != before) await _persist(entries);
  }

  Future<List<SavedTorrentEntry>> _load() async {
    final cached = _entries;
    if (cached != null) return cached;
    final entries = await _store.read();
    return _entries = entries;
  }

  Future<void> _persist(List<SavedTorrentEntry> entries) async {
    try {
      await _store.write(entries);
    } catch (error) {
      debugPrint('[NitroTorrent] Could not save the torrent session: $error');
    }
  }

  String _newKey() {
    _sequence++;
    return '${DateTime.now().microsecondsSinceEpoch}-$_sequence';
  }
}

final torrentSessionServiceProvider = Provider<TorrentSessionService>((ref) {
  return TorrentSessionService(
    ref.watch(torrentSessionStoreProvider),
    ref.watch(torrentEngineProvider),
  );
});
