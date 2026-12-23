import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_identity.dart';

void main() {
  group('magnetIdentityKeys', () {
    test('normalises v1 hex and Base32 info hashes', () {
      final hex = '0123456789ABCDEF0123456789ABCDEF01234567'.toLowerCase();
      expect(
        magnetIdentityKeys('magnet:?xt=urn:btih:${hex.toUpperCase()}'),
        <String>['v1:$hex'],
      );
      expect(
        magnetIdentityKeys(
          'magnet:?xt=urn:btih:${List<String>.filled(32, 'A').join()}',
        ),
        <String>['v1:${List<String>.filled(40, '0').join()}'],
      );
    });

    test('normalises v2 hex and multihash values', () {
      final hash = List<String>.filled(64, 'a').join();
      expect(magnetIdentityKeys('magnet:?xt=urn:btmh:$hash'), <String>[
        'v2:$hash',
      ]);
      expect(magnetIdentityKeys('magnet:?xt=urn:btmh:1220$hash'), <String>[
        'v2:$hash',
      ]);
    });

    test('returns no keys for unsupported xt values', () {
      expect(magnetIdentityKeys('magnet:?dn=Example'), isEmpty);
      expect(magnetIdentityKeys('not a magnet'), isEmpty);
    });
  });

  test('file info hashes match magnet identity keys', () async {
    final directory = await Directory.systemTemp.createTemp('nitro_identity_');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });

    final info = utf8.encode('d4:name4:teste');
    final torrent = <int>[
      ...utf8.encode('d'),
      ...utf8.encode('4:info'),
      ...info,
      ...utf8.encode('e'),
    ];
    final file = File('${directory.path}/test.torrent');
    await file.writeAsBytes(torrent);

    final fileKeys = await torrentFileIdentityKeys(file.path);
    final v1 = sha1.convert(info).toString();
    final v2 = sha256.convert(info).toString();

    expect(fileKeys, contains('v1:$v1'));
    expect(fileKeys, contains('v2:$v2'));
    expect(
      fileKeys.any(magnetIdentityKeys('magnet:?xt=urn:btih:$v1').contains),
      isTrue,
    );
  });

  test('identical files get the same whole-file key', () async {
    final directory = await Directory.systemTemp.createTemp('nitro_identity_');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final first = File('${directory.path}/first.torrent');
    final second = File('${directory.path}/second.torrent');
    await first.writeAsBytes(<int>[1, 2, 3]);
    await second.writeAsBytes(<int>[1, 2, 3]);

    final firstKeys = await torrentFileIdentityKeys(first.path);
    final secondKeys = await torrentFileIdentityKeys(second.path);

    expect(firstKeys.first, startsWith('file:'));
    expect(firstKeys, containsAll(secondKeys));
    expect(
      firstKeys.where((key) => key.startsWith('file:')).single,
      secondKeys.where((key) => key.startsWith('file:')).single,
    );
  });
}
