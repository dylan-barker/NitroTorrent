import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/glass_panel.dart';
import '../../downloads/application/downloads_controller.dart';
import '../../downloads/presentation/add_torrent_flow.dart';
import 'widgets/app_sidebar.dart';
import 'widgets/torrent_drop_area.dart';

/// Adaptive navigation shell: bottom navigation on compact widths,
/// a navigation rail on medium widths and an expanded rail on wide windows.
///
/// Also acts as the window-wide drop target for `.torrent` files.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _handlingDrop = false;

  void _selectBranch(int index) {
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  Future<void> _handleDroppedFiles(List<String> paths) async {
    if (_handlingDrop || paths.isEmpty) return;
    setState(() => _handlingDrop = true);
    try {
      // Show the Downloads list behind the add flow.
      widget.navigationShell.goBranch(0, initialLocation: true);
      for (final path in paths) {
        if (!mounted) return;
        await addTorrentFileWithFilePicker(context, ref, path);
      }
    } finally {
      if (mounted) setState(() => _handlingDrop = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<TorrentCompletedEvent>>(
      torrentCompletedEventsProvider,
      (previous, next) {
        final event = next.value;
        if (event == null || next.isLoading || next.hasError) return;
        if (previous != null && identical(previous.value, event)) return;
        if (!context.mounted) return;
        showAppToast(
          context,
          'Download completed: ${event.name}',
          kind: AppToastKind.success,
        );
      },
    );

    return TorrentDropArea(
      enable: !_handlingDrop,
      onTorrentFiles: (paths) {
        _handleDroppedFiles(paths);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < AppBreakpoints.compact;

          if (isCompact) {
            return Scaffold(
              backgroundColor: Colors.transparent,
              body: widget.navigationShell,
              bottomNavigationBar: SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: GlassPanel(
                  chrome: true,
                  borderRadius: BorderRadius.circular(28),
                  blurSigma: 24,
                  child: NavigationBar(
                    backgroundColor: Colors.transparent,
                    surfaceTintColor: Colors.transparent,
                    selectedIndex: widget.navigationShell.currentIndex,
                    onDestinationSelected: _selectBranch,
                    destinations: const <NavigationDestination>[
                      NavigationDestination(
                        icon: Icon(Icons.download_outlined),
                        selectedIcon: Icon(Icons.download_rounded),
                        label: 'Downloads',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.settings_outlined),
                        selectedIcon: Icon(Icons.settings_rounded),
                        label: 'Settings',
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final isExtended =
              constraints.maxWidth >= AppBreakpoints.expandedRail;

          return Scaffold(
            backgroundColor: Colors.transparent,
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AppSidebar(
                  selectedIndex: widget.navigationShell.currentIndex,
                  onDestinationSelected: _selectBranch,
                  expanded: isExtended,
                ),
                Expanded(child: widget.navigationShell),
              ],
            ),
          );
        },
      ),
    );
  }
}
