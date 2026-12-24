import 'dart:async';

import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';

/// Deterministic in-memory [TorrentEngine] for unit and widget tests.
///
/// Tests drive snapshots with [setTorrents] and inspect [initializeCalls],
/// [shutdownCalls] and [lastConfig]. Set [initializeError] to simulate a
/// failed start.
class FakeTorrentEngine implements TorrentEngine {
  FakeTorrentEngine({this.libraryVersion = '2.1.2'});

  final String libraryVersion;

  TorrentEngineException? initializeError;
  TorrentEngineException? addMagnetError;
  TorrentEngineException? addTorrentFileError;
  TorrentEngineException? controlError;
  TorrentEngineException? filesError;
  TorrentEngineException? filePrioritiesError;
  TorrentEngineException? speedLimitError;
  TorrentEngineConfig? lastConfig;
  int initializeCalls = 0;
  int shutdownCalls = 0;
  int nextTorrentId = 1;
  List<TorrentFile> files = <TorrentFile>[];
  final List<
    ({String magnetUri, String? savePath, bool startPaused, bool stopWhenReady})
  >
  addMagnetCalls =
      <
        ({
          String magnetUri,
          String? savePath,
          bool startPaused,
          bool stopWhenReady,
        })
      >[];
  final List<
    ({String filePath, String? savePath, bool startPaused, bool stopWhenReady})
  >
  addTorrentFileCalls =
      <
        ({
          String filePath,
          String? savePath,
          bool startPaused,
          bool stopWhenReady,
        })
      >[];
  final List<int> pauseCalls = <int>[];
  final List<int> resumeCalls = <int>[];
  final List<int> recheckCalls = <int>[];
  final List<int> getFilesCalls = <int>[];
  final List<({int id, List<int> priorities})> setFilePrioritiesCalls =
      <({int id, List<int> priorities})>[];
  final List<({int id, bool deleteFiles})> removeCalls =
      <({int id, bool deleteFiles})>[];
  final List<({int downloadLimitBps, int uploadLimitBps})> speedLimitCalls =
      <({int downloadLimitBps, int uploadLimitBps})>[];
  Completer<void>? initializeGate;
  Completer<void>? addMagnetGate;

  StreamController<Map<int, TorrentSnapshot>>? _updates;
  TorrentSessionInfo? _session;
  Map<int, TorrentSnapshot> _torrents = const <int, TorrentSnapshot>{};
  bool _initialized = false;

  @override
  bool get isInitialized => _initialized;

  @override
  Stream<Map<int, TorrentSnapshot>> get snapshots =>
      _updates?.stream ?? const Stream<Map<int, TorrentSnapshot>>.empty();

  @override
  Map<int, TorrentSnapshot> get currentTorrents =>
      Map<int, TorrentSnapshot>.unmodifiable(_torrents);

  @override
  Future<TorrentSessionInfo> initialize(TorrentEngineConfig config) async {
    initializeCalls++;
    lastConfig = config;
    final gate = initializeGate;
    if (gate != null) await gate.future;
    final error = initializeError;
    if (error != null) throw error;

    if (_initialized) return _session!;
    _updates = StreamController<Map<int, TorrentSnapshot>>.broadcast();
    _session = TorrentSessionInfo(
      libraryVersion: libraryVersion,
      downloadDirectory: config.downloadDirectory,
    );
    _initialized = true;
    _updates!.add(_torrents);
    return _session!;
  }

  @override
  Future<int> addMagnet(
    String magnetUri, {
    String? savePath,
    bool startPaused = false,
    bool stopWhenReady = false,
  }) async {
    addMagnetCalls.add((
      magnetUri: magnetUri,
      savePath: savePath,
      startPaused: startPaused,
      stopWhenReady: stopWhenReady,
    ));
    final gate = addMagnetGate;
    if (gate != null) await gate.future;
    _requireInitialized();
    final error = addMagnetError;
    if (error != null) throw error;
    return nextTorrentId++;
  }

  @override
  Future<int> addTorrentFile(
    String filePath, {
    String? savePath,
    bool startPaused = false,
    bool stopWhenReady = false,
  }) async {
    addTorrentFileCalls.add((
      filePath: filePath,
      savePath: savePath,
      startPaused: startPaused,
      stopWhenReady: stopWhenReady,
    ));
    _requireInitialized();
    final error = addTorrentFileError;
    if (error != null) throw error;
    return nextTorrentId++;
  }

  @override
  Future<void> pauseTorrent(int id) async {
    pauseCalls.add(id);
    _requireInitialized();
    _throwControlError();
  }

  @override
  Future<void> resumeTorrent(int id) async {
    resumeCalls.add(id);
    _requireInitialized();
    _throwControlError();
  }

  @override
  Future<void> recheckTorrent(int id) async {
    recheckCalls.add(id);
    _requireInitialized();
    _throwControlError();
  }

  @override
  Future<void> removeTorrent(int id, {required bool deleteFiles}) async {
    removeCalls.add((id: id, deleteFiles: deleteFiles));
    _requireInitialized();
    _throwControlError();
    _torrents = Map<int, TorrentSnapshot>.unmodifiable(
      Map<int, TorrentSnapshot>.of(_torrents)..remove(id),
    );
    _updates?.add(_torrents);
  }

  @override
  Future<List<TorrentFile>> getTorrentFiles(int id) async {
    getFilesCalls.add(id);
    _requireInitialized();
    final error = filesError;
    if (error != null) throw error;
    return List<TorrentFile>.unmodifiable(files);
  }

  @override
  Future<void> setFilePriorities(int id, List<int> priorities) async {
    setFilePrioritiesCalls.add((
      id: id,
      priorities: List<int>.unmodifiable(priorities),
    ));
    _requireInitialized();
    final error = filePrioritiesError;
    if (error != null) throw error;
  }

  @override
  Future<void> applySpeedLimits({
    required int downloadLimitBps,
    required int uploadLimitBps,
  }) async {
    speedLimitCalls.add((
      downloadLimitBps: downloadLimitBps,
      uploadLimitBps: uploadLimitBps,
    ));
    _requireInitialized();
    final error = speedLimitError;
    if (error != null) throw error;
  }

  void _throwControlError() {
    final error = controlError;
    if (error != null) throw error;
  }

  void _requireInitialized() {
    if (!_initialized) {
      throw const TorrentEngineException(
        TorrentEngineErrorKind.notInitialized,
        'The torrent engine is not running.',
      );
    }
  }

  @override
  Future<void> shutdown() async {
    shutdownCalls++;
    if (!_initialized) return;
    _initialized = false;
    _session = null;
    _torrents = const <int, TorrentSnapshot>{};
    final controller = _updates;
    _updates = null;
    await controller?.close();
  }

  /// Replaces the current snapshots and emits them if a session is active.
  void setTorrents(Iterable<TorrentSnapshot> torrents) {
    _torrents = Map<int, TorrentSnapshot>.unmodifiable(<int, TorrentSnapshot>{
      for (final torrent in torrents) torrent.id: torrent,
    });
    _updates?.add(_torrents);
  }

  /// Emits a stream error if a session is active.
  void emitStreamError(Object error, [StackTrace? stackTrace]) {
    _updates?.addError(error, stackTrace ?? StackTrace.current);
  }
}
