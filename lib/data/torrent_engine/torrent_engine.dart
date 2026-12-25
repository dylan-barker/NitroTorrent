import 'dart:io';

import 'package:flutter/foundation.dart';

/// App-level state of one torrent, mapped from the engine's native states.
enum TorrentStatus {
  /// Added but waiting for the app's queue policy to start it.
  queued,

  /// Verifying existing files, resume data or allocated space.
  checking,

  /// Fetching the torrent's metadata (file list) from peers.
  fetchingMetadata,

  /// Transferring wanted pieces.
  downloading,

  /// Every piece is complete and the torrent can upload.
  seeding,

  /// Every wanted file is complete.
  completed,

  /// Paused by the user.
  paused,

  /// The engine reported an error for this torrent.
  error,

  /// A native state this app does not recognise.
  unknown,
}

/// Immutable snapshot of one torrent exposed to the app and its UI.
@immutable
class TorrentSnapshot {
  const TorrentSnapshot({
    required this.id,
    required this.name,
    required this.savePath,
    required this.status,
    required this.progress,
    required this.downloadedBytes,
    required this.totalBytes,
    required this.uploadedBytes,
    required this.downloadRateBps,
    required this.uploadRateBps,
    required this.peers,
    required this.seeds,
    required this.knownPeers,
    required this.trackerCount,
    required this.workingTrackers,
    required this.failedTrackers,
    required this.hasMetadata,
    required this.isPaused,
    required this.isComplete,
    this.dhtNodes,
    this.errorMessage,
  });

  final int id;

  /// Torrent name; empty while metadata is still being fetched.
  final String name;

  /// Directory the torrent saves its files under.
  final String savePath;

  final TorrentStatus status;

  /// Progress of the wanted pieces, clamped to 0.0–1.0.
  final double progress;

  /// Verified bytes of the wanted files.
  final int downloadedBytes;

  /// Total bytes of the wanted files.
  final int totalBytes;

  /// Payload bytes uploaded since the torrent was added.
  final int uploadedBytes;

  final int downloadRateBps;
  final int uploadRateBps;

  final int peers;
  final int seeds;
  final int knownPeers;
  final int trackerCount;
  final int workingTrackers;
  final int failedTrackers;

  /// DHT routing-table nodes, or null when DHT is disabled.
  final int? dhtNodes;

  /// Engine error text, or null when there is no error.
  final String? errorMessage;

  /// Whether the file list is known.
  final bool hasMetadata;

  /// Whether the engine reports this torrent as paused.
  final bool isPaused;

  /// Whether every wanted piece is downloaded and verified.
  final bool isComplete;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TorrentSnapshot &&
            other.id == id &&
            other.name == name &&
            other.savePath == savePath &&
            other.status == status &&
            other.progress == progress &&
            other.downloadedBytes == downloadedBytes &&
            other.totalBytes == totalBytes &&
            other.uploadedBytes == uploadedBytes &&
            other.downloadRateBps == downloadRateBps &&
            other.uploadRateBps == uploadRateBps &&
            other.peers == peers &&
            other.seeds == seeds &&
            other.knownPeers == knownPeers &&
            other.trackerCount == trackerCount &&
            other.workingTrackers == workingTrackers &&
            other.failedTrackers == failedTrackers &&
            other.dhtNodes == dhtNodes &&
            other.errorMessage == errorMessage &&
            other.hasMetadata == hasMetadata &&
            other.isPaused == isPaused &&
            other.isComplete == isComplete;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
    id,
    name,
    savePath,
    status,
    progress,
    downloadedBytes,
    totalBytes,
    uploadedBytes,
    downloadRateBps,
    uploadRateBps,
    peers,
    seeds,
    knownPeers,
    trackerCount,
    workingTrackers,
    failedTrackers,
    dhtNodes,
    errorMessage,
    hasMetadata,
    isPaused,
    isComplete,
  ]);

  @override
  String toString() {
    return 'TorrentSnapshot(id: $id, name: $name, status: $status, '
        'progress: $progress, peers: $peers)';
  }
}

/// One file in a torrent, mapped from the engine's verified file data.
@immutable
class TorrentFile {
  const TorrentFile({
    required this.index,
    required this.name,
    required this.path,
    required this.size,
    required this.downloadedBytes,
  });

  /// Native file index, used by future file-selection controls.
  final int index;

  /// File name as stored on disk.
  final String name;

  /// Path relative to the torrent's save folder.
  final String path;

  /// File size in bytes.
  final int size;

  /// Bytes of this file in verified pieces.
  final int downloadedBytes;

  /// Verified progress of this file, clamped to 0.0–1.0.
  double get progress {
    if (size <= 0) return 0;
    return (downloadedBytes / size).clamp(0.0, 1.0).toDouble();
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TorrentFile &&
            other.index == index &&
            other.name == name &&
            other.path == path &&
            other.size == size &&
            other.downloadedBytes == downloadedBytes;
  }

  @override
  int get hashCode => Object.hash(index, name, path, size, downloadedBytes);
}

/// Stable information about the initialized engine session.
@immutable
class TorrentSessionInfo {
  const TorrentSessionInfo({
    required this.libraryVersion,
    required this.downloadDirectory,
  });

  final String libraryVersion;
  final String downloadDirectory;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TorrentSessionInfo &&
            other.libraryVersion == libraryVersion &&
            other.downloadDirectory == downloadDirectory;
  }

  @override
  int get hashCode => Object.hash(libraryVersion, downloadDirectory);
}

/// Settings used to start the engine session.
@immutable
class TorrentEngineConfig {
  const TorrentEngineConfig({
    required this.downloadDirectory,
    this.pollInterval = const Duration(milliseconds: 500),
    this.downloadLimitBps = 0,
    this.uploadLimitBps = 0,
  });

  /// Default folder for torrents; the adapter passes the user's chosen folder.
  final String downloadDirectory;

  /// How often the native engine polls torrent status.
  final Duration pollInterval;

  /// Global download cap in bytes per second; 0 means unlimited.
  final int downloadLimitBps;

  /// Global upload cap in bytes per second; 0 means unlimited.
  final int uploadLimitBps;
}

/// Why an engine operation failed, independent of the native library.
enum TorrentEngineErrorKind {
  invalidConfiguration,
  initializationFailed,
  shutdownFailed,
  streamFailed,
  notInitialized,
  invalidInput,
  duplicateTorrent,
  addFailed,
  controlFailed,
  filesFailed,
  settingsFailed,
}

/// App-level engine error with a stable kind and a safe user-facing message.
class TorrentEngineException implements Exception {
  const TorrentEngineException(this.kind, this.message, {this.cause});

  final TorrentEngineErrorKind kind;
  final String message;

  /// Original error for diagnostics; never shown to the user directly.
  final Object? cause;

  @override
  String toString() => 'TorrentEngineException(${kind.name}): $message';
}

/// NitroTorrent targets Windows desktop only.
bool get isEnginePlatformSupported => Platform.isWindows;

/// Human-readable platform label for diagnostics.
String describePlatform() =>
    Platform.isWindows ? 'Windows' : Platform.operatingSystem;

/// App-owned boundary to the native torrent engine.
///
/// Presentation and application code use only this interface and its models;
/// the native package is confined to the adapter implementation.
abstract interface class TorrentEngine {
  /// Whether this adapter currently has a usable session.
  bool get isInitialized;

  /// Mapped torrent snapshots, emitted whenever the engine polls status.
  ///
  /// The stream is a broadcast stream. It completes when [shutdown] finishes
  /// and is empty while no session is initialized.
  Stream<Map<int, TorrentSnapshot>> get snapshots;

  /// The latest mapped snapshots, keyed by torrent id.
  Map<int, TorrentSnapshot> get currentTorrents;

  /// Starts the session for [config] unless it is already running.
  ///
  /// Concurrent calls share one initialization. Repeating the call after
  /// success returns the existing session.
  Future<TorrentSessionInfo> initialize(TorrentEngineConfig config);

  /// Adds a magnet link and returns the engine's torrent id.
  ///
  /// [savePath] overrides the session default folder when provided. When
  /// [stopWhenReady] is true the engine pauses the torrent as soon as it enters
  /// a downloading state. For magnets without metadata that includes fetching
  /// metadata, so callers that need the file list should leave it false.
  /// Throws a [TorrentEngineException] with
  /// [TorrentEngineErrorKind.invalidInput] for a malformed link,
  /// [TorrentEngineErrorKind.duplicateTorrent] when the torrent is already in
  /// the session, and [TorrentEngineErrorKind.addFailed] for other failures.
  Future<int> addMagnet(
    String magnetUri, {
    String? savePath,
    bool startPaused = false,
    bool stopWhenReady = false,
  });

  /// Adds a `.torrent` file and returns the engine's torrent id.
  ///
  /// [savePath] overrides the session default folder when provided. When
  /// [stopWhenReady] is true the torrent checks existing files and then pauses
  /// before transferring data. Throws a [TorrentEngineException] with
  /// [TorrentEngineErrorKind.invalidInput] for a missing or non-`.torrent`
  /// path, [TorrentEngineErrorKind.duplicateTorrent] when the torrent is
  /// already in the session, and [TorrentEngineErrorKind.addFailed] for other
  /// failures.
  Future<int> addTorrentFile(
    String filePath, {
    String? savePath,
    bool startPaused = false,
    bool stopWhenReady = false,
  });

  /// Applies new global speed limits; 0 means unlimited.
  Future<void> applySpeedLimits({
    required int downloadLimitBps,
    required int uploadLimitBps,
  });

  /// Pauses the torrent with [id].
  Future<void> pauseTorrent(int id);

  /// Resumes the torrent with [id].
  Future<void> resumeTorrent(int id);

  /// Asks the engine to hash the torrent's files again.
  Future<void> recheckTorrent(int id);

  /// Removes the torrent with [id] from the session.
  ///
  /// [deleteFiles] is required so callers must choose explicitly: false keeps
  /// the downloaded files, true permanently deletes them. Engine-internal
  /// part files are always removed.
  Future<void> removeTorrent(int id, {required bool deleteFiles});

  /// Files of the torrent with [id]; empty until metadata is available.
  Future<List<TorrentFile>> getTorrentFiles(int id);

  /// Chooses which files download for the torrent with [id].
  ///
  /// One priority per native file index: 0 skips the file, any other value
  /// downloads it at default priority. The engine has no getter for the
  /// current selection, so the app owns that state. The engine resumes the
  /// torrent (and clears stop-when-ready) as part of this call.
  Future<void> setFilePriorities(int id, List<int> priorities);

  /// Stops the session without deleting downloaded files.
  Future<void> shutdown();
}
