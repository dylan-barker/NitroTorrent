import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/persistence/torrent_session_store.dart';
import '../../../data/torrent_engine/engine_probe.dart'
    show torrentEngineProvider;
import '../../../data/torrent_engine/torrent_engine.dart';
import 'file_selection.dart';
import 'torrent_metadata.dart';

/// Remembers added torrents so the session can be restored after a restart.
class TorrentSessionService {
  TorrentSessionService(this._store, this._engine);

  final TorrentSessionStore _store;
  final TorrentEngine _engine;

  List<SavedTorrentEntry>? _entries;
  Future<void>? _restoring;
  final Map<int, String> _keysByTorrentId = <int, String>{};
  final Set<int> _restoredTorrentIds = <int>{};
  final Map<int, Set<int>> _selectionsByTorrentId = <int, Set<int>>{};
  int _sequence = 0;

  /// Restores remembered torrents once for this engine instance.
  Future<void> restore() => _restoring ??= _restore();

  Future<void> _restore() async {
    final entries = await _load();
    for (final entry in entries) {
      try {
        final selection = entry.selectedFiles;
        final id = switch (entry.source) {
          // A magnet with a saved selection must run until its metadata is
          // available; stop-when-ready pauses magnets before metadata can be
          // fetched. The selection is applied and the saved pause restored as
          // soon as metadata arrives.
          SavedTorrentSource.magnet => await _engine.addMagnet(
            entry.value,
            savePath: entry.savePath,
            startPaused: selection == null && entry.paused,
          ),
          // `.torrent` files already have metadata, so stop-when-ready can
          // verify existing data and pause before transferring payload.
          SavedTorrentSource.torrentFile => await _engine.addTorrentFile(
            entry.value,
            savePath: entry.savePath,
            startPaused: selection == null && entry.paused,
            stopWhenReady: selection != null,
          ),
        };
        _keysByTorrentId[id] = entry.key;
        _restoredTorrentIds.add(id);
        if (selection != null) {
          _selectionsByTorrentId[id] = selection;
          unawaited(_applySavedSelectionWhenReady(id, entry));
        }
      } catch (error) {
        debugPrint(
          '[NitroTorrent] Could not restore saved torrent ${entry.key}: $error',
        );
      }
    }
  }

  /// Applies a restored file selection once the engine knows the file list.
  ///
  /// Does not block restoring other torrents; magnet metadata can take a
  /// while to arrive.
  Future<void> _applySavedSelectionWhenReady(
    int torrentId,
    SavedTorrentEntry entry,
  ) async {
    final selected = entry.selectedFiles;
    if (selected == null) return;
    if (!await waitForTorrentMetadata(_engine, torrentId)) return;
    try {
      final files = await _engine.getTorrentFiles(torrentId);
      final priorities = buildFilePriorities(files, selected);
      if (priorities == null) return;
      // setFilePriorities resumes the torrent, so re-apply a saved pause.
      await _engine.setFilePriorities(torrentId, priorities);
      if (entry.paused) await _engine.pauseTorrent(torrentId);
    } catch (error) {
      debugPrint(
        '[NitroTorrent] Could not restore file selection for '
        '${entry.key}: $error',
      );
    }
  }

  Future<void> recordMagnetAdded({
    required int torrentId,
    required String magnetUri,
    required String savePath,
    Set<int>? selectedFiles,
  }) async {
    final entries = await _load();
    final key = _newKey();
    entries.add(
      SavedTorrentEntry(
        key: key,
        source: SavedTorrentSource.magnet,
        value: magnetUri,
        savePath: savePath,
        selectedFiles: _normalizeSelection(selectedFiles),
      ),
    );
    _keysByTorrentId[torrentId] = key;
    _storeSelection(torrentId, selectedFiles);
    await _persist(entries);
  }

  Future<void> recordTorrentFileAdded({
    required int torrentId,
    required String sourcePath,
    required String savePath,
    Set<int>? selectedFiles,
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
        selectedFiles: _normalizeSelection(selectedFiles),
      ),
    );
    _keysByTorrentId[torrentId] = key;
    _storeSelection(torrentId, selectedFiles);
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

  /// Remembers which files the user wants for [torrentId]; null means all.
  Future<void> setSelectedFiles(int torrentId, Set<int>? selectedFiles) async {
    _storeSelection(torrentId, selectedFiles);
    final key = _keysByTorrentId[torrentId];
    if (key == null) return;
    final entries = await _load();
    final index = entries.indexWhere((entry) => entry.key == key);
    if (index < 0) return;
    final normalized = _normalizeSelection(selectedFiles);
    if (setEquals(entries[index].selectedFiles, normalized)) return;
    final old = entries[index];
    entries[index] = SavedTorrentEntry(
      key: old.key,
      source: old.source,
      value: old.value,
      savePath: old.savePath,
      paused: old.paused,
      selectedFiles: normalized,
    );
    await _persist(entries);
  }

  /// The saved file selection for [torrentId], or null when every file is
  /// wanted.
  Set<int>? selectionFor(int torrentId) => _selectionsByTorrentId[torrentId];

  /// All selections remembered for restored torrents, keyed by torrent id.
  Map<int, Set<int>> get selectionsByTorrentId =>
      Map<int, Set<int>>.unmodifiable(_selectionsByTorrentId);

  /// Torrent ids restored from storage for this engine session.
  Set<int> get restoredTorrentIds => Set<int>.unmodifiable(_restoredTorrentIds);

  Future<void> forgetTorrent(int torrentId) async {
    final key = _keysByTorrentId.remove(torrentId);
    _restoredTorrentIds.remove(torrentId);
    _selectionsByTorrentId.remove(torrentId);
    if (key == null) return;
    final entries = await _load();
    final before = entries.length;
    entries.removeWhere((entry) => entry.key == key);
    if (entries.length != before) await _persist(entries);
  }

  Set<int>? _normalizeSelection(Set<int>? selectedFiles) {
    if (selectedFiles == null || selectedFiles.isEmpty) return null;
    return Set<int>.unmodifiable(selectedFiles);
  }

  void _storeSelection(int torrentId, Set<int>? selectedFiles) {
    final normalized = _normalizeSelection(selectedFiles);
    if (normalized == null) {
      _selectionsByTorrentId.remove(torrentId);
    } else {
      _selectionsByTorrentId[torrentId] = normalized;
    }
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
