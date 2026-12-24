import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'preferences_store.dart';

/// Where a saved session entry gets the torrent when the app restarts.
enum SavedTorrentSource { magnet, torrentFile }

/// One torrent remembered across app restarts.
@immutable
class SavedTorrentEntry {
  const SavedTorrentEntry({
    required this.key,
    required this.source,
    required this.value,
    required this.savePath,
    this.paused = false,
    this.selectedFiles,
  });

  /// Stable app-side id used to update or remove this entry.
  final String key;

  final SavedTorrentSource source;

  /// Magnet URI, or the app-owned copy of a `.torrent` file.
  final String value;

  /// Folder the torrent was added under.
  final String savePath;

  /// Whether the user had paused this torrent.
  final bool paused;

  /// Native file indexes the user chose to download, or null when every file
  /// is wanted.
  final Set<int>? selectedFiles;

  SavedTorrentEntry copyWith({bool? paused, Set<int>? selectedFiles}) {
    return SavedTorrentEntry(
      key: key,
      source: source,
      value: value,
      savePath: savePath,
      paused: paused ?? this.paused,
      selectedFiles: selectedFiles ?? this.selectedFiles,
    );
  }

  Map<String, Object?> toJson() {
    final selected = selectedFiles;
    return <String, Object?>{
      'key': key,
      'source': source.name,
      'value': value,
      'savePath': savePath,
      'paused': paused,
      if (selected != null) 'selectedFiles': selected.toList()..sort(),
    };
  }

  static SavedTorrentEntry? fromJson(Map<String, Object?> json) {
    final key = json['key'];
    final sourceName = json['source'];
    final value = json['value'];
    final savePath = json['savePath'];
    final paused = json['paused'];
    final rawSelected = json['selectedFiles'];
    if (key is! String ||
        key.isEmpty ||
        value is! String ||
        value.trim().isEmpty ||
        savePath is! String ||
        savePath.trim().isEmpty ||
        sourceName is! String) {
      return null;
    }
    SavedTorrentSource? source;
    for (final candidate in SavedTorrentSource.values) {
      if (candidate.name == sourceName) source = candidate;
    }
    if (source == null) return null;
    Set<int>? selectedFiles;
    if (rawSelected is List) {
      final parsed = <int>{
        for (final item in rawSelected)
          if (item is int && item >= 0) item,
      };
      if (parsed.isNotEmpty) selectedFiles = parsed;
    }
    return SavedTorrentEntry(
      key: key,
      source: source,
      value: value,
      savePath: savePath,
      paused: paused is bool && paused,
      selectedFiles: selectedFiles,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is SavedTorrentEntry &&
            other.key == key &&
            other.source == source &&
            other.value == value &&
            other.savePath == savePath &&
            other.paused == paused &&
            setEquals(other.selectedFiles, selectedFiles);
  }

  @override
  int get hashCode => Object.hash(
    key,
    source,
    value,
    savePath,
    paused,
    selectedFiles == null ? null : Object.hashAllUnordered(selectedFiles!),
  );
}

/// Persistence for the app's remembered torrent session.
abstract interface class TorrentSessionStore {
  Future<List<SavedTorrentEntry>> read();

  Future<void> write(List<SavedTorrentEntry> entries);

  /// Copies a `.torrent` file into app-owned storage and returns its path.
  Future<String> importTorrentFile(String sourcePath);
}

/// SharedPreferences-backed session list with app-owned `.torrent` copies.
class FileTorrentSessionStore implements TorrentSessionStore {
  FileTorrentSessionStore(
    this._preferences, {
    Future<Directory> Function()? directoryProvider,
  }) : _directoryProvider = directoryProvider ?? _defaultDirectory;

  final SharedPreferences _preferences;
  final Future<Directory> Function() _directoryProvider;

  static Future<Directory> _defaultDirectory() async {
    final support = await getApplicationSupportDirectory();
    final directory = Directory(p.join(support.path, 'torrents'));
    if (!directory.existsSync()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  @override
  Future<List<SavedTorrentEntry>> read() async {
    final raw = _preferences.getString(PreferenceKeys.torrentSession);
    if (raw == null || raw.trim().isEmpty) return <SavedTorrentEntry>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <SavedTorrentEntry>[];
      final entries = <SavedTorrentEntry>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final parsed = SavedTorrentEntry.fromJson(
          Map<String, Object?>.from(item),
        );
        if (parsed != null) entries.add(parsed);
      }
      return entries;
    } catch (error) {
      debugPrint('[NitroTorrent] Could not read saved torrent session: $error');
      return <SavedTorrentEntry>[];
    }
  }

  @override
  Future<void> write(List<SavedTorrentEntry> entries) {
    return _preferences.setString(
      PreferenceKeys.torrentSession,
      jsonEncode(entries.map((entry) => entry.toJson()).toList()),
    );
  }

  @override
  Future<String> importTorrentFile(String sourcePath) async {
    final bytes = await File(sourcePath).readAsBytes();
    final directory = await _directoryProvider();
    if (!directory.existsSync()) {
      await directory.create(recursive: true);
    }
    final name = p.basename(sourcePath);
    final safeName = name.isEmpty ? 'torrent.torrent' : name;
    final target = File(
      p.join(
        directory.path,
        '${DateTime.now().microsecondsSinceEpoch}_$safeName',
      ),
    );
    await target.writeAsBytes(bytes, flush: true);
    return target.path;
  }
}

final torrentSessionStoreProvider = Provider<TorrentSessionStore>((ref) {
  return FileTorrentSessionStore(ref.watch(sharedPreferencesProvider));
});
