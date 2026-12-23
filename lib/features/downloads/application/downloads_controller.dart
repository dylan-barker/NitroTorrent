import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_preferences_controller.dart';
import '../../../data/torrent_engine/engine_probe.dart'
    show torrentEngineProvider;
import '../../../data/torrent_engine/torrent_engine.dart';
import 'torrent_session_service.dart';

/// Owns the engine session used by the Downloads list.
///
/// Initializes the session for the saved download folder, mirrors engine
/// snapshots into Riverpod state and forwards add requests to the adapter.
class DownloadsController extends AsyncNotifier<Map<int, TorrentSnapshot>> {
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
    await ref.read(torrentSessionServiceProvider).restore();
    if (!ref.mounted) return engine.currentTorrents;

    final subscription = engine.snapshots.listen(
      (torrents) {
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
      unawaited(subscription.cancel());
    });

    return engine.currentTorrents;
  }

  /// Adds [magnetUri] to the running session, using the saved download folder.
  Future<int> addMagnet(String magnetUri) async {
    await future;
    final link = magnetUri.trim();
    final savePath = _savePath();
    final id = await ref
        .read(torrentEngineProvider)
        .addMagnet(link, savePath: savePath);
    await ref
        .read(torrentSessionServiceProvider)
        .recordMagnetAdded(torrentId: id, magnetUri: link, savePath: savePath);
    return id;
  }

  /// Adds the `.torrent` file at [filePath] to the running session.
  Future<int> addTorrentFile(String filePath) async {
    await future;
    final path = filePath.trim();
    final savePath = _savePath();
    final id = await ref
        .read(torrentEngineProvider)
        .addTorrentFile(path, savePath: savePath);
    await ref
        .read(torrentSessionServiceProvider)
        .recordTorrentFileAdded(
          torrentId: id,
          sourcePath: path,
          savePath: savePath,
        );
    return id;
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
        await engine.removeTorrent(id, deleteFiles: deleteFiles);
        await ref.read(torrentSessionServiceProvider).forgetTorrent(id);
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
