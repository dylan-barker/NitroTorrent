import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/core/format/byte_format.dart';

void main() {
  test('formats byte counts with binary units', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(-5), '0 B');
    expect(formatBytes(512), '512 B');
    expect(formatBytes(1024), '1 KB');
    expect(formatBytes(1536), '1.5 KB');
    expect(formatBytes(1024 * 1024), '1 MB');
    expect(formatBytes(150 * 1024 * 1024), '150 MB');
    expect(formatBytes(3 * 1024 * 1024 * 1024), '3 GB');
  });

  test('formats transfer rates with a per-second suffix', () {
    expect(formatTransferRate(0), '0 B/s');
    expect(formatTransferRate(1536), '1.5 KB/s');
  });
}
