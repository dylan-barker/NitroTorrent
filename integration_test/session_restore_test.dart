import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nitro_torrent/data/persistence/torrent_session_store.dart';
import 'package:nitro_torrent/data/torrent_engine/libtorrent_dart_engine.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';
import 'package:nitro_torrent/features/downloads/application/torrent_session_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _waitFor(
  WidgetTester tester,
  bool Function() condition, {
  required String description,
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(end)) {
      fail('Timed out waiting for $description');
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
}

List<int> _oneFileTorrent() {
  final hash = sha1.convert(utf8.encode('hello')).bytes;
  final info = <int>[
    ...utf8.encode(
      'd6:lengthi5e4:name8:data.txt12:piece lengthi16384e6:pieces20:',
    ),
    ...hash,
    ...utf8.encode('e'),
  ];
  return <int>[...utf8.encode('d4:info'), ...info, ...utf8.encode('e')];
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('real session restores remembered torrent after restart', (
    tester,
  ) async {
    final scratch = Directory('build/integration_session_tmp')
      ..createSync(recursive: true);
    final downloads = scratch.createTempSync('nitro_downloads_');
    final metadata = scratch.createTempSync('nitro_metadata_');
    addTearDown(() {
      if (downloads.existsSync()) downloads.deleteSync(recursive: true);
      if (metadata.existsSync()) metadata.deleteSync(recursive: true);
    });
    final dataFile = File('${downloads.path}/data.txt')
      ..writeAsStringSync('hello');
    final torrentFile = File('${metadata.path}/one.torrent')
      ..writeAsBytesSync(_oneFileTorrent());

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await SharedPreferences.getInstance();
    final store = FileTorrentSessionStore(
      preferences,
      directoryProvider: () async => metadata,
    );

    final firstEngine = LibtorrentDartEngine();
    await firstEngine.initialize(
      TorrentEngineConfig(
        downloadDirectory: downloads.path,
        downloadLimitBps: 1024 * 1024,
        uploadLimitBps: 512 * 1024,
      ),
    );
    final firstService = TorrentSessionService(store, firstEngine);
    final id = await firstEngine.addTorrentFile(
      torrentFile.path,
      savePath: downloads.path,
    );
    await firstService.recordTorrentFileAdded(
      torrentId: id,
      sourcePath: torrentFile.path,
      savePath: downloads.path,
    );
    await _waitFor(
      tester,
      () => firstEngine.currentTorrents[id]?.isComplete == true,
      description: 'first engine to verify the existing file',
    );
    await firstEngine.pauseTorrent(id);
    await _waitFor(
      tester,
      () => firstEngine.currentTorrents[id]?.isPaused == true,
      description: 'first engine to pause',
    );
    await firstService.setPaused(id, paused: true);
    await firstEngine.applySpeedLimits(downloadLimitBps: 0, uploadLimitBps: 0);
    await firstEngine.shutdown();
    expect(firstEngine.isInitialized, isFalse);

    final secondEngine = LibtorrentDartEngine();
    await secondEngine.initialize(
      TorrentEngineConfig(downloadDirectory: downloads.path),
    );
    final secondService = TorrentSessionService(store, secondEngine);
    await secondService.restore();
    await _waitFor(tester, () {
      final values = secondEngine.currentTorrents.values;
      return values.length == 1 && values.single.savePath == downloads.path;
    }, description: 'restored torrent to appear with its saved folder');
    final restored = secondEngine.currentTorrents.values.single;
    expect(restored.isPaused, isTrue);
    expect(restored.savePath, downloads.path);
    expect(restored.hasMetadata, isTrue);

    await secondEngine.resumeTorrent(restored.id);
    await _waitFor(
      tester,
      () => secondEngine.currentTorrents[restored.id]?.isComplete == true,
      description: 'restored torrent to verify the existing file',
    );
    expect(dataFile.existsSync(), isTrue);

    await secondEngine.removeTorrent(restored.id, deleteFiles: false);
    await _waitFor(
      tester,
      () => secondEngine.currentTorrents.isEmpty,
      description: 'restored torrent to be removed',
    );
    expect(dataFile.existsSync(), isTrue);
    await secondEngine.shutdown();
    expect(secondEngine.isInitialized, isFalse);
  });
}
