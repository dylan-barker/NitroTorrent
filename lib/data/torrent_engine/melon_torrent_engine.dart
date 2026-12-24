import 'dart:async';

import 'package:melon_libtorrent/melon_libtorrent.dart';

import 'torrent_engine.dart';
import 'torrent_identity.dart';
import 'torrent_input.dart';

/// Seam over the concrete libtorrent package so the adapter can be tested
/// without loading native code.
abstract interface class MelonEngineBackend {
  Stream<Map<int, TorrentInfo>> get torrentUpdates;

  Map<int, TorrentInfo> get torrents;

  String get libraryVersion;

  Future<void> initialize({
    required String defaultSavePath,
    required Duration pollInterval,
    required int downloadLimitBps,
    required int uploadLimitBps,
  });

  int addMagnet(
    String magnetUri,
    String? savePath, {
    bool startPaused = false,
    bool stopWhenReady = false,
  });

  int addTorrentFile(
    String filePath,
    String? savePath, {
    bool startPaused = false,
    bool stopWhenReady = false,
  });

  void setDownloadLimit(int bytesPerSecond);

  void setUploadLimit(int bytesPerSecond);

  void pauseTorrent(int id);

  void resumeTorrent(int id);

  void recheckTorrent(int id);

  void removeTorrent(int id, {required bool deleteFiles});

  List<FileInfo> getFiles(int id);

  void setFilePriorities(int torrentId, List<int> priorities);

  Future<void> dispose();
}

typedef MelonEngineBackendFactory = MelonEngineBackend Function();

/// Torrent engine adapter backed by `melon_libtorrent`.
///
/// Owns one session: initialization is shared, updates are mapped into
/// [TorrentSnapshot] values, and shutdown cancels the subscription and
/// destroys the session without deleting downloaded files.
class MelonTorrentEngine implements TorrentEngine {
  MelonTorrentEngine({MelonEngineBackendFactory? backendFactory})
    : _backendFactory = backendFactory ?? _createBackend;

  final MelonEngineBackendFactory _backendFactory;

  MelonEngineBackend? _backend;
  // Cancelled in shutdown(), including when initialization fails.
  // ignore: cancel_subscriptions
  StreamSubscription<Map<int, TorrentInfo>>? _subscription;
  StreamController<Map<int, TorrentSnapshot>>? _updates;
  Future<TorrentSessionInfo>? _initializing;
  Future<void>? _shuttingDown;
  TorrentSessionInfo? _session;
  Map<int, TorrentSnapshot> _torrents = const <int, TorrentSnapshot>{};
  final Set<String> _torrentIdentities = <String>{};
  final Map<int, Set<String>> _identitiesByTorrentId = <int, Set<String>>{};
  final Map<int, String> _savePathsByTorrentId = <int, String>{};
  bool _initialized = false;

  static MelonEngineBackend _createBackend() => _MelonLibtorrentBackend();

  static StreamController<Map<int, TorrentSnapshot>> _createUpdates() {
    return StreamController<Map<int, TorrentSnapshot>>.broadcast();
  }

  @override
  bool get isInitialized => _initialized;

  @override
  Stream<Map<int, TorrentSnapshot>> get snapshots =>
      _updates?.stream ?? const Stream<Map<int, TorrentSnapshot>>.empty();

  @override
  Map<int, TorrentSnapshot> get currentTorrents =>
      Map<int, TorrentSnapshot>.unmodifiable(_torrents);

  @override
  Future<TorrentSessionInfo> initialize(TorrentEngineConfig config) {
    final session = _session;
    if (_initialized && session != null) {
      return Future<TorrentSessionInfo>.value(session);
    }

    final pending = _initializing;
    if (pending != null) return pending;

    final shuttingDown = _shuttingDown;
    final future = shuttingDown == null
        ? _initialize(config)
        : _initializeAfterShutdown(shuttingDown, config);
    _initializing = future;
    return future.whenComplete(() {
      if (identical(_initializing, future)) _initializing = null;
    });
  }

  @override
  Future<int> addMagnet(
    String magnetUri, {
    String? savePath,
    bool startPaused = false,
    bool stopWhenReady = false,
  }) {
    final link = magnetUri.trim();
    final validationError = magnetLinkValidationError(link);
    if (validationError != null) {
      return Future<int>.error(
        TorrentEngineException(
          TorrentEngineErrorKind.invalidInput,
          validationError,
        ),
      );
    }
    return _add(
      identityKeys: magnetIdentityKeys(link),
      savePath: savePath,
      failureMessage: 'The magnet link could not be added.',
      add: (backend, path) => backend.addMagnet(
        link,
        path,
        startPaused: startPaused,
        stopWhenReady: stopWhenReady,
      ),
    );
  }

  @override
  Future<int> addTorrentFile(
    String filePath, {
    String? savePath,
    bool startPaused = false,
    bool stopWhenReady = false,
  }) async {
    final path = filePath.trim();
    final validationError = torrentFileValidationError(path);
    if (validationError != null) {
      throw TorrentEngineException(
        TorrentEngineErrorKind.invalidInput,
        validationError,
      );
    }
    final identityKeys = await _fileIdentityKeys(path);
    return _add(
      identityKeys: identityKeys,
      savePath: savePath,
      failureMessage: 'The torrent file could not be added.',
      add: (backend, saveDirectory) => backend.addTorrentFile(
        path,
        saveDirectory,
        startPaused: startPaused,
        stopWhenReady: stopWhenReady,
      ),
    );
  }

  @override
  Future<void> applySpeedLimits({
    required int downloadLimitBps,
    required int uploadLimitBps,
  }) async {
    if (downloadLimitBps < 0 || uploadLimitBps < 0) {
      throw const TorrentEngineException(
        TorrentEngineErrorKind.invalidConfiguration,
        'Speed limits cannot be negative.',
      );
    }
    final backend = _requireBackend();
    try {
      backend.setDownloadLimit(downloadLimitBps);
      backend.setUploadLimit(uploadLimitBps);
    } catch (error) {
      if (error is TorrentEngineException) rethrow;
      throw TorrentEngineException(
        TorrentEngineErrorKind.settingsFailed,
        'The speed limits could not be applied to the engine.',
        cause: error,
      );
    }
  }

  Future<List<String>> _fileIdentityKeys(String path) async {
    try {
      return await torrentFileIdentityKeys(path);
    } catch (_) {
      // The engine reports unreadable or malformed files with its own error.
      return const <String>[];
    }
  }

  @override
  Future<void> pauseTorrent(int id) {
    return _control(
      failureMessage: 'The torrent could not be paused.',
      action: (backend) => backend.pauseTorrent(id),
    );
  }

  @override
  Future<void> resumeTorrent(int id) {
    return _control(
      failureMessage: 'The torrent could not be resumed.',
      action: (backend) => backend.resumeTorrent(id),
    );
  }

  @override
  Future<void> recheckTorrent(int id) {
    return _control(
      failureMessage: 'The torrent could not be checked again.',
      action: (backend) => backend.recheckTorrent(id),
    );
  }

  @override
  Future<void> removeTorrent(int id, {required bool deleteFiles}) async {
    final backend = _requireBackend();
    try {
      backend.removeTorrent(id, deleteFiles: deleteFiles);
    } catch (error) {
      throw _controlFailure('The torrent could not be removed.', error);
    }
    final identities = _identitiesByTorrentId.remove(id);
    if (identities != null) _torrentIdentities.removeAll(identities);
    _savePathsByTorrentId.remove(id);
  }

  @override
  Future<List<TorrentFile>> getTorrentFiles(int id) async {
    final backend = _requireBackend();
    try {
      final files = backend.getFiles(id);
      return List<TorrentFile>.unmodifiable(files.map(mapMelonFileInfo));
    } catch (error) {
      if (error is TorrentEngineException) rethrow;
      throw TorrentEngineException(
        TorrentEngineErrorKind.filesFailed,
        'The torrent’s files could not be read.',
        cause: error,
      );
    }
  }

  @override
  Future<void> setFilePriorities(int id, List<int> priorities) async {
    if (priorities.isEmpty) {
      throw const TorrentEngineException(
        TorrentEngineErrorKind.invalidInput,
        'Choose at least one file to download.',
      );
    }
    if (priorities.any((priority) => priority < 0)) {
      throw const TorrentEngineException(
        TorrentEngineErrorKind.invalidInput,
        'File priorities cannot be negative.',
      );
    }
    await _control(
      failureMessage: 'The file selection could not be applied.',
      kind: TorrentEngineErrorKind.filesFailed,
      action: (backend) => backend.setFilePriorities(id, priorities),
    );
  }

  Future<void> _control({
    required String failureMessage,
    required void Function(MelonEngineBackend backend) action,
    TorrentEngineErrorKind kind = TorrentEngineErrorKind.controlFailed,
  }) async {
    final backend = _requireBackend();
    try {
      action(backend);
    } catch (error) {
      if (error is TorrentEngineException) rethrow;
      throw TorrentEngineException(kind, failureMessage, cause: error);
    }
  }

  MelonEngineBackend _requireBackend() {
    final backend = _backend;
    if (!_initialized || backend == null || _session == null) {
      throw const TorrentEngineException(
        TorrentEngineErrorKind.notInitialized,
        'The torrent engine is not running.',
      );
    }
    return backend;
  }

  TorrentEngineException _controlFailure(String message, Object cause) {
    if (cause is TorrentEngineException) return cause;
    return TorrentEngineException(
      TorrentEngineErrorKind.controlFailed,
      message,
      cause: cause,
    );
  }

  Future<int> _add({
    required List<String> identityKeys,
    required String? savePath,
    required String failureMessage,
    required int Function(MelonEngineBackend backend, String savePath) add,
  }) async {
    final backend = _backend;
    final session = _session;
    if (!_initialized || backend == null || session == null) {
      throw const TorrentEngineException(
        TorrentEngineErrorKind.notInitialized,
        'The torrent engine is not running.',
      );
    }

    if (identityKeys.any(_torrentIdentities.contains)) {
      throw const TorrentEngineException(
        TorrentEngineErrorKind.duplicateTorrent,
        'That torrent is already in the download list.',
      );
    }

    final target = (savePath ?? session.downloadDirectory).trim();
    if (target.isEmpty) {
      throw const TorrentEngineException(
        TorrentEngineErrorKind.invalidConfiguration,
        'A download folder is required to add a torrent.',
      );
    }

    _torrentIdentities.addAll(identityKeys);
    final int id;
    try {
      id = add(backend, target);
    } catch (error) {
      _torrentIdentities.removeAll(identityKeys);
      if (error is TorrentEngineException) rethrow;
      final detail = error.toString().toLowerCase();
      if (detail.contains('duplicate') || detail.contains('already')) {
        throw TorrentEngineException(
          TorrentEngineErrorKind.duplicateTorrent,
          'That torrent is already in the download list.',
          cause: error,
        );
      }
      throw TorrentEngineException(
        TorrentEngineErrorKind.addFailed,
        failureMessage,
        cause: error,
      );
    }
    if (id < 0) {
      _torrentIdentities.removeAll(identityKeys);
      throw TorrentEngineException(
        TorrentEngineErrorKind.addFailed,
        failureMessage,
      );
    }
    _identitiesByTorrentId[id] = identityKeys.toSet();
    _savePathsByTorrentId[id] = target;
    return id;
  }

  Future<TorrentSessionInfo> _initializeAfterShutdown(
    Future<void> shutdown,
    TorrentEngineConfig config,
  ) async {
    try {
      await shutdown;
    } catch (_) {
      // A failed shutdown still released local state; try starting again.
    }
    return _initialize(config);
  }

  Future<TorrentSessionInfo> _initialize(TorrentEngineConfig config) async {
    final downloadDirectory = config.downloadDirectory.trim();
    if (downloadDirectory.isEmpty) {
      throw const TorrentEngineException(
        TorrentEngineErrorKind.invalidConfiguration,
        'A download folder is required to start the torrent engine.',
      );
    }
    if (config.pollInterval <= Duration.zero) {
      throw const TorrentEngineException(
        TorrentEngineErrorKind.invalidConfiguration,
        'The engine poll interval must be greater than zero.',
      );
    }
    if (config.downloadLimitBps < 0 || config.uploadLimitBps < 0) {
      throw const TorrentEngineException(
        TorrentEngineErrorKind.invalidConfiguration,
        'Speed limits cannot be negative.',
      );
    }

    final backend = _backendFactory();
    var backendStarted = false;
    try {
      await backend.initialize(
        defaultSavePath: downloadDirectory,
        pollInterval: config.pollInterval,
        downloadLimitBps: config.downloadLimitBps,
        uploadLimitBps: config.uploadLimitBps,
      );
      backendStarted = true;

      final torrents = _mapTorrents(backend.torrents);
      final session = TorrentSessionInfo(
        libraryVersion: backend.libraryVersion,
        downloadDirectory: downloadDirectory,
      );

      _initialized = true;
      _backend = backend;
      _session = session;
      _torrents = torrents;
      _torrentIdentities.clear();
      _identitiesByTorrentId.clear();
      _savePathsByTorrentId.clear();
      _updates = _createUpdates();
      _subscription = backend.torrentUpdates.listen(
        _handleUpdate,
        onError: _handleStreamError,
        onDone: _handleStreamDone,
      );

      _updates!.add(torrents);
      return session;
    } catch (error) {
      _initialized = false;
      _backend = null;
      _session = null;
      _torrents = const <int, TorrentSnapshot>{};
      _torrentIdentities.clear();
      _identitiesByTorrentId.clear();
      _savePathsByTorrentId.clear();
      final controller = _updates;
      _updates = null;
      final subscription = _subscription;
      _subscription = null;
      await subscription?.cancel();
      await controller?.close();
      if (backendStarted) {
        try {
          await backend.dispose();
        } catch (_) {
          // The original initialization error is the one worth reporting.
        }
      }
      if (error is TorrentEngineException) rethrow;
      throw TorrentEngineException(
        TorrentEngineErrorKind.initializationFailed,
        'The torrent engine could not be started.',
        cause: error,
      );
    }
  }

  void _handleUpdate(Map<int, TorrentInfo> updates) {
    if (!_initialized) return;
    final mapped = _mapTorrents(updates);
    _torrents = mapped;
    _updates?.add(mapped);
  }

  void _handleStreamError(Object error, StackTrace stackTrace) {
    _updates?.addError(
      TorrentEngineException(
        TorrentEngineErrorKind.streamFailed,
        'The torrent engine stopped sending updates.',
        cause: error,
      ),
      stackTrace,
    );
  }

  void _handleStreamDone() {
    if (!_initialized) return;
    _updates?.addError(
      const TorrentEngineException(
        TorrentEngineErrorKind.streamFailed,
        'The torrent engine stopped sending updates.',
      ),
    );
  }

  @override
  Future<void> shutdown() {
    final inProgress = _shuttingDown;
    if (inProgress != null) return inProgress;
    final future = _shutdown();
    _shuttingDown = future;
    return future.whenComplete(() {
      if (identical(_shuttingDown, future)) _shuttingDown = null;
    });
  }

  Future<void> _shutdown() async {
    final pending = _initializing;
    if (pending != null) {
      try {
        await pending;
      } catch (_) {
        // A failed initialization has no session to shut down.
        _initializing = null;
        return;
      }
      _initializing = null;
    }

    if (!_initialized) return;

    final backend = _backend;
    final subscription = _subscription;
    final controller = _updates;

    _initialized = false;
    _backend = null;
    _session = null;
    _subscription = null;
    _updates = null;
    _torrents = const <int, TorrentSnapshot>{};
    _torrentIdentities.clear();
    _identitiesByTorrentId.clear();
    _savePathsByTorrentId.clear();

    Object? failure;
    try {
      await subscription?.cancel();
    } catch (error) {
      failure ??= error;
    }
    if (backend != null) {
      try {
        await backend.dispose();
      } catch (error) {
        failure ??= error;
      }
    }
    try {
      await controller?.close();
    } catch (error) {
      failure ??= error;
    }

    if (failure != null) {
      throw TorrentEngineException(
        TorrentEngineErrorKind.shutdownFailed,
        'The torrent engine could not be shut down cleanly.',
        cause: failure,
      );
    }
  }

  Map<int, TorrentSnapshot> _mapTorrents(Map<int, TorrentInfo> torrents) {
    return Map<int, TorrentSnapshot>.unmodifiable(<int, TorrentSnapshot>{
      for (final entry in torrents.entries)
        entry.key: mapMelonTorrentInfo(
          entry.value,
          fallbackSavePath: _savePathsByTorrentId[entry.key],
        ),
    });
  }
}

/// Maps one native torrent snapshot into the app-owned model.
TorrentSnapshot mapMelonTorrentInfo(
  TorrentInfo info, {
  String? fallbackSavePath,
}) {
  final error = info.errorMsg.trim();
  final nativeSavePath = info.savePath.trim();
  return TorrentSnapshot(
    id: info.id,
    name: info.name,
    savePath: nativeSavePath.isEmpty
        ? (fallbackSavePath?.trim() ?? '')
        : info.savePath,
    status: mapMelonTorrentStatus(info),
    progress: info.progress.clamp(0.0, 1.0).toDouble(),
    downloadedBytes: info.totalDone,
    totalBytes: info.totalWanted,
    uploadedBytes: info.totalUploaded,
    downloadRateBps: info.downloadRate,
    uploadRateBps: info.uploadRate,
    peers: info.numPeers,
    seeds: info.numSeeds,
    knownPeers: info.knownPeers,
    trackerCount: info.trackerCount,
    workingTrackers: info.workingTrackers,
    failedTrackers: info.failedTrackers,
    dhtNodes: info.dhtNodes < 0 ? null : info.dhtNodes,
    errorMessage: error.isEmpty ? null : error,
    hasMetadata: info.hasMetadata,
    isPaused: info.isPaused,
    isComplete: info.isFinished,
  );
}

/// Maps one native file entry into the app-owned model.
TorrentFile mapMelonFileInfo(FileInfo info) {
  return TorrentFile(
    index: info.index,
    name: info.name,
    path: info.path,
    size: info.size,
    downloadedBytes: info.downloadedBytes,
  );
}

/// Maps the native state and flags into one app-level [TorrentStatus].
TorrentStatus mapMelonTorrentStatus(TorrentInfo info) {
  if (info.state == TorrentState.error || info.errorMsg.trim().isNotEmpty) {
    return TorrentStatus.error;
  }
  if (info.isPaused) return TorrentStatus.paused;

  return switch (info.state) {
    TorrentState.checkingFiles ||
    TorrentState.checkingResume ||
    TorrentState.allocating => TorrentStatus.checking,
    TorrentState.downloadingMetadata => TorrentStatus.fetchingMetadata,
    TorrentState.downloading => TorrentStatus.downloading,
    TorrentState.finished => TorrentStatus.completed,
    TorrentState.seeding => TorrentStatus.seeding,
    TorrentState.error => TorrentStatus.error,
    TorrentState.unknown => TorrentStatus.unknown,
  };
}

class _MelonLibtorrentBackend implements MelonEngineBackend {
  @override
  Future<void> initialize({
    required String defaultSavePath,
    required Duration pollInterval,
    required int downloadLimitBps,
    required int uploadLimitBps,
  }) {
    if (MelonLibtorrent.isInitialized) return Future<void>.value();
    return MelonLibtorrent.init(
      defaultSavePath: defaultSavePath,
      pollInterval: pollInterval,
      downloadLimit: downloadLimitBps,
      uploadLimit: uploadLimitBps,
      userAgent: 'NitroTorrent/1.0.0',
      fetchTrackers: false,
    );
  }

  @override
  int addMagnet(
    String magnetUri,
    String? savePath, {
    bool startPaused = false,
    bool stopWhenReady = false,
  }) {
    return MelonLibtorrent.instance.addMagnet(
      magnetUri,
      savePath,
      false,
      startPaused,
      stopWhenReady,
    );
  }

  @override
  int addTorrentFile(
    String filePath,
    String? savePath, {
    bool startPaused = false,
    bool stopWhenReady = false,
  }) {
    return MelonLibtorrent.instance.addTorrentFile(
      filePath,
      savePath,
      false,
      startPaused,
      stopWhenReady,
    );
  }

  @override
  void setDownloadLimit(int bytesPerSecond) {
    MelonLibtorrent.instance.setDownloadLimit(bytesPerSecond);
  }

  @override
  void setUploadLimit(int bytesPerSecond) {
    MelonLibtorrent.instance.setUploadLimit(bytesPerSecond);
  }

  @override
  void pauseTorrent(int id) => MelonLibtorrent.instance.pauseTorrent(id);

  @override
  void resumeTorrent(int id) => MelonLibtorrent.instance.resumeTorrent(id);

  @override
  void recheckTorrent(int id) => MelonLibtorrent.instance.recheckTorrent(id);

  @override
  void removeTorrent(int id, {required bool deleteFiles}) {
    MelonLibtorrent.instance.removeTorrent(id, deleteFiles: deleteFiles);
  }

  @override
  List<FileInfo> getFiles(int id) => MelonLibtorrent.instance.getFiles(id);

  @override
  void setFilePriorities(int torrentId, List<int> priorities) {
    MelonLibtorrent.instance.setFilePriorities(torrentId, priorities);
  }

  @override
  Stream<Map<int, TorrentInfo>> get torrentUpdates =>
      MelonLibtorrent.instance.torrentUpdates;

  @override
  Map<int, TorrentInfo> get torrents => MelonLibtorrent.instance.torrents;

  @override
  String get libraryVersion => MelonLibtorrent.instance.libraryVersion;

  @override
  Future<void> dispose() async {
    if (MelonLibtorrent.isInitialized) {
      await MelonLibtorrent.instance.dispose();
    }
  }
}
