import '../../../data/torrent_engine/torrent_engine.dart';

/// Builds engine file priorities for [files], where 1 downloads a file and 0
/// skips it. Returns null when [selectedIndexes] matches none of the files.
List<int>? buildFilePriorities(
  List<TorrentFile> files,
  Set<int> selectedIndexes,
) {
  if (files.isEmpty) return null;
  var maxIndex = -1;
  for (final file in files) {
    if (file.index > maxIndex) maxIndex = file.index;
  }
  if (maxIndex < 0) return null;
  final priorities = List<int>.filled(maxIndex + 1, 0);
  var selectedCount = 0;
  for (final file in files) {
    if (file.index >= 0 && selectedIndexes.contains(file.index)) {
      priorities[file.index] = 1;
      selectedCount++;
    }
  }
  return selectedCount == 0 ? null : priorities;
}

/// Whether [selectedIndexes] selects every file in [files].
bool selectsAllFiles(List<TorrentFile> files, Set<int> selectedIndexes) {
  if (files.isEmpty) return true;
  return files.every((file) => selectedIndexes.contains(file.index));
}

/// The selected files of [files], defaulting to every file when [selection]
/// is null.
Set<int> effectiveFileSelection(List<TorrentFile> files, Set<int>? selection) {
  if (selection == null) {
    return <int>{for (final file in files) file.index};
  }
  final available = <int>{for (final file in files) file.index};
  return selection.intersection(available);
}
