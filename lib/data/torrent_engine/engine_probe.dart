import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../persistence/preferences_store.dart';
import 'libtorrent_dart_engine.dart';
import 'torrent_engine.dart';

export 'torrent_engine.dart' show describePlatform, isEnginePlatformSupported;

/// One capability reported by the torrent engine integration.
@immutable
class EngineFeature {
  const EngineFeature({
    required this.label,
    required this.supported,
    this.note,
  });

  final String label;
  final bool supported;
  final String? note;
}

/// Result of initializing and inspecting the torrent engine.
@immutable
class EngineCapabilities {
  const EngineCapabilities({
    required this.platform,
    required this.initialized,
    required this.features,
    this.libraryVersion,
    this.error,
  });

  final String platform;
  final bool initialized;
  final String? libraryVersion;
  final List<EngineFeature> features;
  final String? error;

  bool get isReady => initialized && error == null;

  List<EngineFeature> get supportedFeatures =>
      features.where((feature) => feature.supported).toList(growable: false);

  List<EngineFeature> get unsupportedFeatures =>
      features.where((feature) => !feature.supported).toList(growable: false);

  String get summary {
    if (!isReady) {
      return '$platform: engine unavailable (${error ?? 'not initialized'})';
    }
    return '$platform: libtorrent $libraryVersion, '
        '${supportedFeatures.length}/${features.length} features available';
  }
}

/// Abstraction so the UI can report engine status without calling native code.
abstract interface class EngineProbe {
  Future<EngineCapabilities> probe();
}

/// Initializes the app's [TorrentEngine] adapter and reports the capabilities
/// verified against the installed engine package.
class TorrentEngineProbe implements EngineProbe {
  const TorrentEngineProbe({
    required this.engine,
    required this.downloadDirectory,
    this.downloadLimitBps = 0,
    this.uploadLimitBps = 0,
  });

  final TorrentEngine engine;

  /// Default folder passed when the adapter starts its session.
  final String downloadDirectory;

  /// Global speed limits from the saved preferences.
  final int downloadLimitBps;
  final int uploadLimitBps;

  static const List<EngineFeature> features = <EngineFeature>[
    EngineFeature(label: 'Magnet links and .torrent files', supported: true),
    EngineFeature(label: 'Pause, resume, recheck and remove', supported: true),
    EngineFeature(label: 'Selective file downloads', supported: true),
    EngineFeature(label: 'Per-file verified progress', supported: true),
    EngineFeature(label: 'Global download and upload limits', supported: true),
    EngineFeature(
      label: 'Resume data and live status snapshots',
      supported: true,
    ),
    EngineFeature(
      label: 'Shutdown that keeps downloaded files',
      supported: true,
    ),
    EngineFeature(
      label: 'Piece reads for streaming',
      supported: true,
      note: 'Native piece read primitives; no built-in HTTP server.',
    ),
    EngineFeature(
      label: 'Tracker and peer lists',
      supported: true,
      note: 'Available to the engine; the details screen shows counts.',
    ),
    EngineFeature(
      label: 'Automatic queueing and per-torrent limits',
      supported: false,
      note: 'Queue and seeding policy are managed by the app.',
    ),
    EngineFeature(
      label: 'Background execution and notifications',
      supported: false,
      note:
          'NitroTorrent runs while its window is open; the package provides '
          'no tray service or system notifications.',
    ),
    EngineFeature(
      label: 'Other platforms (macOS, Linux, mobile)',
      supported: false,
      note: 'NitroTorrent targets Windows desktop only.',
    ),
  ];

  @override
  Future<EngineCapabilities> probe() async {
    final platform = describePlatform();

    try {
      final session = await engine.initialize(
        TorrentEngineConfig(
          downloadDirectory: downloadDirectory,
          downloadLimitBps: downloadLimitBps,
          uploadLimitBps: uploadLimitBps,
        ),
      );
      debugPrint(
        '[NitroTorrent] Engine initialized: libtorrent '
        '${session.libraryVersion} on $platform.',
      );

      return EngineCapabilities(
        platform: platform,
        initialized: true,
        libraryVersion: session.libraryVersion,
        features: features,
      );
    } on TorrentEngineException catch (error) {
      debugPrint(
        '[NitroTorrent] Engine probe failed: ${error.kind.name}: '
        '${error.message}',
      );
      return EngineCapabilities(
        platform: platform,
        initialized: false,
        features: features,
        error: error.message,
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[NitroTorrent] Engine probe failed unexpectedly: $error\n$stackTrace',
      );
      return EngineCapabilities(
        platform: platform,
        initialized: false,
        features: features,
        error: 'The torrent engine could not be checked.',
      );
    }
  }
}

/// The adapter owns the single native session for the app.
final torrentEngineProvider = Provider<TorrentEngine>((ref) {
  final engine = LibtorrentDartEngine();
  ref.onDispose(() {
    unawaited(engine.shutdown());
  });
  return engine;
});

final engineProbeProvider = Provider<EngineProbe>((ref) {
  final engine = ref.watch(torrentEngineProvider);
  final store = ref.read(preferencesStoreProvider);
  return TorrentEngineProbe(
    engine: engine,
    downloadDirectory:
        store.readDownloadDirectory() ?? Directory.systemTemp.path,
    downloadLimitBps: store.readDownloadLimitBps(),
    uploadLimitBps: store.readUploadLimitBps(),
  );
});

final engineCapabilitiesProvider = FutureProvider<EngineCapabilities>((ref) {
  return ref.watch(engineProbeProvider).probe();
});
