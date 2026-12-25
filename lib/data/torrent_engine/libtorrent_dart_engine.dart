import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:libtorrent_dart/libtorrent_dart.dart' hide TorrentStatus;
import 'package:path/path.dart' as p;

import 'torrent_engine.dart';
import 'torrent_identity.dart';
import 'torrent_input.dart';

/// Native libtorrent lifecycle states exposed by the backend seam.
enum EngineTorrentState {
  checkingFiles,
  checkingResume,
  allocating,
  downloadingMetadata,
  downloading,
  finished,
  seeding,
  error,
  unknown,
}

/// Backend snapshot of one torrent, before mapping to app-level models.
class EngineTorrentInfo {
  const EngineTorrentInfo({
    required this.id,
    required this.name,
    required this.savePath,
    required this.errorMsg,
    required this.state,
    required this.progress,
    required this.downloadRate,
    required this.uploadRate,
    required this.totalDone,
    required this.totalWanted,
    required this.totalUploaded,
    required this.numPeers,
    required this.numSeeds,
    required this.knownPeers,
    required this.trackerCount,
    required this.workingTrackers,
    required this.failedTrackers,
    required this.dhtNodes,
    required this.isPaused,
    required this.isFinished,
    required this.hasMetadata,
  });

  final int id;
  final String name;
  final String savePath;
  final String errorMsg;
  final EngineTorrentState state;
  final double progress;
  final int downloadRate;
  final int uploadRate;
  final int totalDone;
  final int totalWanted;
  final int totalUploaded;
  final int numPeers;
  final int numSeeds;
  final int knownPeers;
  final int trackerCount;
  final int workingTrackers;
  final int failedTrackers;
  final int dhtNodes;
  final bool isPaused;
  final bool isFinished;
  final bool hasMetadata;
}

/// Backend file metadata, before mapping to app-level [TorrentFile] values.
class EngineFileInfo {
  const EngineFileInfo({
    required this.index,
    required this.name,
    required this.path,
    required this.size,
    required this.downloadedBytes,
  });

  final int index;
  final String name;
  final String path;
  final int size;
  final int downloadedBytes;
}

/// Seam over the concrete libtorrent package so the adapter can be tested
/// without loading native code.
abstract interface class LibtorrentDartBackend {
  Stream<Map<int, EngineTorrentInfo>> get torrentUpdates;

  Map<int, EngineTorrentInfo> get torrents;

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

  List<EngineFileInfo> getFiles(int id);

  void setFilePriorities(int torrentId, List<int> priorities);

  Future<void> dispose();
}

typedef LibtorrentDartBackendFactory = LibtorrentDartBackend Function();

/// Torrent engine adapter backed by `libtorrent_dart`.
///
/// Owns one session: initialization is shared, updates are mapped into
/// [TorrentSnapshot] values, and shutdown cancels the subscription and
/// destroys the session without deleting downloaded files.
class LibtorrentDartEngine implements TorrentEngine {
  LibtorrentDartEngine({LibtorrentDartBackendFactory? backendFactory})
    : _backendFactory = backendFactory ?? _createBackend;

  final LibtorrentDartBackendFactory _backendFactory;

  LibtorrentDartBackend? _backend;
  // Cancelled in shutdown(), including when initialization fails.
  // ignore: cancel_subscriptions
  StreamSubscription<Map<int, EngineTorrentInfo>>? _subscription;
  StreamController<Map<int, TorrentSnapshot>>? _updates;
  Future<TorrentSessionInfo>? _initializing;
  Future<void>? _shuttingDown;
  TorrentSessionInfo? _session;
  Map<int, TorrentSnapshot> _torrents = const <int, TorrentSnapshot>{};
  final Set<String> _torrentIdentities = <String>{};
  final Map<int, Set<String>> _identitiesByTorrentId = <int, Set<String>>{};
  final Map<int, String> _savePathsByTorrentId = <int, String>{};
  bool _initialized = false;

  static LibtorrentDartBackend _createBackend() => _LibtorrentDartBackend();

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
      return List<TorrentFile>.unmodifiable(files.map(mapEngineFileInfo));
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
    required void Function(LibtorrentDartBackend backend) action,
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

  LibtorrentDartBackend _requireBackend() {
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
    required int Function(LibtorrentDartBackend backend, String savePath) add,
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

  void _handleUpdate(Map<int, EngineTorrentInfo> updates) {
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

  Map<int, TorrentSnapshot> _mapTorrents(Map<int, EngineTorrentInfo> torrents) {
    return Map<int, TorrentSnapshot>.unmodifiable(<int, TorrentSnapshot>{
      for (final entry in torrents.entries)
        entry.key: mapEngineTorrentInfo(
          entry.value,
          fallbackSavePath: _savePathsByTorrentId[entry.key],
        ),
    });
  }
}

/// Maps one native torrent snapshot into the app-owned model.
TorrentSnapshot mapEngineTorrentInfo(
  EngineTorrentInfo info, {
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
    status: mapEngineTorrentStatus(info),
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
TorrentFile mapEngineFileInfo(EngineFileInfo info) {
  return TorrentFile(
    index: info.index,
    name: info.name,
    path: info.path,
    size: info.size,
    downloadedBytes: info.downloadedBytes,
  );
}

/// Maps the native state and flags into one app-level [TorrentStatus].
///
/// NitroTorrent never seeds: a finished torrent is `completed` even while
/// libtorrent reports it as seeding, and even after the app pauses it at
/// 100% (the pause must not read as a user `paused` state).
TorrentStatus mapEngineTorrentStatus(EngineTorrentInfo info) {
  if (info.state == EngineTorrentState.error ||
      info.errorMsg.trim().isNotEmpty) {
    return TorrentStatus.error;
  }
  if (info.isFinished) return TorrentStatus.completed;
  if (info.isPaused) return TorrentStatus.paused;

  return switch (info.state) {
    EngineTorrentState.checkingFiles ||
    EngineTorrentState.checkingResume ||
    EngineTorrentState.allocating => TorrentStatus.checking,
    EngineTorrentState.downloadingMetadata => TorrentStatus.fetchingMetadata,
    EngineTorrentState.downloading => TorrentStatus.downloading,
    EngineTorrentState.finished => TorrentStatus.completed,
    EngineTorrentState.seeding => TorrentStatus.completed,
    EngineTorrentState.error => TorrentStatus.error,
    EngineTorrentState.unknown => TorrentStatus.unknown,
  };
}

class _LibtorrentDartBackend implements LibtorrentDartBackend {
  final StreamController<Map<int, EngineTorrentInfo>> _updates =
      StreamController<Map<int, EngineTorrentInfo>>.broadcast();
  final Map<int, TorrentHandle> _handles = <int, TorrentHandle>{};
  final Map<int, String> _namesByTorrentId = <int, String>{};
  final Map<int, String> _savePathsByTorrentId = <int, String>{};
  final Map<int, bool> _hasMetadata = <int, bool>{};
  final Map<int, int> _trackerCounts = <int, int>{};

  Session? _session;
  Timer? _timer;
  String? _defaultSavePath;
  String _libraryVersion = 'unknown';
  Map<int, EngineTorrentInfo> _torrents = const <int, EngineTorrentInfo>{};

  @override
  Stream<Map<int, EngineTorrentInfo>> get torrentUpdates => _updates.stream;

  @override
  Map<int, EngineTorrentInfo> get torrents => _torrents;

  @override
  String get libraryVersion => _libraryVersion;

  @override
  Future<void> initialize({
    required String defaultSavePath,
    required Duration pollInterval,
    required int downloadLimitBps,
    required int uploadLimitBps,
  }) async {
    if (_session != null) return;
    _libraryVersion = getLibtorrentVersion();
    _defaultSavePath = defaultSavePath;
    final session = createSession();
    _session = session;
    try {
      session.setDownloadRateLimit(downloadLimitBps);
      session.setUploadRateLimit(uploadLimitBps);
    } catch (error) {
      _session = null;
      session.close();
      rethrow;
    }
    _timer = Timer.periodic(pollInterval, (_) => _poll());
  }

  @override
  int addMagnet(
    String magnetUri,
    String? savePath, {
    bool startPaused = false,
    bool stopWhenReady = false,
  }) {
    final session = _requireSession();
    final target = _targetSavePath(savePath);
    var name = '';
    try {
      name = parseMagnetUri(magnetUri).name.trim();
    } catch (_) {
      // Metadata will supply the name once it arrives.
    }
    final handle = session.addTorrentFromTags(<LibtorrentTagItem>[
      LibtorrentTagItem.stringValue(LibtorrentTag.torMagnetLink, magnetUri),
      LibtorrentTagItem.stringValue(LibtorrentTag.torSavePath, target),
      LibtorrentTagItem.intValue(LibtorrentTag.torPaused, 1),
    ]);
    _registerHandle(handle, name: name, savePath: target);
    _configureAddedTorrent(
      handle,
      startPaused: startPaused,
      stopWhenReady: stopWhenReady,
    );
    return handle.id;
  }

  @override
  int addTorrentFile(
    String filePath,
    String? savePath, {
    bool startPaused = false,
    bool stopWhenReady = false,
  }) {
    final session = _requireSession();
    final target = _targetSavePath(savePath);
    var name = '';
    try {
      name = loadTorrentFile(filePath).name.trim();
    } catch (_) {
      // The add call reports malformed torrent files.
    }
    final handle = session.addTorrentFromTags(<LibtorrentTagItem>[
      LibtorrentTagItem.stringValue(LibtorrentTag.torFilename, filePath),
      LibtorrentTagItem.stringValue(LibtorrentTag.torSavePath, target),
      LibtorrentTagItem.intValue(LibtorrentTag.torPaused, 1),
    ]);
    _registerHandle(handle, name: name, savePath: target);
    _configureAddedTorrent(
      handle,
      startPaused: startPaused,
      stopWhenReady: stopWhenReady,
    );
    return handle.id;
  }

  void _registerHandle(
    TorrentHandle handle, {
    required String name,
    required String savePath,
  }) {
    _handles[handle.id] = handle;
    _namesByTorrentId[handle.id] = name;
    _savePathsByTorrentId[handle.id] = savePath;
    _refreshTrackers(handle.id, handle);
  }

  void _configureAddedTorrent(
    TorrentHandle handle, {
    required bool startPaused,
    required bool stopWhenReady,
  }) {
    handle.unsetFlags(LibtorrentTorrentFlags.autoManaged);
    if (stopWhenReady) {
      handle.setFlags(LibtorrentTorrentFlags.stopWhenReady);
    }
    if (!startPaused) {
      handle.unsetFlags(LibtorrentTorrentFlags.paused);
      handle.resume();
    }
  }

  @override
  void setDownloadLimit(int bytesPerSecond) {
    _requireSession().setDownloadRateLimit(bytesPerSecond);
  }

  @override
  void setUploadLimit(int bytesPerSecond) {
    _requireSession().setUploadRateLimit(bytesPerSecond);
  }

  @override
  void pauseTorrent(int id) => _requireHandle(id).pause();

  @override
  void resumeTorrent(int id) => _requireHandle(id).resume();

  @override
  void recheckTorrent(int id) => _requireHandle(id).forceRecheck();

  @override
  void removeTorrent(int id, {required bool deleteFiles}) {
    final handle = _handles[id];
    final session = _session;
    if (handle == null || session == null) return;
    // The .parts file is libtorrent's internal scratch data. Always remove it
    // with the torrent, even when the user keeps the downloaded files.
    session.removeTorrent(
      handle,
      deleteFiles: deleteFiles,
      deletePartfile: true,
    );
    _handles.remove(id);
    _namesByTorrentId.remove(id);
    _savePathsByTorrentId.remove(id);
    _hasMetadata.remove(id);
    _trackerCounts.remove(id);
  }

  @override
  List<EngineFileInfo> getFiles(int id) {
    final handle = _requireHandle(id);
    try {
      final entries = handle.getFiles();
      final progress = handle.getFileProgress();
      return List<EngineFileInfo>.generate(entries.length, (index) {
        final entry = entries[index];
        final downloaded = entry.index >= 0 && entry.index < progress.length
            ? progress[entry.index]
            : 0;
        return EngineFileInfo(
          index: entry.index,
          name: p.basename(entry.path),
          path: entry.path,
          size: entry.size,
          downloadedBytes: downloaded,
        );
      });
    } on LibtorrentException catch (error) {
      if ((_hasMetadata[id] != true) &&
          error.message.toLowerCase().contains('metadata unavailable')) {
        return const <EngineFileInfo>[];
      }
      rethrow;
    }
  }

  @override
  void setFilePriorities(int torrentId, List<int> priorities) {
    final handle = _requireHandle(torrentId);
    handle.prioritizeFiles(priorities);
    handle.unsetFlags(LibtorrentTorrentFlags.stopWhenReady);
    handle.unsetFlags(LibtorrentTorrentFlags.paused);
    handle.resume();
  }

  @override
  Future<void> dispose() async {
    final timer = _timer;
    _timer = null;
    timer?.cancel();
    final session = _session;
    _session = null;
    _handles.clear();
    _namesByTorrentId.clear();
    _savePathsByTorrentId.clear();
    _hasMetadata.clear();
    _trackerCounts.clear();
    _torrents = const <int, EngineTorrentInfo>{};
    try {
      session?.close();
    } finally {
      if (!_updates.isClosed) await _updates.close();
    }
  }

  void _poll() {
    final session = _session;
    if (session == null) return;
    try {
      final dhtNodes = session.getStatus().dhtNodes;
      final next = <int, EngineTorrentInfo>{};
      for (final entry in _handles.entries.toList()) {
        try {
          next[entry.key] = _buildInfo(entry.key, entry.value, dhtNodes);
        } catch (error) {
          debugPrint(
            '[NitroTorrent] Could not read torrent ${entry.key}: $error',
          );
        }
      }
      _torrents = Map<int, EngineTorrentInfo>.unmodifiable(next);
      if (!_updates.isClosed) _updates.add(_torrents);
    } catch (error, stackTrace) {
      if (!_updates.isClosed) _updates.addError(error, stackTrace);
    }
  }

  EngineTorrentInfo _buildInfo(int id, TorrentHandle handle, int dhtNodes) {
    final status = handle.getStatus();
    final hasMetadata = _ensureMetadata(id, handle);
    final state = _mapTorrentState(status.state);
    final isFinished =
        state == EngineTorrentState.finished ||
        state == EngineTorrentState.seeding ||
        (status.totalWanted > 0 && status.progress >= 1.0);
    return EngineTorrentInfo(
      id: id,
      name: _namesByTorrentId[id] ?? '',
      savePath: _savePathsByTorrentId[id] ?? '',
      errorMsg: status.error,
      state: state,
      progress: status.progress.clamp(0.0, 1.0).toDouble(),
      downloadRate: status.downloadRate.round(),
      uploadRate: status.uploadRate.round(),
      totalDone: status.totalDone,
      totalWanted: status.totalWanted,
      totalUploaded: status.totalPayloadUpload,
      numPeers: status.numPeers,
      numSeeds: status.numSeeds,
      knownPeers: status.listPeers,
      trackerCount: _trackerCounts[id] ?? 0,
      workingTrackers: 0,
      failedTrackers: 0,
      dhtNodes: dhtNodes,
      isPaused: status.paused,
      isFinished: isFinished,
      hasMetadata: hasMetadata,
    );
  }

  bool _ensureMetadata(int id, TorrentHandle handle) {
    if (_hasMetadata[id] == true) return true;
    try {
      final files = handle.getFiles();
      if (files.isEmpty) return false;
      _hasMetadata[id] = true;
      _refreshName(id, handle, files);
      _refreshTrackers(id, handle);
      return true;
    } catch (_) {
      return false;
    }
  }

  void _refreshName(
    int id,
    TorrentHandle handle,
    List<TorrentFileEntry> files,
  ) {
    var name = '';
    try {
      name = parseMagnetUri(handle.makeMagnetUri()).name.trim();
    } catch (_) {
      // Fall back to the file list below.
    }
    if (name.isEmpty && files.isNotEmpty) {
      final path = files.first.path;
      final parts = p.split(path);
      name = files.length > 1 && parts.isNotEmpty
          ? parts.first.trim()
          : p.basename(path).trim();
    }
    if (name.isNotEmpty) _namesByTorrentId[id] = name;
  }

  void _refreshTrackers(int id, TorrentHandle handle) {
    try {
      _trackerCounts[id] = handle
          .getTrackers()
          .where((tracker) => tracker.trim().isNotEmpty)
          .length;
    } catch (_) {
      // Tracker data becomes available with metadata.
    }
  }

  Session _requireSession() {
    final session = _session;
    if (session == null) {
      throw StateError('The libtorrent session is not initialized.');
    }
    return session;
  }

  TorrentHandle _requireHandle(int id) {
    final handle = _handles[id];
    if (handle == null) {
      throw StateError('Torrent $id is not in the session.');
    }
    return handle;
  }

  String _targetSavePath(String? savePath) {
    final target = (savePath ?? _defaultSavePath ?? '').trim();
    if (target.isEmpty) {
      throw StateError('A download folder is required.');
    }
    return target;
  }
}

EngineTorrentState _mapTorrentState(int state) {
  return switch (state) {
    LibtorrentTorrentState.queuedForChecking ||
    LibtorrentTorrentState.checkingFiles ||
    LibtorrentTorrentState.allocating ||
    LibtorrentTorrentState.checkingResumeData =>
      EngineTorrentState.checkingFiles,
    LibtorrentTorrentState.downloadingMetadata =>
      EngineTorrentState.downloadingMetadata,
    LibtorrentTorrentState.downloading => EngineTorrentState.downloading,
    LibtorrentTorrentState.finished => EngineTorrentState.finished,
    LibtorrentTorrentState.seeding => EngineTorrentState.seeding,
    _ => EngineTorrentState.unknown,
  };
}
