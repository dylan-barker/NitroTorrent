/// Human-readable sizes and transfer rates shown in torrent rows.
library;

const List<String> _byteUnits = <String>['B', 'KB', 'MB', 'GB', 'TB'];

/// Formats a byte count with binary units (1 KB = 1024 B).
String formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < _byteUnits.length - 1) {
    value /= 1024;
    unit++;
  }
  if (unit == 0) return '${bytes.round()} B';
  final digits = value >= 100 ? 0 : 1;
  final text = value.toStringAsFixed(digits);
  final trimmed = digits == 0 ? text : text.replaceFirst(RegExp(r'\.0$'), '');
  return '$trimmed ${_byteUnits[unit]}';
}

/// Formats a byte-per-second rate, for example `1.5 MB/s`.
String formatTransferRate(int bytesPerSecond) {
  if (bytesPerSecond <= 0) return '0 B/s';
  return '${formatBytes(bytesPerSecond)}/s';
}
