import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/app/app.dart';
import 'package:nitro_torrent/data/persistence/preferences_store.dart';
import 'package:nitro_torrent/data/persistence/torrent_session_store.dart';
import 'package:nitro_torrent/data/platform/directory_service.dart';
import 'package:nitro_torrent/data/platform/torrent_file_picker.dart';
import 'package:nitro_torrent/data/torrent_engine/engine_probe.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_torrent_engine.dart';

/// A folder that fake directory services treat as valid by default.
const String defaultTestDirectory = '/home/tester/Downloads';

/// Returns a mock-backed [SharedPreferences] seeded with [values].
Future<SharedPreferences> createTestPreferences([
  Map<String, Object> values = const <String, Object>{},
]) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

/// Preferences for an app that has already completed onboarding.
Future<SharedPreferences> createOnboardedPreferences({
  String directory = defaultTestDirectory,
  Map<String, Object> values = const <String, Object>{},
}) {
  return createTestPreferences(<String, Object>{
    PreferenceKeys.onboardingComplete: true,
    PreferenceKeys.downloadDirectory: directory,
    ...values,
  });
}

/// Deterministic engine probe result for widget tests.
class FakeEngineProbe implements EngineProbe {
  FakeEngineProbe(this.result);

  factory FakeEngineProbe.ready() {
    return FakeEngineProbe(
      const EngineCapabilities(
        platform: 'TestOS',
        initialized: true,
        libraryVersion: '2.1.2',
        features: <EngineFeature>[
          EngineFeature(
            label: 'Magnet links and .torrent files',
            supported: true,
          ),
          EngineFeature(
            label: 'Fast resume and metadata snapshots',
            supported: true,
          ),
          EngineFeature(
            label: 'Tracker and peer lists',
            supported: false,
            note: 'Only counts are exposed.',
          ),
        ],
      ),
    );
  }

  factory FakeEngineProbe.unavailable() {
    return FakeEngineProbe(
      const EngineCapabilities(
        platform: 'TestOS',
        initialized: false,
        features: <EngineFeature>[
          EngineFeature(
            label: 'Magnet links and .torrent files',
            supported: true,
          ),
        ],
        error: 'Engine failed to start.',
      ),
    );
  }

  final EngineCapabilities result;
  int calls = 0;

  @override
  Future<EngineCapabilities> probe() async {
    calls++;
    return result;
  }
}

/// In-memory directory service so tests never open a native folder picker or
/// touch the real file system.
class FakeDirectoryService implements DirectoryService {
  FakeDirectoryService({
    this.suggestedDefault = defaultTestDirectory,
    this.throwOnSuggest = false,
    this.validateWith,
    this.pickWith,
  });

  String? suggestedDefault;
  bool throwOnSuggest;
  DirectoryValidation Function(String path)? validateWith;
  Future<String?> Function(String? initialDirectory)? pickWith;

  int suggestCalls = 0;
  int pickCalls = 0;
  final List<String> validatedPaths = <String>[];
  final List<String?> pickInitialDirectories = <String?>[];

  @override
  Future<String?> suggestDefaultDirectory() async {
    suggestCalls++;
    if (throwOnSuggest) {
      throw StateError('Could not locate the default folder.');
    }
    return suggestedDefault;
  }

  @override
  Future<String?> pickDirectory({String? initialDirectory}) async {
    pickCalls++;
    pickInitialDirectories.add(initialDirectory);
    final picker = pickWith;
    if (picker == null) return null;
    return picker(initialDirectory);
  }

  @override
  Future<DirectoryValidation> validate(String path) async {
    validatedPaths.add(path);
    final checker = validateWith;
    return checker?.call(path) ?? const DirectoryValidation.valid();
  }
}

/// Deterministic torrent file picker for widget tests.
class FakeTorrentFilePicker implements TorrentFilePicker {
  FakeTorrentFilePicker({this.path, this.error});

  String? path;
  Object? error;
  int calls = 0;

  @override
  Future<String?> pickTorrentFile() async {
    calls++;
    final failure = error;
    if (failure != null) throw failure;
    return path;
  }
}

/// In-memory remembered torrent session for widget and unit tests.
class FakeTorrentSessionStore implements TorrentSessionStore {
  FakeTorrentSessionStore([List<SavedTorrentEntry>? entries])
    : entries = List<SavedTorrentEntry>.of(
        entries ?? const <SavedTorrentEntry>[],
      );

  List<SavedTorrentEntry> entries;
  int writes = 0;
  final List<String> importedFiles = <String>[];

  @override
  Future<List<SavedTorrentEntry>> read() async {
    return List<SavedTorrentEntry>.of(entries);
  }

  @override
  Future<void> write(List<SavedTorrentEntry> next) async {
    entries = List<SavedTorrentEntry>.of(next);
    writes++;
  }

  @override
  Future<String> importTorrentFile(String sourcePath) async {
    importedFiles.add(sourcePath);
    return 'app://torrents/${importedFiles.length}/$sourcePath';
  }
}

/// Pumps the full NitroTorrent app with isolated preferences, a fake engine
/// probe and a fake directory service so tests never load native libraries.
Future<ProviderContainer> pumpNitroTorrentApp(
  WidgetTester tester, {
  SharedPreferences? preferences,
  EngineProbe? engineProbe,
  DirectoryService? directoryService,
  TorrentEngine? engine,
  TorrentFilePicker? torrentFilePicker,
  TorrentSessionStore? sessionStore,
  Size surfaceSize = const Size(390, 844),
  bool settle = true,
}) async {
  final prefs = preferences ?? await createTestPreferences();
  final probe = engineProbe ?? FakeEngineProbe.ready();
  final directories = directoryService ?? FakeDirectoryService();
  final torrentEngine = engine ?? FakeTorrentEngine();
  final filePicker = torrentFilePicker ?? FakeTorrentFilePicker();
  final store = sessionStore ?? FakeTorrentSessionStore();

  final devicePixelRatio = tester.view.devicePixelRatio;
  tester.view.physicalSize = surfaceSize * devicePixelRatio;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.binding.setSurfaceSize(null);
  });
  await tester.binding.setSurfaceSize(surfaceSize);

  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        sharedPreferencesProvider.overrideWithValue(prefs),
        engineProbeProvider.overrideWithValue(probe),
        directoryServiceProvider.overrideWithValue(directories),
        torrentEngineProvider.overrideWithValue(torrentEngine),
        torrentFilePickerProvider.overrideWithValue(filePicker),
        torrentSessionStoreProvider.overrideWithValue(store),
      ],
      child: const NitroTorrentApp(),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }

  return ProviderScope.containerOf(
    tester.element(find.byType(NitroTorrentApp)),
  );
}
