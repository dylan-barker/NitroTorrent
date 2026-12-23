import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/core/theme/app_theme.dart';
import 'package:nitro_torrent/data/torrent_engine/engine_probe.dart';
import 'package:nitro_torrent/features/settings/presentation/widgets/engine_diagnostics.dart';

import '../helpers/test_app.dart';

class _PendingProbe implements EngineProbe {
  final Completer<EngineCapabilities> completer =
      Completer<EngineCapabilities>();

  @override
  Future<EngineCapabilities> probe() => completer.future;
}

class _FlakyProbe implements EngineProbe {
  int calls = 0;

  @override
  Future<EngineCapabilities> probe() async {
    calls++;
    if (calls == 1) {
      return const EngineCapabilities(
        platform: 'TestOS',
        initialized: false,
        features: <EngineFeature>[],
        error: 'Engine failed to start.',
      );
    }
    return FakeEngineProbe.ready().result;
  }
}

class _ThrowingProbe implements EngineProbe {
  @override
  Future<EngineCapabilities> probe() async {
    throw StateError('native library missing');
  }
}

Future<void> _pumpDiagnostics(
  WidgetTester tester,
  EngineProbe probe, {
  bool settle = true,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[engineProbeProvider.overrideWithValue(probe)],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: SingleChildScrollView(child: EngineDiagnostics()),
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

void main() {
  testWidgets('shows a loading state while the engine probe runs', (
    tester,
  ) async {
    final probe = _PendingProbe();
    await _pumpDiagnostics(tester, probe, settle: false);

    expect(find.text('Checking engine…'), findsOneWidget);

    probe.completer.complete(FakeEngineProbe.ready().result);
    await tester.pumpAndSettle();

    expect(find.text('Checking engine…'), findsNothing);
    expect(find.text('Engine initialized'), findsOneWidget);
  });

  testWidgets('reports initialized engine and capability groups', (
    tester,
  ) async {
    await _pumpDiagnostics(tester, FakeEngineProbe.ready());

    expect(find.text('Engine initialized'), findsOneWidget);
    expect(
      find.text('melon_libtorrent on TestOS · libtorrent 2.1.2'),
      findsOneWidget,
    );
    expect(find.text('Available'), findsOneWidget);
    expect(find.text('Not provided by the engine'), findsOneWidget);
    expect(find.text('Magnet links and .torrent files'), findsOneWidget);
    expect(find.text('Tracker and peer lists'), findsOneWidget);
    expect(find.text('Only counts are exposed.'), findsOneWidget);
  });

  testWidgets('unavailable engine shows the error and retries', (tester) async {
    final probe = _FlakyProbe();
    await _pumpDiagnostics(tester, probe);

    expect(find.text('Engine unavailable'), findsOneWidget);
    expect(find.text('Engine failed to start.'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(probe.calls, 2);
    expect(find.text('Engine initialized'), findsOneWidget);
  });

  testWidgets('probe exceptions are surfaced with a retry action', (
    tester,
  ) async {
    await _pumpDiagnostics(tester, _ThrowingProbe());

    expect(find.textContaining('Could not check the engine'), findsOneWidget);
    expect(find.textContaining('native library missing'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Retry'), findsOneWidget);
  });
}
