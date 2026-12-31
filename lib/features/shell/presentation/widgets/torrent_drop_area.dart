import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/glass_panel.dart';

/// Wraps the app so `.torrent` files can be dropped anywhere in the window.
///
/// Shows a full-window overlay while a drag hovers over the app and forwards
/// dropped file paths to [onTorrentFiles]. Validation happens in the add flow
/// so unsupported files get the same friendly message as other add errors.
class TorrentDropArea extends StatefulWidget {
  const TorrentDropArea({
    super.key,
    required this.child,
    required this.onTorrentFiles,
    this.enable = true,
  });

  final Widget child;
  final ValueChanged<List<String>> onTorrentFiles;
  final bool enable;

  @override
  State<TorrentDropArea> createState() => _TorrentDropAreaState();
}

class _TorrentDropAreaState extends State<TorrentDropArea> {
  bool _dragging = false;

  void _setDragging(bool dragging) {
    if (_dragging == dragging) return;
    setState(() => _dragging = dragging);
  }

  void _handleDone(DropDoneDetails details) {
    _setDragging(false);
    if (!widget.enable) return;
    final paths = <String>[
      for (final file in details.files)
        if (file.path.trim().isNotEmpty) file.path,
    ];
    if (paths.isNotEmpty) widget.onTorrentFiles(paths);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;
    return DropTarget(
      enable: widget.enable,
      onDragEntered: (_) => _setDragging(true),
      onDragExited: (_) => _setDragging(false),
      onDragDone: _handleDone,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          widget.child,
          if (_dragging)
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  key: const Key('torrent-drop-overlay'),
                  color: colors.primary.withValues(alpha: 0.14),
                  child: Center(
                    child: GlassPanel(
                      blurSigma: 20,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xl,
                          vertical: AppSpacing.lg,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.file_download_outlined,
                              size: 40,
                              color: colors.primary,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Drop .torrent files to add',
                              style: textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
