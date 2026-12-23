import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_input.dart';

void main() {
  group('magnetLinkValidationError', () {
    test('accepts BitTorrent v1 and v2 magnet links', () {
      expect(
        magnetLinkValidationError(
          'magnet:?xt=urn:btih:0123456789abcdef0123456789abcdef01234567',
        ),
        isNull,
      );
      expect(
        magnetLinkValidationError(
          '  magnet:?xt=urn:btmh:1220abcdef&dn=Example  ',
        ),
        isNull,
      );
    });

    test('rejects empty, malformed and hashless links', () {
      expect(magnetLinkValidationError('   '), 'Paste a magnet link to add.');
      expect(
        magnetLinkValidationError('https://example.com/file.torrent'),
        contains('magnet:?'),
      );
      expect(
        magnetLinkValidationError('magnet:?dn=Example'),
        contains('missing a torrent hash'),
      );
      expect(
        magnetLinkValidationError('magnet:?xt=urn:btih:'),
        contains('missing a torrent hash'),
      );
      expect(
        magnetLinkValidationError('magnet:?xt=urn:btih:abc def'),
        contains('contains spaces'),
      );
    });
  });

  group('torrentFileValidationError', () {
    test('accepts a .torrent path', () {
      expect(torrentFileValidationError('C:/files/Debian.TORRENT'), isNull);
    });

    test('rejects missing and non-torrent files', () {
      expect(torrentFileValidationError(null), 'Choose a .torrent file.');
      expect(torrentFileValidationError(''), 'Choose a .torrent file.');
      expect(
        torrentFileValidationError('C:/files/readme.txt'),
        'Choose a file ending in .torrent.',
      );
    });
  });
}
