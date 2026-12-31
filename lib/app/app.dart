import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/app_backdrop.dart';
import 'app_preferences_controller.dart';
import 'directory_guard.dart';
import 'router.dart';

/// Root widget: wires routing and themes.
class NitroTorrentApp extends ConsumerStatefulWidget {
  const NitroTorrentApp({super.key});

  @override
  ConsumerState<NitroTorrentApp> createState() => _NitroTorrentAppState();
}

class _NitroTorrentAppState extends ConsumerState<NitroTorrentApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (!ref.read(appPreferencesProvider).onboardingComplete) return;
    unawaited(ref.read(directoryGuardProvider.notifier).recheck());
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'NitroTorrent',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) {
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[const AppBackdrop(), ?child],
        );
      },
    );
  }
}
