import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

/// Selects a `.torrent` file for the add flow behind a testable interface.
abstract interface class TorrentFilePicker {
  /// Opens the native file picker. Returns the chosen path, or null when the
  /// user cancels.
  Future<String?> pickTorrentFile();
}

/// Real implementation backed by `file_selector`.
class PlatformTorrentFilePicker implements TorrentFilePicker {
  const PlatformTorrentFilePicker();

  @override
  Future<String?> pickTorrentFile() async {
    const group = XTypeGroup(
      label: 'Torrent files',
      extensions: <String>['torrent'],
    );
    final file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[group],
      confirmButtonText: 'Choose torrent',
    );
    if (file == null) return null;
    final trimmed = file.path.trim();
    return trimmed.isEmpty ? null : p.normalize(trimmed);
  }
}

final torrentFilePickerProvider = Provider<TorrentFilePicker>((ref) {
  return const PlatformTorrentFilePicker();
});
