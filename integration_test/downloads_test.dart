import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nitro_torrent/data/persistence/preferences_store.dart';
import 'package:nitro_torrent/data/torrent_engine/engine_probe.dart';
import 'package:nitro_torrent/data/torrent_engine/torrent_engine.dart';
import 'package:nitro_torrent/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

const String _magnet =
    'magnet:?xt=urn:btih:0123456789abcdef0123456789abcdef01234567'
    '&dn=Downloads%20Integration';

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(end)) {
      fail('Timed out waiting for $finder');
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('real app adds a magnet and shows live engine state', (
    tester,
  ) async {
    final scratch = Directory('build/integration_downloads_tmp')
      ..createSync(recursive: true);
    final directory = scratch.createTempSync('nitro_add_list_');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });

    SharedPreferences.setMockInitialValues(<String, Object>{
      PreferenceKeys.onboardingComplete: true,
      PreferenceKeys.downloadDirectory: directory.path,
    });

    await app.main();
    await _pumpUntilFound(tester, find.text('No torrents yet'));

    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    final engine = container.read(torrentEngineProvider);
    expect(engine.isInitialized, isTrue);

    await tester.tap(find.byKey(const Key('downloads-add-empty')));
    await _pumpUntilFound(
      tester,
      find.byKey(const Key('add-torrent-magnet-field')),
    );
    await tester.enterText(
      find.byKey(const Key('add-torrent-magnet-field')),
      _magnet,
    );
    await tester.tap(find.byKey(const Key('add-torrent-submit')));

    // Magnets open the file picker in a waiting state until metadata arrives;
    // the user can choose to download every file without waiting.
    await _pumpUntilFound(tester, find.byKey(const Key('file-picker-waiting')));
    await tester.tap(find.byKey(const Key('file-picker-download-all')));
    await tester.pump();

    // Wait for the dialog and add sheet routes to finish closing.
    final routeDeadline = DateTime.now().add(const Duration(seconds: 5));
    while (find.byKey(const Key('file-picker-dialog')).evaluate().isNotEmpty &&
        DateTime.now().isBefore(routeDeadline)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('file-picker-dialog')), findsNothing);

    // The magnet keeps running to fetch metadata; no payload can download
    // before metadata exists.
    await _pumpUntilFound(tester, find.text('Fetching torrent info…'));

    expect(engine.currentTorrents, hasLength(1));
    final torrent = engine.currentTorrents.values.single;
    expect(torrent.hasMetadata, isFalse);
    expect(
      torrent.status,
      anyOf(
        TorrentStatus.fetchingMetadata,
        TorrentStatus.checking,
        TorrentStatus.queued,
        TorrentStatus.downloading,
      ),
    );
    expect(find.text('Fetching torrent info…'), findsOneWidget);
    expect(find.byKey(const Key('file-picker-dialog')), findsNothing);
    expect(tester.takeException(), isNull);

    // The native engine rejects the same magnet again; the adapter maps it.
    await expectLater(
      engine.addMagnet(_magnet),
      throwsA(
        isA<TorrentEngineException>().having(
          (exception) => exception.kind,
          'kind',
          TorrentEngineErrorKind.duplicateTorrent,
        ),
      ),
    );
    expect(engine.currentTorrents, hasLength(1));

    await engine.shutdown();
    expect(engine.isInitialized, isFalse);
    expect(engine.currentTorrents, isEmpty);
  });
}
