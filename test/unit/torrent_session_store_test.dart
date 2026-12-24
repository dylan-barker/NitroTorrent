import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/persistence/preferences_store.dart';
import 'package:nitro_torrent/data/persistence/torrent_session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferences> _preferences([
  Map<String, Object> values = const {},
]) {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

void main() {
  test('writes and reads saved torrent entries', () async {
    final prefs = await _preferences();
    final directory = await Directory.systemTemp.createTemp('nitro_store_');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final store = FileTorrentSessionStore(
      prefs,
      directoryProvider: () async => directory,
    );
    const entries = <SavedTorrentEntry>[
      SavedTorrentEntry(
        key: 'magnet-1',
        source: SavedTorrentSource.magnet,
        value: 'magnet:?xt=urn:btih:0123456789abcdef0123456789abcdef01234567',
        savePath: '/downloads',
        paused: true,
      ),
      SavedTorrentEntry(
        key: 'file-2',
        source: SavedTorrentSource.torrentFile,
        value: '/app/torrents/one.torrent',
        savePath: '/other',
        selectedFiles: <int>{2, 0},
      ),
      SavedTorrentEntry(
        key: 'file-3',
        source: SavedTorrentSource.torrentFile,
        value: '/app/torrents/two.torrent',
        savePath: '/other',
        selectedFiles: <int>{1},
      ),
    ];

    await store.write(entries);

    expect(await store.read(), entries);
  });

  test('parses saved selections and ignores invalid selection items', () async {
    final prefs = await _preferences(<String, Object>{
      PreferenceKeys.torrentSession:
          '[{"key":"ok","source":"magnet","value":"magnet:?xt=urn:btih:'
          '0123456789abcdef0123456789abcdef01234567","savePath":"/d",'
          '"selectedFiles":[1,0,1,-2,"x"]},'
          '{"key":"none","source":"magnet","value":"magnet:?xt=urn:btih:'
          '0123456789abcdef0123456789abcdef01234567","savePath":"/d",'
          '"selectedFiles":[]}]',
    });
    final entries = await FileTorrentSessionStore(prefs).read();

    expect(entries, hasLength(2));
    expect(entries.first.selectedFiles, <int>{0, 1});
    expect(entries.last.selectedFiles, isNull);
  });

  test('ignores malformed session data and invalid entries', () async {
    final invalidJson = await _preferences(<String, Object>{
      PreferenceKeys.torrentSession: '{not-json',
    });
    final invalidStore = FileTorrentSessionStore(invalidJson);
    expect(await invalidStore.read(), isEmpty);

    final mixed = await _preferences(<String, Object>{
      PreferenceKeys.torrentSession:
          '[{"key":"ok","source":"magnet","value":"magnet:?xt=urn:btih:'
          '0123456789abcdef0123456789abcdef01234567","savePath":"/d"},'
          '{"key":"bad","source":"unknown","value":"x","savePath":"/d"},'
          '{"source":"magnet","value":"x","savePath":"/d"}]',
    });
    final mixedStore = FileTorrentSessionStore(mixed);
    final entries = await mixedStore.read();
    expect(entries, hasLength(1));
    expect(entries.single.key, 'ok');
  });

  test('imports a .torrent file into app-owned storage', () async {
    final prefs = await _preferences();
    final sourceDir = await Directory.systemTemp.createTemp('nitro_store_src_');
    final targetDir = await Directory.systemTemp.createTemp('nitro_store_dst_');
    addTearDown(() {
      if (sourceDir.existsSync()) sourceDir.deleteSync(recursive: true);
      if (targetDir.existsSync()) targetDir.deleteSync(recursive: true);
    });
    final source = File('${sourceDir.path}/one.torrent');
    await source.writeAsBytes(<int>[1, 2, 3, 4]);
    final store = FileTorrentSessionStore(
      prefs,
      directoryProvider: () async => targetDir,
    );

    final importedPath = await store.importTorrentFile(source.path);

    expect(importedPath, isNot(source.path));
    expect(File(importedPath).existsSync(), isTrue);
    expect(await File(importedPath).readAsBytes(), <int>[1, 2, 3, 4]);
  });
}
