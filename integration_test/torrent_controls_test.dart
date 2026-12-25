import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:libtorrent_dart/libtorrent_dart.dart' show loadTorrentFile;
import 'package:nitro_torrent/data/torrent_engine/libtorrent_dart_engine.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';

const String _magnet =
    'magnet:?xt=urn:btih:0123456789abcdef0123456789abcdef01234567';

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

List<int> _twoFileTorrent() {
  final hash = sha1.convert(utf8.encode('helloworld')).bytes;
  final info = <int>[
    ...utf8.encode(
      'd5:filesld6:lengthi5e4:pathl9:data1.txteed6:lengthi5e4:pathl9:'
      'data2.txteee4:name4:root12:piece lengthi16384e6:pieces20:',
    ),
    ...hash,
    ...utf8.encode('e'),
  ];
  return <int>[...utf8.encode('d4:info'), ...info, ...utf8.encode('e')];
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('real adapter pauses, resumes, rechecks and removes', (
    tester,
  ) async {
    final scratch = Directory('build/integration_controls_tmp')
      ..createSync(recursive: true);
    final directory = scratch.createTempSync('nitro_controls_');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });

    final engine = LibtorrentDartEngine();
    await engine.initialize(
      TorrentEngineConfig(downloadDirectory: directory.path),
    );
    final id = await engine.addMagnet(_magnet, savePath: directory.path);
    await _waitFor(
      tester,
      () => engine.currentTorrents.containsKey(id),
      description: 'magnet torrent to appear',
    );

    await engine.pauseTorrent(id);
    await _waitFor(
      tester,
      () => engine.currentTorrents[id]?.isPaused == true,
      description: 'torrent to pause',
    );
    await engine.resumeTorrent(id);
    await _waitFor(
      tester,
      () => engine.currentTorrents[id]?.isPaused == false,
      description: 'torrent to resume',
    );
    await engine.recheckTorrent(id);
    final files = await engine.getTorrentFiles(id);
    expect(files, isEmpty);

    await engine.removeTorrent(id, deleteFiles: false);
    await _waitFor(
      tester,
      () => !engine.currentTorrents.containsKey(id),
      description: 'torrent to be removed',
    );
    await engine.shutdown();
    expect(engine.isInitialized, isFalse);
  });

  testWidgets('real deletion only happens with deleteFiles true', (
    tester,
  ) async {
    final scratch = Directory('build/integration_controls_tmp')
      ..createSync(recursive: true);
    final directory = scratch.createTempSync('nitro_remove_');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final dataFile = File('${directory.path}/data.txt')
      ..writeAsStringSync('hello');
    final torrentFile = File('${directory.path}/one.torrent')
      ..writeAsBytesSync(_oneFileTorrent());
    final partFile = File(
      '${directory.path}${Platform.pathSeparator}.'
      '${loadTorrentFile(torrentFile.path).infohashHex}.parts',
    )..writeAsStringSync('parts');

    final engine = LibtorrentDartEngine();
    await engine.initialize(
      TorrentEngineConfig(downloadDirectory: directory.path),
    );

    Future<int> addCompleteTorrent() async {
      final id = await engine.addTorrentFile(
        torrentFile.path,
        savePath: directory.path,
      );
      await _waitFor(
        tester,
        () => engine.currentTorrents[id]?.isComplete == true,
        description: 'existing file to verify as complete',
      );
      final files = await engine.getTorrentFiles(id);
      expect(files, hasLength(1));
      expect(files.single.size, 5);
      expect(files.single.downloadedBytes, 5);
      return id;
    }

    final keptId = await addCompleteTorrent();
    expect(partFile.existsSync(), isTrue);
    await engine.removeTorrent(keptId, deleteFiles: false);
    await _waitFor(
      tester,
      () => !engine.currentTorrents.containsKey(keptId),
      description: 'torrent to be removed with files kept',
    );
    expect(dataFile.existsSync(), isTrue);
    expect(partFile.existsSync(), isFalse);

    final deletedId = await addCompleteTorrent();
    await engine.removeTorrent(deletedId, deleteFiles: true);
    await _waitFor(
      tester,
      () => !engine.currentTorrents.containsKey(deletedId),
      description: 'torrent to be removed with files deleted',
    );
    await _waitFor(
      tester,
      () => !dataFile.existsSync(),
      description: 'downloaded file to be deleted',
    );
    expect(dataFile.existsSync(), isFalse);

    await engine.shutdown();
    expect(engine.isInitialized, isFalse);
  });

  testWidgets('real adapter lists files and applies file priorities', (
    tester,
  ) async {
    final scratch = Directory('build/integration_controls_tmp')
      ..createSync(recursive: true);
    final directory = scratch.createTempSync('nitro_priorities_');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final media = Directory('${directory.path}/root')..createSync();
    File('${media.path}/data1.txt').writeAsStringSync('hello');
    File('${media.path}/data2.txt').writeAsStringSync('world');
    final torrentFile = File('${directory.path}/two.torrent')
      ..writeAsBytesSync(_twoFileTorrent());

    final engine = LibtorrentDartEngine();
    await engine.initialize(
      TorrentEngineConfig(downloadDirectory: directory.path),
    );
    final id = await engine.addTorrentFile(
      torrentFile.path,
      savePath: directory.path,
      startPaused: true,
    );
    await _waitFor(
      tester,
      () => engine.currentTorrents[id]?.hasMetadata == true,
      description: 'multi-file torrent metadata',
    );
    final files = await engine.getTorrentFiles(id);
    expect(files, hasLength(2));
    expect(
      files.map((file) => file.path.split(RegExp(r'[\\/]')).last),
      containsAll(<String>['data1.txt', 'data2.txt']),
    );

    await engine.setFilePriorities(id, const <int>[1, 0]);
    await _waitFor(
      tester,
      () => engine.currentTorrents[id]?.isPaused == false,
      description: 'torrent to resume after file priorities',
    );
    await engine.pauseTorrent(id);
    await _waitFor(
      tester,
      () => engine.currentTorrents[id]?.isPaused == true,
      description: 'torrent to pause again',
    );
    await engine.setFilePriorities(id, const <int>[0, 1]);
    await _waitFor(
      tester,
      () => engine.currentTorrents[id]?.isPaused == false,
      description: 'torrent to resume after changing priorities',
    );
    // Pause again afterwards, matching the details screen's behaviour.
    await engine.pauseTorrent(id);
    await _waitFor(
      tester,
      () => engine.currentTorrents[id]?.isPaused == true,
      description: 'paused torrent to stay paused after changes',
    );

    await engine.removeTorrent(id, deleteFiles: false);
    await _waitFor(
      tester,
      () => !engine.currentTorrents.containsKey(id),
      description: 'torrent to be removed',
    );
    await engine.shutdown();
    expect(engine.isInitialized, isFalse);
  });
}
