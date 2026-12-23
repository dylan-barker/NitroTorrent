import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:melon_libtorrent/melon_libtorrent.dart';
import 'package:nitro_torrent/data/torrent_engine/melon_torrent_engine.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('real adapter initializes, exposes state and shuts down', (
    tester,
  ) async {
    // Keep the scratch folder inside the workspace so the test also runs
    // when the host process may only write to the project directory.
    final scratch = Directory('build/integration_engine_adapter_tmp')
      ..createSync(recursive: true);
    final directory = scratch.createTempSync('nitro_torrent_adapter_');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });

    final engine = MelonTorrentEngine();
    final session = await engine.initialize(
      TorrentEngineConfig(downloadDirectory: directory.path),
    );

    expect(engine.isInitialized, isTrue);
    expect(session.libraryVersion, isNotEmpty);
    expect(session.downloadDirectory, directory.path);
    expect(engine.currentTorrents, isEmpty);

    final update = await engine.snapshots.first.timeout(
      const Duration(seconds: 5),
    );
    expect(update, isEmpty);

    await engine.shutdown();
    expect(engine.isInitialized, isFalse);
    expect(engine.currentTorrents, isEmpty);
    expect(MelonLibtorrent.isInitialized, isFalse);
  });
}
