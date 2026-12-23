import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/torrent_engine/engine_probe.dart' show torrentEngineProvider;

/// Applies saved engine settings to the shared session when it is running.
class EngineSettingsController {
  const EngineSettingsController(this._ref);

  final Ref _ref;

  Future<void> applySpeedLimits({
    required int downloadLimitBps,
    required int uploadLimitBps,
  }) async {
    final engine = _ref.read(torrentEngineProvider);
    if (!engine.isInitialized) return;
    await engine.applySpeedLimits(
      downloadLimitBps: downloadLimitBps,
      uploadLimitBps: uploadLimitBps,
    );
  }
}

final engineSettingsControllerProvider = Provider<EngineSettingsController>((
  ref,
) {
  return EngineSettingsController(ref);
});
