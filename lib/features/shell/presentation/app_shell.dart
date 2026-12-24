import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_logo.dart';
import '../../downloads/presentation/add_torrent_flow.dart';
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
    final colors = context.colorScheme;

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
              body: widget.navigationShell,
              bottomNavigationBar: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: colors.outlineVariant)),
                ),
                child: NavigationBar(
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
            );
          }

          final isExtended =
              constraints.maxWidth >= AppBreakpoints.expandedRail;

          return Scaffold(
            body: Row(
              children: <Widget>[
                NavigationRail(
                  selectedIndex: widget.navigationShell.currentIndex,
                  onDestinationSelected: _selectBranch,
                  extended: isExtended,
                  labelType: isExtended
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  leading: Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: AppSpacing.md,
                      horizontal: isExtended ? AppSpacing.lg : AppSpacing.sm,
                    ),
                    child: _BrandMark(showWordmark: isExtended),
                  ),
                  destinations: const <NavigationRailDestination>[
                    NavigationRailDestination(
                      icon: Icon(Icons.download_outlined),
                      selectedIcon: Icon(Icons.download_rounded),
                      label: Text('Downloads'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.settings_outlined),
                      selectedIcon: Icon(Icons.settings_rounded),
                      label: Text('Settings'),
                    ),
                  ],
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: colors.outlineVariant,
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

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.showWordmark});

  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    if (showWordmark) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const AppLogo(size: 40, semanticLabel: null),
          const SizedBox(width: AppSpacing.md),
          Text('NitroTorrent', style: context.textTheme.titleMedium),
        ],
      );
    }

    return const AppLogo(size: 40);
  }
}
