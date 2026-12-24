import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_preferences_controller.dart';
import '../../../data/torrent_engine/engine_probe.dart'
    show torrentEngineProvider;
import '../../../data/torrent_engine/torrent_engine.dart';
import 'file_selection.dart';
import 'torrent_metadata.dart';
import 'torrent_session_service.dart';

/// Owns the engine session used by the Downloads list.
///
/// Initializes the session for the saved download folder, mirrors engine
/// snapshots into Riverpod state and forwards add requests to the adapter.
class DownloadsController extends AsyncNotifier<Map<int, TorrentSnapshot>> {
  /// Magnet torrents added from the add flow that are still waiting for the
  /// user to choose files. They must run unpaused to fetch metadata, and are
  /// paused as soon as metadata arrives so payload data does not download
  /// while the picker is open.
  final Set<int> _pendingMagnetIds = <int>{};

  @override
  Future<Map<int, TorrentSnapshot>> build() async {
    final engine = ref.watch(torrentEngineProvider);
    final directory = ref.watch(
      appPreferencesProvider.select(
        (preferences) => preferences.downloadDirectory,
      ),
    );
    if (directory == null || directory.trim().isEmpty) {
      throw const TorrentEngineException(
        TorrentEngineErrorKind.invalidConfiguration,
        'No download folder is set. Choose a folder in Settings.',
      );
    }

    final preferences = ref.read(appPreferencesProvider);
    await engine.initialize(
      TorrentEngineConfig(
        downloadDirectory: directory,
        downloadLimitBps: preferences.downloadLimitBps,
        uploadLimitBps: preferences.uploadLimitBps,
      ),
    );
    final session = ref.read(torrentSessionServiceProvider);
    await session.restore();
    if (!ref.mounted) return engine.currentTorrents;
    ref
        .read(torrentFileSelectionProvider.notifier)
        .hydrate(session.selectionsByTorrentId);

    final subscription = engine.snapshots.listen(
      (torrents) {
        _pausePendingMagnetsOnMetadata(engine, torrents);
        if (ref.mounted) state = AsyncData(torrents);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!ref.mounted) return;
        final mapped = error is TorrentEngineException
            ? error
            : TorrentEngineException(
                TorrentEngineErrorKind.streamFailed,
                'The torrent engine stopped sending updates.',
                cause: error,
              );
        state = AsyncError<Map<int, TorrentSnapshot>>(mapped, stackTrace);
      },
    );
    ref.onDispose(() {
      _pendingMagnetIds.clear();
      unawaited(subscription.cancel());
    });

    return engine.currentTorrents;
  }

  /// Adds [magnetUri] so metadata is fetched, then pauses it once the file
  /// list is known so nothing downloads before the user chooses files. The
  /// torrent is not remembered until [confirmMagnetAdded].
  Future<int> addMagnetPending(String magnetUri) async {
    await future;
    final engine = ref.read(torrentEngineProvider);
    // `stopWhenReady` cannot be used for magnets: libtorrent treats fetching
    // metadata as a downloading state and pauses before any metadata arrives.
    final id = await engine.addMagnet(magnetUri.trim(), savePath: _savePath());
    _pendingMagnetIds.add(id);
    _pausePendingMagnetIfReady(engine, id, engine.currentTorrents[id]);
    return id;
  }

  void _pausePendingMagnetsOnMetadata(
    TorrentEngine engine,
    Map<int, TorrentSnapshot> torrents,
  ) {
    if (_pendingMagnetIds.isEmpty) return;
    for (final id in _pendingMagnetIds.toList()) {
      _pausePendingMagnetIfReady(engine, id, torrents[id]);
    }
  }

  void _pausePendingMagnetIfReady(
    TorrentEngine engine,
    int id,
    TorrentSnapshot? snapshot,
  ) {
    if (snapshot == null || !snapshot.hasMetadata) return;
    if (!_pendingMagnetIds.remove(id)) return;
    if (snapshot.isPaused) return;
    unawaited(
      engine.pauseTorrent(id).catchError((Object error) {
        debugPrint('[NitroTorrent] Could not pause pending magnet $id: $error');
      }),
    );
  }

  /// Adds the `.torrent` file at [filePath] paused so nothing downloads before
  /// the user chooses files. The torrent is not remembered until
  /// [confirmTorrentFileAdded].
  Future<int> addTorrentFilePending(String filePath) async {
    await future;
    return ref
        .read(torrentEngineProvider)
        .addTorrentFile(
          filePath.trim(),
          savePath: _savePath(),
          startPaused: true,
        );
  }

  /// Forgets a torrent that was added but cancelled before file selection.
  Future<void> cancelPendingTorrent(int id) => _control((engine) async {
    _pendingMagnetIds.remove(id);
    await engine.removeTorrent(id, deleteFiles: false);
    await ref.read(torrentSessionServiceProvider).forgetTorrent(id);
    ref.read(torrentFileSelectionProvider.notifier).clear(id);
  });

  /// Applies [priorities] and remembers an added magnet with its selection.
  Future<void> confirmMagnetAdded({
    required int id,
    required String magnetUri,
    required List<int> priorities,
    Set<int>? selectedFiles,
  }) async {
    _pendingMagnetIds.remove(id);
    await _control((engine) => engine.setFilePriorities(id, priorities));
    await ref
        .read(torrentSessionServiceProvider)
        .recordMagnetAdded(
          torrentId: id,
          magnetUri: magnetUri.trim(),
          savePath: _savePath(),
          selectedFiles: selectedFiles,
        );
    ref
        .read(torrentFileSelectionProvider.notifier)
        .setSelection(id, selectedFiles);
  }

  /// Remembers an added magnet for every file without waiting for metadata.
  ///
  /// Clears stop-when-ready as soon as the file list is known so the torrent
  /// downloads every file.
  Future<void> confirmMagnetDownloadAllPending({
    required int id,
    required String magnetUri,
  }) async {
    _pendingMagnetIds.remove(id);
    await ref
        .read(torrentSessionServiceProvider)
        .recordMagnetAdded(
          torrentId: id,
          magnetUri: magnetUri.trim(),
          savePath: _savePath(),
          selectedFiles: null,
        );
    ref.read(torrentFileSelectionProvider.notifier).setSelection(id, null);
    final engine = ref.read(torrentEngineProvider);
    unawaited(_applyAllFilesWhenReady(engine, id));
  }

  Future<void> _applyAllFilesWhenReady(TorrentEngine engine, int id) async {
    if (!await waitForTorrentMetadata(engine, id)) return;
    try {
      final files = await engine.getTorrentFiles(id);
      final priorities = buildFilePriorities(files, <int>{
        for (final file in files) file.index,
      });
      if (priorities == null) return;
      await engine.setFilePriorities(id, priorities);
    } catch (error) {
      debugPrint(
        '[NitroTorrent] Could not start downloading all files for torrent '
        '$id: $error',
      );
    }
  }

  /// Applies [priorities] and remembers an added `.torrent` file.
  Future<void> confirmTorrentFileAdded({
    required int id,
    required String sourcePath,
    required List<int> priorities,
    Set<int>? selectedFiles,
  }) async {
    await _control((engine) => engine.setFilePriorities(id, priorities));
    await ref
        .read(torrentSessionServiceProvider)
        .recordTorrentFileAdded(
          torrentId: id,
          sourcePath: sourcePath.trim(),
          savePath: _savePath(),
          selectedFiles: selectedFiles,
        );
    ref
        .read(torrentFileSelectionProvider.notifier)
        .setSelection(id, selectedFiles);
  }

  /// Changes which files download for an existing torrent.
  Future<void> updateFileSelection({
    required int id,
    required List<int> priorities,
    Set<int>? selectedFiles,
  }) async {
    await _control((engine) => engine.setFilePriorities(id, priorities));
    await ref
        .read(torrentSessionServiceProvider)
        .setSelectedFiles(id, selectedFiles);
    ref
        .read(torrentFileSelectionProvider.notifier)
        .setSelection(id, selectedFiles);
  }

  /// Pauses or resumes [id] through the running engine session.
  Future<void> pauseTorrent(int id) => _control((engine) async {
    await engine.pauseTorrent(id);
    await ref.read(torrentSessionServiceProvider).setPaused(id, paused: true);
  });

  Future<void> resumeTorrent(int id) => _control((engine) async {
    await engine.resumeTorrent(id);
    await ref.read(torrentSessionServiceProvider).setPaused(id, paused: false);
  });

  Future<void> recheckTorrent(int id) =>
      _control((engine) => engine.recheckTorrent(id));

  /// Removes [id]; [deleteFiles] is forwarded exactly as chosen by the user.
  Future<void> removeTorrent(int id, {required bool deleteFiles}) =>
      _control((engine) async {
        _pendingMagnetIds.remove(id);
        await engine.removeTorrent(id, deleteFiles: deleteFiles);
        await ref.read(torrentSessionServiceProvider).forgetTorrent(id);
        ref.read(torrentFileSelectionProvider.notifier).clear(id);
      });

  /// Lists the files of [id] from the running engine session.
  Future<List<TorrentFile>> getTorrentFiles(int id) =>
      _control((engine) => engine.getTorrentFiles(id));

  Future<T> _control<T>(Future<T> Function(TorrentEngine engine) action) async {
    await future;
    return action(ref.read(torrentEngineProvider));
  }

  String _savePath() {
    final directory = ref.read(appPreferencesProvider).downloadDirectory;
    if (directory == null || directory.trim().isEmpty) {
      throw const TorrentEngineException(
        TorrentEngineErrorKind.invalidConfiguration,
        'No download folder is set. Choose a folder in Settings.',
      );
    }
    return directory;
  }
}

final downloadsControllerProvider =
    AsyncNotifierProvider<DownloadsController, Map<int, TorrentSnapshot>>(
      DownloadsController.new,
      // Failures surface in the UI with an explicit retry; automatic background
      // retries would repeatedly try to start the native session.
      retry: (retryCount, error) => null,
    );

/// Files of one torrent, loaded when the details screen has metadata.
final torrentFilesProvider = FutureProvider.autoDispose
    .family<List<TorrentFile>, int>((ref, id) {
      final controller = ref.watch(downloadsControllerProvider.notifier);
      return controller.getTorrentFiles(id);
    }, retry: (retryCount, error) => null);

/// App-owned file selections, keyed by torrent id. A missing id means every
/// file is wanted. The engine has no getter for priorities, so the app keeps
/// this state and persists it in the torrent session.
class TorrentFileSelectionController extends Notifier<Map<int, Set<int>>> {
  @override
  Map<int, Set<int>> build() => const <int, Set<int>>{};

  void hydrate(Map<int, Set<int>> selections) {
    if (selections.isEmpty) return;
    state = Map<int, Set<int>>.unmodifiable(<int, Set<int>>{
      ...state,
      for (final entry in selections.entries)
        entry.key: Set<int>.unmodifiable(entry.value),
    });
  }

  void setSelection(int torrentId, Set<int>? selectedFiles) {
    final next = Map<int, Set<int>>.of(state);
    if (selectedFiles == null) {
      next.remove(torrentId);
    } else {
      next[torrentId] = Set<int>.unmodifiable(selectedFiles);
    }
    state = Map<int, Set<int>>.unmodifiable(next);
  }

  void clear(int torrentId) {
    if (!state.containsKey(torrentId)) return;
    final next = Map<int, Set<int>>.of(state)..remove(torrentId);
    state = Map<int, Set<int>>.unmodifiable(next);
  }
}

final torrentFileSelectionProvider =
    NotifierProvider<TorrentFileSelectionController, Map<int, Set<int>>>(
      TorrentFileSelectionController.new,
    );

/// One torrent's selected file indexes, or null when every file is wanted.
final torrentSelectedFilesProvider = Provider.autoDispose
    .family<Set<int>?, int>((ref, id) {
      return ref.watch(torrentFileSelectionProvider)[id];
    });
