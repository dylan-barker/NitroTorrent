import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

const String _v1Prefix = 'v1:';
const String _v2Prefix = 'v2:';
const String _filePrefix = 'file:';

/// Stable duplicate-detection keys for a magnet link.
///
/// Keys are normalised info hashes (`v1:` SHA-1 or `v2:` SHA-256), so the
/// same torrent pasted as hex or Base32, or added as a `.torrent` file, maps
/// to the same key. Returns an empty list when no supported `xt` is present.
List<String> magnetIdentityKeys(String magnetUri) {
  final uri = Uri.tryParse(magnetUri.trim());
  if (uri == null) return const <String>[];

  final keys = <String>{};
  for (final value in uri.queryParametersAll['xt'] ?? const <String>[]) {
    final normalized = value.trim().toLowerCase();
    if (normalized.startsWith('urn:btih:')) {
      final hash = _normalizeBtih(normalized.substring('urn:btih:'.length));
      if (hash != null) keys.add('$_v1Prefix$hash');
    } else if (normalized.startsWith('urn:btmh:')) {
      final hash = _normalizeBtmh(normalized.substring('urn:btmh:'.length));
      if (hash != null) keys.add('$_v2Prefix$hash');
    }
  }
  return keys.toList(growable: false);
}

/// Stable duplicate-detection keys for a `.torrent` file.
///
/// The top-level `info` dictionary yields the v1 (SHA-1) and v2 (SHA-256)
/// info hashes, which match magnet keys. A digest of the whole file catches
/// identical files whose info dictionary cannot be parsed. Throws when the
/// file cannot be read.
Future<List<String>> torrentFileIdentityKeys(String filePath) async {
  final bytes = await File(filePath).readAsBytes();
  final keys = <String>{};
  final info = _findInfoDictionary(bytes);
  if (info != null) {
    keys.add('$_v1Prefix${sha1.convert(info)}');
    keys.add('$_v2Prefix${sha256.convert(info)}');
  }
  keys.add('$_filePrefix${sha256.convert(bytes)}');
  return keys.toList(growable: false);
}

String? _normalizeBtih(String value) {
  if (value.length == 40 && _isHex(value)) return value;
  final decoded = _decodeBase32(value);
  if (decoded != null && decoded.length == 20) return _toHex(decoded);
  return null;
}

String? _normalizeBtmh(String value) {
  if (value.length == 64 && _isHex(value)) return value;
  if (value.length == 68 && value.startsWith('1220') && _isHex(value)) {
    return value.substring(4);
  }
  final decoded = _decodeBase32(value);
  if (decoded == null) return null;
  if (decoded.length == 32) return _toHex(decoded);
  if (decoded.length == 34 && decoded[0] == 0x12 && decoded[1] == 0x20) {
    return _toHex(decoded.sublist(2));
  }
  return null;
}

bool _isHex(String value) => RegExp(r'^[0-9a-f]+$').hasMatch(value);

String _toHex(List<int> bytes) {
  final buffer = StringBuffer();
  for (final byte in bytes) {
    buffer.write(byte.toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

List<int>? _decodeBase32(String input) {
  final normalized = input.toUpperCase();
  var buffer = 0;
  var bits = 0;
  final output = <int>[];
  for (final unit in normalized.codeUnits) {
    final index = _base32Index(unit);
    if (index < 0) return null;
    buffer = (buffer << 5) | index;
    bits += 5;
    if (bits >= 8) {
      bits -= 8;
      output.add((buffer >> bits) & 0xff);
      buffer &= (1 << bits) - 1;
    }
  }
  return output;
}

int _base32Index(int unit) {
  if (unit >= 65 && unit <= 90) return unit - 65;
  if (unit >= 50 && unit <= 55) return unit - 24;
  return -1;
}

/// Returns the raw bytes of the top-level `info` value, or null.
List<int>? _findInfoDictionary(List<int> bytes) {
  try {
    final scanner = _BencodeScanner(bytes);
    return scanner.readTopLevelInfo();
  } on FormatException {
    return null;
  }
}

class _BencodeScanner {
  _BencodeScanner(this.bytes);

  final List<int> bytes;
  int offset = 0;

  List<int>? readTopLevelInfo() {
    if (!_expect(_char('d'))) return null;

    while (offset < bytes.length && bytes[offset] != _char('e')) {
      final key = _readString();
      if (key == null) return null;
      final valueStart = offset;
      if (!_skipValue(0)) return null;
      final valueEnd = offset;
      if (key == 'info') return bytes.sublist(valueStart, valueEnd);
    }
    return null;
  }

  bool _expect(int value) {
    if (offset >= bytes.length || bytes[offset] != value) return false;
    offset++;
    return true;
  }

  String? _readString() {
    final length = _readLength();
    if (length == null || length < 0 || offset + length > bytes.length) {
      return null;
    }
    final value = utf8.decode(
      bytes.sublist(offset, offset + length),
      allowMalformed: true,
    );
    offset += length;
    return value;
  }

  int? _readLength() {
    final start = offset;
    while (offset < bytes.length && _isDigit(bytes[offset])) {
      offset++;
    }
    if (offset == start ||
        offset >= bytes.length ||
        bytes[offset] != _char(':')) {
      return null;
    }
    final digits = String.fromCharCodes(bytes.sublist(start, offset));
    offset++;
    return int.tryParse(digits);
  }

  bool _skipValue(int depth) {
    if (depth > 64 || offset >= bytes.length) return false;
    final first = bytes[offset];
    if (first == _char('i')) {
      offset++;
      final end = bytes.indexOf(_char('e'), offset);
      if (end < 0) return false;
      offset = end + 1;
      return true;
    }
    if (first == _char('l')) {
      offset++;
      while (offset < bytes.length && bytes[offset] != _char('e')) {
        if (!_skipValue(depth + 1)) return false;
      }
      return _expect(_char('e'));
    }
    if (first == _char('d')) {
      offset++;
      while (offset < bytes.length && bytes[offset] != _char('e')) {
        if (_readString() == null) return false;
        if (!_skipValue(depth + 1)) return false;
      }
      return _expect(_char('e'));
    }
    if (_isDigit(first)) {
      final length = _readLength();
      if (length == null || length < 0 || offset + length > bytes.length) {
        return false;
      }
      offset += length;
      return true;
    }
    return false;
  }

  static int _char(String value) => value.codeUnitAt(0);
  static bool _isDigit(int value) => value >= 48 && value <= 57;
}
