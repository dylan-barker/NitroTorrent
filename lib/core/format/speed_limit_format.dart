/// Shared helpers for entering and showing global speed limits.
///
/// The engine works in bytes per second with 0 meaning unlimited. The UI lets
/// people enter a limit in MB/s (MiB/s, 1 MB/s = 1,048,576 bytes/s).
library;

const int bytesPerMb = 1024 * 1024;
const double maxSpeedLimitMb = 1000000;

/// Formats bytes per second as MB/s without trailing zeros (e.g. "2.5").
/// Returns an empty string for 0 (unlimited).
String formatSpeedLimitMb(int bytesPerSecond) {
  if (bytesPerSecond <= 0) return '';
  final value = bytesPerSecond / bytesPerMb;
  final fixed = value.toStringAsFixed(2);
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}

/// Parses a user-entered MB/s value. Returns null when it is not a finite
/// number greater than zero.
double? parseSpeedLimitMb(String raw) {
  final normalized = raw.trim().replaceAll(',', '.');
  if (normalized.isEmpty) return null;
  final value = double.tryParse(normalized);
  if (value == null || !value.isFinite || value <= 0) return null;
  return value;
}

/// Converts MB/s to bytes per second (at least 1 byte/s for positive input).
int speedLimitMbToBytes(double megabytesPerSecond) {
  final bytes = (megabytesPerSecond * bytesPerMb).round();
  return bytes < 1 ? 1 : bytes;
}

/// Inline validator for a speed-limit text field. Returns null when valid.
String? validateSpeedLimitInput(String? raw, {required bool unlimited}) {
  if (unlimited) return null;
  final text = raw?.trim() ?? '';
  if (text.isEmpty) {
    return 'Enter a speed limit, or turn on Unlimited.';
  }
  final value = parseSpeedLimitMb(text);
  if (value == null || value <= 0) {
    return 'Enter a number greater than 0.';
  }
  if (value > maxSpeedLimitMb) {
    return 'Enter 1,000,000 MB/s or less.';
  }
  return null;
}
