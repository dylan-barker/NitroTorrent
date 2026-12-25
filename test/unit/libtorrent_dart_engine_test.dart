import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/torrent_engine/libtorrent_dart_engine.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';

class _FakeBackend implements LibtorrentDartBackend {
  final StreamController<Map<int, EngineTorrentInfo>> updates =
      StreamController<Map<int, EngineTorrentInfo>>.broadcast();

  @override
  Map<int, EngineTorrentInfo> torrents = <int, EngineTorrentInfo>{};

  @override
  String libraryVersion = '2.1.2';
  String? defaultSavePath;
  Duration? pollInterval;
  int? downloadLimitBps;
  int? uploadLimitBps;
  int initializeCalls = 0;
  int disposeCalls = 0;
  int nextTorrentId = 11;
  Object? initializeError;
  Object? disposeError;
  Object? addMagnetError;
  Object? addTorrentFileError;
  Object? controlError;
  Object? filesError;
  Completer<void>? initializeGate;
  Completer<void>? disposeGate;
  final List<
    ({String magnetUri, String? savePath, bool startPaused, bool stopWhenReady})
  >
  addMagnetCalls =
      <
        ({
          String magnetUri,
          String? savePath,
          bool startPaused,
          bool stopWhenReady,
        })
      >[];
  final List<
    ({String filePath, String? savePath, bool startPaused, bool stopWhenReady})
  >
  addTorrentFileCalls =
      <
        ({
          String filePath,
          String? savePath,
          bool startPaused,
          bool stopWhenReady,
        })
      >[];
  final List<int> pauseCalls = <int>[];
  final List<int> resumeCalls = <int>[];
  final List<int> recheckCalls = <int>[];
  final List<int> getFilesCalls = <int>[];
  final List<({int id, List<int> priorities})> setFilePrioritiesCalls =
      <({int id, List<int> priorities})>[];
  Object? filePrioritiesError;
  final List<({int id, bool deleteFiles})> removeCalls =
      <({int id, bool deleteFiles})>[];
  List<EngineFileInfo> files = <EngineFileInfo>[];
  final List<int> downloadLimitCalls = <int>[];
  final List<int> uploadLimitCalls = <int>[];
  Object? speedLimitError;

  @override
  Stream<Map<int, EngineTorrentInfo>> get torrentUpdates => updates.stream;

  @override
  Future<void> initialize({
    required String defaultSavePath,
    required Duration pollInterval,
    required int downloadLimitBps,
    required int uploadLimitBps,
  }) async {
    initializeCalls++;
    this.defaultSavePath = defaultSavePath;
    this.pollInterval = pollInterval;
    this.downloadLimitBps = downloadLimitBps;
    this.uploadLimitBps = uploadLimitBps;
    final gate = initializeGate;
    if (gate != null) await gate.future;
    final error = initializeError;
    if (error != null) throw error;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    final gate = disposeGate;
    if (gate != null) await gate.future;
    final error = disposeError;
    if (error != null) throw error;
  }

  @override
  int addMagnet(
    String magnetUri,
    String? savePath, {
    bool startPaused = false,
    bool stopWhenReady = false,
  }) {
    addMagnetCalls.add((
      magnetUri: magnetUri,
      savePath: savePath,
      startPaused: startPaused,
      stopWhenReady: stopWhenReady,
    ));
    final error = addMagnetError;
    if (error != null) throw error;
    return nextTorrentId++;
  }

  @override
  int addTorrentFile(
    String filePath,
    String? savePath, {
    bool startPaused = false,
    bool stopWhenReady = false,
  }) {
    addTorrentFileCalls.add((
      filePath: filePath,
      savePath: savePath,
      startPaused: startPaused,
      stopWhenReady: stopWhenReady,
    ));
    final error = addTorrentFileError;
    if (error != null) throw error;
    return nextTorrentId++;
  }

  @override
  void pauseTorrent(int id) {
    pauseCalls.add(id);
    _throwControlError();
  }

  @override
  void resumeTorrent(int id) {
    resumeCalls.add(id);
    _throwControlError();
  }

  @override
  void recheckTorrent(int id) {
    recheckCalls.add(id);
    _throwControlError();
  }

  @override
  void removeTorrent(int id, {required bool deleteFiles}) {
    removeCalls.add((id: id, deleteFiles: deleteFiles));
    _throwControlError();
  }

  @override
  List<EngineFileInfo> getFiles(int id) {
    getFilesCalls.add(id);
    final error = filesError;
    if (error != null) throw error;
    return files;
  }

  @override
  void setFilePriorities(int torrentId, List<int> priorities) {
    setFilePrioritiesCalls.add((
      id: torrentId,
      priorities: List<int>.unmodifiable(priorities),
    ));
    final error = filePrioritiesError ?? controlError;
    if (error != null) throw error;
  }

  @override
  void setDownloadLimit(int bytesPerSecond) {
    downloadLimitCalls.add(bytesPerSecond);
    final error = speedLimitError;
    if (error != null) throw error;
  }

  @override
  void setUploadLimit(int bytesPerSecond) {
    uploadLimitCalls.add(bytesPerSecond);
    final error = speedLimitError;
    if (error != null) throw error;
  }

  void _throwControlError() {
    final error = controlError;
    if (error != null) throw error;
  }

  void emit(Map<int, EngineTorrentInfo> next) {
    torrents = next;
    updates.add(Map<int, EngineTorrentInfo>.unmodifiable(next));
  }

  void emitError(Object error) => updates.addError(error, StackTrace.current);
}

EngineTorrentInfo _info({
  int id = 1,
  String name = 'Debian ISO',
  String savePath = '/downloads',
}) {
  return EngineTorrentInfo(
    id: id,
    name: name,
    savePath: savePath,
    errorMsg: '',
    state: EngineTorrentState.downloading,
    progress: 0.25,
    downloadRate: 1000,
    uploadRate: 100,
    totalDone: 250,
    totalWanted: 1000,
    totalUploaded: 50,
    numPeers: 4,
    numSeeds: 2,
    isPaused: false,
    isFinished: false,
    hasMetadata: true,
    knownPeers: 8,
    trackerCount: 3,
    workingTrackers: 2,
    failedTrackers: 1,
    dhtNodes: 50,
  );
}

void main() {
  const config = TorrentEngineConfig(
    downloadDirectory: '/downloads',
    pollInterval: Duration(milliseconds: 250),
  );

  test('starts idle and shutdown before initialize is a no-op', () async {
    var factoryCalls = 0;
    final engine = LibtorrentDartEngine(
      backendFactory: () {
        factoryCalls++;
        return _FakeBackend();
      },
    );

    expect(engine.isInitialized, isFalse);
    expect(engine.currentTorrents, isEmpty);
    await expectLater(engine.snapshots, emitsDone);

    await engine.shutdown();

    expect(factoryCalls, 0);
    expect(engine.isInitialized, isFalse);
  });

  test('initialize forwards configuration and maps initial torrents', () async {
    final backend = _FakeBackend()
      ..torrents = <int, EngineTorrentInfo>{1: _info()};
    final engine = LibtorrentDartEngine(backendFactory: () => backend);

    final session = await engine.initialize(config);

    expect(backend.initializeCalls, 1);
    expect(backend.defaultSavePath, '/downloads');
    expect(backend.pollInterval, const Duration(milliseconds: 250));
    expect(backend.downloadLimitBps, 0);
    expect(backend.uploadLimitBps, 0);
    expect(session.libraryVersion, '2.1.2');
    expect(session.downloadDirectory, '/downloads');
    expect(engine.isInitialized, isTrue);
    expect(engine.currentTorrents[1]?.name, 'Debian ISO');
    expect(engine.currentTorrents[1]?.status, TorrentStatus.downloading);
  });

  test('initialize forwards global speed limits', () async {
    final backend = _FakeBackend();
    final engine = LibtorrentDartEngine(backendFactory: () => backend);

    await engine.initialize(
      const TorrentEngineConfig(
        downloadDirectory: '/downloads',
        downloadLimitBps: 1234,
        uploadLimitBps: 567,
      ),
    );

    expect(backend.downloadLimitBps, 1234);
    expect(backend.uploadLimitBps, 567);
  });

  test('repeated initialize returns the running session', () async {
    final backend = _FakeBackend();
    final engine = LibtorrentDartEngine(backendFactory: () => backend);

    final first = await engine.initialize(config);
    final second = await engine.initialize(
      const TorrentEngineConfig(downloadDirectory: '/other'),
    );

    expect(backend.initializeCalls, 1);
    expect(second, first);
    expect(engine.isInitialized, isTrue);
  });

  test('concurrent initialize shares one backend start', () async {
    final gate = Completer<void>();
    final backend = _FakeBackend()..initializeGate = gate;
    final engine = LibtorrentDartEngine(backendFactory: () => backend);

    final first = engine.initialize(config);
    final second = engine.initialize(config);
    expect(backend.initializeCalls, 1);

    gate.complete();
    final sessions = await Future.wait(<Future<TorrentSessionInfo>>[
      first,
      second,
    ]);

    expect(sessions[0], sessions[1]);
    expect(sessions[0].downloadDirectory, '/downloads');
  });

  test('maps backend updates into app snapshots', () async {
    final backend = _FakeBackend();
    final engine = LibtorrentDartEngine(backendFactory: () => backend);
    await engine.initialize(config);

    final update = engine.snapshots.first;
    backend.emit(<int, EngineTorrentInfo>{7: _info(id: 7, name: 'Ubuntu ISO')});

    final torrents = await update;
    expect(torrents.keys, <int>[7]);
    expect(torrents[7]?.name, 'Ubuntu ISO');
    expect(engine.currentTorrents[7]?.name, 'Ubuntu ISO');
  });

  test('maps backend stream errors to TorrentEngineException', () async {
    final backend = _FakeBackend();
    final engine = LibtorrentDartEngine(backendFactory: () => backend);
    await engine.initialize(config);

    final error = expectLater(
      engine.snapshots,
      emitsError(
        isA<TorrentEngineException>().having(
          (exception) => exception.kind,
          'kind',
          TorrentEngineErrorKind.streamFailed,
        ),
      ),
    );
    backend.emitError(StateError('poll failed'));

    await error;
  });

  test('an unexpected backend stream end surfaces an error', () async {
    final backend = _FakeBackend();
    final engine = LibtorrentDartEngine(backendFactory: () => backend);
    await engine.initialize(config);

    final error = expectLater(
      engine.snapshots,
      emitsError(
        isA<TorrentEngineException>().having(
          (exception) => exception.kind,
          'kind',
          TorrentEngineErrorKind.streamFailed,
        ),
      ),
    );
    await backend.updates.close();

    await error;
  });

  test('wraps backend initialization failures and allows retry', () async {
    final backend = _FakeBackend()
      ..initializeError = StateError('native library missing');
    final engine = LibtorrentDartEngine(backendFactory: () => backend);

    await expectLater(
      engine.initialize(config),
      throwsA(
        isA<TorrentEngineException>()
            .having(
              (exception) => exception.kind,
              'kind',
              TorrentEngineErrorKind.initializationFailed,
            )
            .having((exception) => exception.cause, 'cause', isA<StateError>()),
      ),
    );
    expect(engine.isInitialized, isFalse);
    expect(backend.disposeCalls, 0);

    backend.initializeError = null;
    final session = await engine.initialize(config);
    expect(session.libraryVersion, '2.1.2');
    expect(engine.isInitialized, isTrue);
  });

  test('rejects invalid configuration', () async {
    var factoryCalls = 0;
    final engine = LibtorrentDartEngine(
      backendFactory: () {
        factoryCalls++;
        return _FakeBackend();
      },
    );
    await expectLater(
      engine.initialize(const TorrentEngineConfig(downloadDirectory: '   ')),
      throwsA(
        isA<TorrentEngineException>().having(
          (exception) => exception.kind,
          'kind',
          TorrentEngineErrorKind.invalidConfiguration,
        ),
      ),
    );
    await expectLater(
      engine.initialize(
        const TorrentEngineConfig(
          downloadDirectory: '/downloads',
          pollInterval: Duration.zero,
        ),
      ),
      throwsA(
        isA<TorrentEngineException>().having(
          (exception) => exception.kind,
          'kind',
          TorrentEngineErrorKind.invalidConfiguration,
        ),
      ),
    );
    await expectLater(
      engine.initialize(
        const TorrentEngineConfig(
          downloadDirectory: '/downloads',
          downloadLimitBps: -1,
        ),
      ),
      throwsA(
        isA<TorrentEngineException>().having(
          (exception) => exception.kind,
          'kind',
          TorrentEngineErrorKind.invalidConfiguration,
        ),
      ),
    );

    expect(factoryCalls, 0);
  });

  test(
    'shutdown cancels updates, disposes the backend and can restart',
    () async {
      final backends = <_FakeBackend>[];
      final engine = LibtorrentDartEngine(
        backendFactory: () {
          final backend = _FakeBackend();
          backends.add(backend);
          return backend;
        },
      );
      await engine.initialize(config);
      final first = backends.single;

      final done = Completer<void>();
      final subscription = engine.snapshots.listen(
        (_) {},
        onDone: done.complete,
      );

      await engine.shutdown();
      await done.future;
      await subscription.cancel();

      expect(first.disposeCalls, 1);
      expect(first.updates.hasListener, isFalse);
      expect(engine.isInitialized, isFalse);
      expect(engine.currentTorrents, isEmpty);

      await engine.shutdown();
      expect(first.disposeCalls, 1);

      await engine.initialize(config);
      expect(backends, hasLength(2));
      expect(engine.isInitialized, isTrue);
    },
  );

  test(
    'shutdown reports backend disposal failures after cleaning up',
    () async {
      final backend = _FakeBackend()..disposeError = StateError('close failed');
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      await expectLater(
        engine.shutdown(),
        throwsA(
          isA<TorrentEngineException>()
              .having(
                (exception) => exception.kind,
                'kind',
                TorrentEngineErrorKind.shutdownFailed,
              )
              .having(
                (exception) => exception.cause,
                'cause',
                isA<StateError>(),
              ),
        ),
      );
      expect(engine.isInitialized, isFalse);
      expect(engine.currentTorrents, isEmpty);
    },
  );

  test('initialize waits for an in-progress shutdown', () async {
    final gate = Completer<void>();
    final backends = <_FakeBackend>[];
    final engine = LibtorrentDartEngine(
      backendFactory: () {
        final backend = _FakeBackend();
        if (backends.isEmpty) backend.disposeGate = gate;
        backends.add(backend);
        return backend;
      },
    );
    await engine.initialize(config);
    final first = backends.single;

    final shutdown = engine.shutdown();
    await pumpEventQueue();
    expect(first.disposeCalls, 1);

    final restart = engine.initialize(config);
    expect(backends, hasLength(1));

    gate.complete();
    await shutdown;
    final session = await restart;

    expect(backends, hasLength(2));
    expect(session.downloadDirectory, '/downloads');
    expect(engine.isInitialized, isTrue);
  });

  group('adding torrents', () {
    const validMagnet =
        'magnet:?xt=urn:btih:0123456789abcdef0123456789abcdef01234567';

    test('forwards a magnet link and an explicit save path', () async {
      final backend = _FakeBackend();
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      final id = await engine.addMagnet(
        '  $validMagnet  ',
        savePath: ' /custom ',
        startPaused: true,
        stopWhenReady: true,
      );

      expect(id, 11);
      expect(backend.addMagnetCalls, hasLength(1));
      expect(backend.addMagnetCalls.single.magnetUri, validMagnet);
      expect(backend.addMagnetCalls.single.savePath, '/custom');
      expect(backend.addMagnetCalls.single.startPaused, isTrue);
      expect(backend.addMagnetCalls.single.stopWhenReady, isTrue);
    });

    test('uses the session download folder when savePath is omitted', () async {
      final backend = _FakeBackend();
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      await engine.addMagnet(validMagnet);

      expect(backend.addMagnetCalls.single.savePath, '/downloads');
    });

    test('keeps the add save path when a native snapshot omits it', () async {
      final backend = _FakeBackend();
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);
      final id = await engine.addMagnet(validMagnet, savePath: '/custom');

      final update = engine.snapshots.first;
      backend.emit(<int, EngineTorrentInfo>{id: _info(id: id, savePath: '')});

      final torrents = await update;
      expect(torrents[id]?.savePath, '/custom');
    });

    test('forwards .torrent paths and returns the backend id', () async {
      final backend = _FakeBackend();
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      final id = await engine.addTorrentFile(
        ' C:/torrents/debian.torrent ',
        savePath: 'C:/downloads',
        startPaused: true,
        stopWhenReady: true,
      );

      expect(id, 11);
      expect(
        backend.addTorrentFileCalls.single.filePath,
        'C:/torrents/debian.torrent',
      );
      expect(backend.addTorrentFileCalls.single.savePath, 'C:/downloads');
      expect(backend.addTorrentFileCalls.single.startPaused, isTrue);
      expect(backend.addTorrentFileCalls.single.stopWhenReady, isTrue);
    });

    test('validates input before starting a session', () async {
      var factoryCalls = 0;
      final engine = LibtorrentDartEngine(
        backendFactory: () {
          factoryCalls++;
          return _FakeBackend();
        },
      );

      await expectLater(
        engine.addMagnet('not-a-magnet'),
        throwsA(
          isA<TorrentEngineException>().having(
            (exception) => exception.kind,
            'kind',
            TorrentEngineErrorKind.invalidInput,
          ),
        ),
      );
      await expectLater(
        engine.addTorrentFile('C:/torrents/readme.txt'),
        throwsA(
          isA<TorrentEngineException>().having(
            (exception) => exception.kind,
            'kind',
            TorrentEngineErrorKind.invalidInput,
          ),
        ),
      );
      expect(factoryCalls, 0);
    });

    test('rejects adding while no session is initialized', () async {
      final engine = LibtorrentDartEngine(backendFactory: _FakeBackend.new);

      await expectLater(
        engine.addMagnet(validMagnet),
        throwsA(
          isA<TorrentEngineException>().having(
            (exception) => exception.kind,
            'kind',
            TorrentEngineErrorKind.notInitialized,
          ),
        ),
      );
    });

    test('maps duplicate backend errors to duplicateTorrent', () async {
      final backend = _FakeBackend()
        ..addMagnetError = Exception('duplicate torrent');
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      await expectLater(
        engine.addMagnet(validMagnet),
        throwsA(
          isA<TorrentEngineException>()
              .having(
                (exception) => exception.kind,
                'kind',
                TorrentEngineErrorKind.duplicateTorrent,
              )
              .having(
                (exception) => exception.cause,
                'cause',
                isA<Exception>(),
              ),
        ),
      );
    });

    test('rejects the same magnet before calling the backend twice', () async {
      final backend = _FakeBackend();
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      await engine.addMagnet(validMagnet);
      await expectLater(
        engine.addMagnet(validMagnet),
        throwsA(
          isA<TorrentEngineException>().having(
            (exception) => exception.kind,
            'kind',
            TorrentEngineErrorKind.duplicateTorrent,
          ),
        ),
      );

      expect(backend.addMagnetCalls, hasLength(1));
    });

    test('rejects hex and Base32 forms of the same v1 magnet', () async {
      final backend = _FakeBackend();
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      await engine.addMagnet(
        'magnet:?xt=urn:btih:${List<String>.filled(40, '0').join()}',
      );
      await expectLater(
        engine.addMagnet(
          'magnet:?xt=urn:btih:${List<String>.filled(32, 'A').join()}',
        ),
        throwsA(
          isA<TorrentEngineException>().having(
            (exception) => exception.kind,
            'kind',
            TorrentEngineErrorKind.duplicateTorrent,
          ),
        ),
      );
      expect(backend.addMagnetCalls, hasLength(1));
    });

    test(
      'rejects the same .torrent file before calling the backend twice',
      () async {
        final directory = await Directory.systemTemp.createTemp('nitro_add_');
        addTearDown(() {
          if (directory.existsSync()) directory.deleteSync(recursive: true);
        });
        final file = File('${directory.path}/test.torrent');
        await file.writeAsBytes(utf8.encode('d4:infod4:name4:testee'));
        final backend = _FakeBackend();
        final engine = LibtorrentDartEngine(backendFactory: () => backend);
        await engine.initialize(config);

        await engine.addTorrentFile(file.path);
        await expectLater(
          engine.addTorrentFile(file.path),
          throwsA(
            isA<TorrentEngineException>().having(
              (exception) => exception.kind,
              'kind',
              TorrentEngineErrorKind.duplicateTorrent,
            ),
          ),
        );
        expect(backend.addTorrentFileCalls, hasLength(1));
      },
    );

    test('wraps other backend errors as addFailed', () async {
      final backend = _FakeBackend()
        ..addTorrentFileError = StateError('invalid bencoded data');
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      await expectLater(
        engine.addTorrentFile('C:/torrents/broken.torrent'),
        throwsA(
          isA<TorrentEngineException>()
              .having(
                (exception) => exception.kind,
                'kind',
                TorrentEngineErrorKind.addFailed,
              )
              .having(
                (exception) => exception.message,
                'message',
                'The torrent file could not be added.',
              )
              .having(
                (exception) => exception.cause,
                'cause',
                isA<StateError>(),
              ),
        ),
      );
    });
  });

  group('torrent controls and files', () {
    const magnet =
        'magnet:?xt=urn:btih:0123456789abcdef0123456789abcdef01234567';

    test('forwards pause, resume and recheck', () async {
      final backend = _FakeBackend();
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      await engine.pauseTorrent(4);
      await engine.resumeTorrent(4);
      await engine.recheckTorrent(4);

      expect(backend.pauseCalls, <int>[4]);
      expect(backend.resumeCalls, <int>[4]);
      expect(backend.recheckCalls, <int>[4]);
    });

    test('applies speed limits to the running backend', () async {
      final backend = _FakeBackend();
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      await engine.applySpeedLimits(
        downloadLimitBps: 2048,
        uploadLimitBps: 1024,
      );

      expect(backend.downloadLimitCalls, <int>[2048]);
      expect(backend.uploadLimitCalls, <int>[1024]);
    });

    test(
      'rejects negative speed limits without touching the backend',
      () async {
        final backend = _FakeBackend();
        final engine = LibtorrentDartEngine(backendFactory: () => backend);
        await engine.initialize(config);

        await expectLater(
          engine.applySpeedLimits(downloadLimitBps: -1, uploadLimitBps: 0),
          throwsA(
            isA<TorrentEngineException>().having(
              (exception) => exception.kind,
              'kind',
              TorrentEngineErrorKind.invalidConfiguration,
            ),
          ),
        );
        expect(backend.downloadLimitCalls, isEmpty);
      },
    );

    test('maps speed limit failures to settingsFailed', () async {
      final backend = _FakeBackend()
        ..speedLimitError = StateError('limit failed');
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      await expectLater(
        engine.applySpeedLimits(downloadLimitBps: 1, uploadLimitBps: 1),
        throwsA(
          isA<TorrentEngineException>().having(
            (exception) => exception.kind,
            'kind',
            TorrentEngineErrorKind.settingsFailed,
          ),
        ),
      );
    });

    test('remove forwards the explicit delete-files choice', () async {
      final backend = _FakeBackend();
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      await engine.removeTorrent(3, deleteFiles: false);
      await engine.removeTorrent(5, deleteFiles: true);

      expect(backend.removeCalls, <({int id, bool deleteFiles})>[
        (id: 3, deleteFiles: false),
        (id: 5, deleteFiles: true),
      ]);
    });

    test('removing a torrent releases its duplicate identity', () async {
      final backend = _FakeBackend();
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      final id = await engine.addMagnet(magnet);
      await engine.removeTorrent(id, deleteFiles: false);
      final again = await engine.addMagnet(magnet);

      expect(again, isNot(id));
      expect(backend.addMagnetCalls, hasLength(2));
    });

    test('maps backend files into app models', () async {
      final backend = _FakeBackend()
        ..files = <EngineFileInfo>[
          const EngineFileInfo(
            index: 0,
            name: 'video.mkv',
            path: 'folder/video.mkv',
            size: 200,
            downloadedBytes: 50,
          ),
        ];
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      final files = await engine.getTorrentFiles(2);

      expect(backend.getFilesCalls, <int>[2]);
      expect(files, hasLength(1));
      expect(files.single.index, 0);
      expect(files.single.name, 'video.mkv');
      expect(files.single.path, 'folder/video.mkv');
      expect(files.single.size, 200);
      expect(files.single.downloadedBytes, 50);
      expect(files.single.progress, 0.25);
    });

    test('forwards file priorities to the backend', () async {
      final backend = _FakeBackend();
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      await engine.setFilePriorities(7, <int>[1, 0, 1]);

      expect(backend.setFilePrioritiesCalls, hasLength(1));
      expect(backend.setFilePrioritiesCalls.single.id, 7);
      expect(backend.setFilePrioritiesCalls.single.priorities, <int>[1, 0, 1]);
    });

    test('validates file priorities and maps failures', () async {
      final backend = _FakeBackend()
        ..filePrioritiesError = StateError('priority failure');
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      await expectLater(
        engine.setFilePriorities(1, const <int>[]),
        throwsA(
          isA<TorrentEngineException>().having(
            (exception) => exception.kind,
            'kind',
            TorrentEngineErrorKind.invalidInput,
          ),
        ),
      );
      await expectLater(
        engine.setFilePriorities(1, const <int>[1, -1]),
        throwsA(
          isA<TorrentEngineException>().having(
            (exception) => exception.kind,
            'kind',
            TorrentEngineErrorKind.invalidInput,
          ),
        ),
      );
      await expectLater(
        engine.setFilePriorities(1, const <int>[1, 0]),
        throwsA(
          isA<TorrentEngineException>().having(
            (exception) => exception.kind,
            'kind',
            TorrentEngineErrorKind.filesFailed,
          ),
        ),
      );
      expect(backend.setFilePrioritiesCalls, hasLength(1));
    });

    test('wraps control and file listing failures', () async {
      final backend = _FakeBackend()
        ..controlError = StateError('native failure')
        ..filesError = StateError('file failure');
      final engine = LibtorrentDartEngine(backendFactory: () => backend);
      await engine.initialize(config);

      await expectLater(
        engine.pauseTorrent(1),
        throwsA(
          isA<TorrentEngineException>()
              .having(
                (exception) => exception.kind,
                'kind',
                TorrentEngineErrorKind.controlFailed,
              )
              .having(
                (exception) => exception.message,
                'message',
                'The torrent could not be paused.',
              ),
        ),
      );
      await expectLater(
        engine.getTorrentFiles(1),
        throwsA(
          isA<TorrentEngineException>().having(
            (exception) => exception.kind,
            'kind',
            TorrentEngineErrorKind.filesFailed,
          ),
        ),
      );
    });

    test('controls reject calls before initialization', () async {
      final engine = LibtorrentDartEngine(backendFactory: _FakeBackend.new);

      await expectLater(
        engine.resumeTorrent(1),
        throwsA(
          isA<TorrentEngineException>().having(
            (exception) => exception.kind,
            'kind',
            TorrentEngineErrorKind.notInitialized,
          ),
        ),
      );
    });
  });
}
