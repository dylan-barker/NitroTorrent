import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/torrent_engine/engine_probe.dart';

void main() {
  const features = <EngineFeature>[
    EngineFeature(label: 'Magnets', supported: true),
    EngineFeature(
      label: 'Tracker lists',
      supported: false,
      note: 'Counts only',
    ),
  ];

  test('EngineCapabilities.isReady requires initialization and no error', () {
    const ready = EngineCapabilities(
      platform: 'Windows',
      initialized: true,
      libraryVersion: '2.1.2',
      features: features,
    );
    const failed = EngineCapabilities(
      platform: 'Windows',
      initialized: false,
      features: features,
      error: 'boom',
    );
    const errored = EngineCapabilities(
      platform: 'Windows',
      initialized: true,
      features: features,
      error: 'boom',
    );

    expect(ready.isReady, isTrue);
    expect(failed.isReady, isFalse);
    expect(errored.isReady, isFalse);
  });

  test('splits features into supported and unsupported groups', () {
    const capabilities = EngineCapabilities(
      platform: 'Windows',
      initialized: true,
      features: features,
    );

    expect(capabilities.supportedFeatures.single.label, 'Magnets');
    expect(capabilities.unsupportedFeatures.single.label, 'Tracker lists');
  });

  test('summary reports version and feature availability', () {
    const ready = EngineCapabilities(
      platform: 'Windows',
      initialized: true,
      libraryVersion: '2.1.2',
      features: features,
    );
    expect(ready.summary, 'Windows: libtorrent 2.1.2, 1/2 features available');

    const unavailable = EngineCapabilities(
      platform: 'Web',
      initialized: false,
      features: features,
      error: 'Unsupported platform',
    );
    expect(unavailable.summary, contains('engine unavailable'));
  });

  test('TorrentEngineProbe documents verified capabilities and gaps', () {
    final supported = TorrentEngineProbe.features
        .where((feature) => feature.supported)
        .map((feature) => feature.label);
    final unsupported = TorrentEngineProbe.features
        .where((feature) => !feature.supported)
        .map((feature) => feature.label);

    expect(supported, contains('Magnet links and .torrent files'));
    expect(supported, contains('Resume data and live status snapshots'));
    expect(supported, contains('Per-file verified progress'));
    expect(supported, contains('Tracker and peer lists'));
    expect(supported, contains('Shutdown that keeps downloaded files'));
    expect(unsupported, contains('Automatic queueing and per-torrent limits'));
    expect(unsupported, contains('Background execution and notifications'));
  });
}
