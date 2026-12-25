import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/persistence/preferences_store.dart';
import 'package:nitro_torrent/data/persistence/torrent_session_store.dart';
import 'package:nitro_torrent/data/torrent_engine/engine_probe.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';
import 'package:nitro_torrent/features/downloads/application/downloads_controller.dart';

import '../helpers/fake_torrent_engine.dart';
import '../helpers/test_app.dart';

const String _validMagnet =
    'magnet:?xt=urn:btih:0123456789abcdef0123456789abcdef01234567';

TorrentSnapshot _snapshot({required bool complete, bool isPaused = false}) {
  return TorrentSnapshot(
    id: 1,
    name: 'Debian ISO',
    savePath: defaultTestDirectory,
    status: complete ? TorrentStatus.completed : TorrentStatus.downloading,
    progress: complete ? 1 : 0.5,
    downloadedBytes: complete ? 1000 : 500,
    totalBytes: 1000,
    uploadedBytes: 0,
    downloadRateBps: 0,
    uploadRateBps: 0,
    peers: 0,
    seeds: 0,
    knownPeers: 0,
    trackerCount: 0,
    workingTrackers: 0,
    failedTrackers: 0,
    hasMetadata: true,
    isPaused: isPaused,
    isComplete: complete,
  );
}

Future<
  ({
    ProviderContainer container,
    FakeTorrentEngine engine,
    FakeTorrentSessionStore store,
  })
>
_setup() async {
  final preferences = await createOnboardedPreferences();
  final engine = FakeTorrentEngine();
  final store = FakeTorrentSessionStore(<SavedTorrentEntry>[
    const SavedTorrentEntry(
      key: 'saved-magnet',
      source: SavedTorrentSource.magnet,
      value: _validMagnet,
      savePath: defaultTestDirectory,
      paused: false,
    ),
  ]);
  final container = ProviderContainer(
    overrides: <Override>[
      sharedPreferencesProvider.overrideWithValue(preferences),
      torrentEngineProvider.overrideWithValue(engine),
      torrentSessionStoreProvider.overrideWithValue(store),
    ],
  );
  addTearDown(container.dispose);
  await container.read(downloadsControllerProvider.future);
  return (container: container, engine: engine, store: store);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'completed torrent auto-pauses once, persists and cannot resume',
    () async {
      final (:container, :engine, :store) = await _setup();
      final controller = container.read(downloadsControllerProvider.notifier);
      final events = <TorrentCompletedEvent>[];
      final subscription = controller.completedEvents.listen(events.add);
      addTearDown(subscription.cancel);

      // First snapshot clears the "restored at startup" suppression.
      engine.setTorrents(<TorrentSnapshot>[_snapshot(complete: false)]);
      await pumpEventQueue();
      expect(engine.pauseCalls, isEmpty);
      expect(events, isEmpty);

      engine.setTorrents(<TorrentSnapshot>[_snapshot(complete: true)]);
      await pumpEventQueue();
      expect(engine.pauseCalls, <int>[1]);
      expect(store.entries.single.paused, isTrue);
      expect(events.map((event) => event.name), <String>['Debian ISO']);

      // Repeated polls do not pause or announce again.
      engine.setTorrents(<TorrentSnapshot>[_snapshot(complete: true)]);
      await pumpEventQueue();
      expect(engine.pauseCalls, <int>[1]);
      expect(events, hasLength(1));

      await controller.resumeTorrent(1);
      expect(engine.resumeCalls, isEmpty);

      // Recheck clears the completed state; the next completion is a new event.
      engine.setTorrents(<TorrentSnapshot>[_snapshot(complete: false)]);
      await pumpEventQueue();
      engine.setTorrents(<TorrentSnapshot>[_snapshot(complete: true)]);
      await pumpEventQueue();
      expect(engine.pauseCalls, <int>[1, 1]);
      expect(events, hasLength(2));
    },
  );

  test('restored already-complete torrents stay silent', () async {
    final (:container, :engine, :store) = await _setup();
    final controller = container.read(downloadsControllerProvider.notifier);
    final events = <TorrentCompletedEvent>[];
    final subscription = controller.completedEvents.listen(events.add);
    addTearDown(subscription.cancel);

    engine.setTorrents(<TorrentSnapshot>[_snapshot(complete: true)]);
    await pumpEventQueue();

    expect(engine.pauseCalls, <int>[1]);
    expect(store.entries.single.paused, isTrue);
    expect(events, isEmpty);
  });
}
