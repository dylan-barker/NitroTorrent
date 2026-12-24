import 'package:flutter/material.dart';

import '../../../../core/format/byte_format.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../data/torrent_engine/torrent_engine.dart';
import 'torrent_status_view.dart';

enum _TorrentMenuAction { pauseOrResume, recheck, remove }

/// Summary of one torrent for the Downloads list.
///
/// Shows only values the engine supplied: unknown sizes and progress stay
/// hidden, and the row shows a metadata-fetching state while the file list is
/// unknown. ETA is not exposed by [TorrentSnapshot], so it is not shown.
class TorrentListItem extends StatelessWidget {
  const TorrentListItem({
    super.key,
    required this.torrent,
    this.onTap,
    this.onPauseOrResume,
    this.isPauseToggleBusy = false,
    this.onRecheck,
    this.onRemove,
  });

  final TorrentSnapshot torrent;
  final VoidCallback? onTap;
  final VoidCallback? onPauseOrResume;

  /// Shows a spinner on the quick pause/resume button while its action runs.
  final bool isPauseToggleBusy;
  final VoidCallback? onRecheck;
  final VoidCallback? onRemove;

  bool get _hasMenuActions =>
      onPauseOrResume != null || onRecheck != null || onRemove != null;

  bool get _hasHeaderActions => _hasMenuActions || onPauseOrResume != null;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;
    final visual = torrentStatusVisual(context, torrent.status);
    final title = torrentDisplayName(torrent);
    final showPercent = torrent.hasMetadata || torrent.isComplete;
    final percent = (torrent.progress.clamp(0.0, 1.0) * 100).round();
    final indeterminate =
        !torrent.hasMetadata &&
        torrent.status == TorrentStatus.fetchingMetadata;
    final progressColor = torrentProgressColor(context, torrent.status);
    final error = torrent.errorMessage?.trim();
    final meta = _metaEntries();
    final semanticLabel = _semanticLabel(
      title: title,
      statusLabel: visual.label,
      showPercent: showPercent,
      percent: percent,
      indeterminate: indeterminate,
      error: error,
      meta: meta,
    );

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: colors.surfaceContainerLow,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.cardBorder),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: <Widget>[
          Semantics(
            container: true,
            button: onTap != null,
            label: semanticLabel,
            hint: onTap != null ? 'Opens torrent details' : null,
            excludeSemantics: true,
            onTap: onTap,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            title,
                            style: textTheme.titleMedium,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (_hasHeaderActions)
                          SizedBox(
                            width: onPauseOrResume != null ? 92 : 48,
                            height: 48,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: <Widget>[
                        Icon(visual.icon, size: 16, color: visual.color),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            visual.label,
                            style: textTheme.labelMedium?.copyWith(
                              color: visual.color,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (error != null && error.isNotEmpty) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        error,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.error,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: LinearProgressIndicator(
                            value: indeterminate
                                ? null
                                : torrent.progress.clamp(0.0, 1.0),
                            minHeight: 6,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            backgroundColor: colors.surfaceContainerHighest,
                            color: progressColor,
                          ),
                        ),
                        if (showPercent) ...<Widget>[
                          const SizedBox(width: AppSpacing.md),
                          Text(
                            '$percent%',
                            style: textTheme.labelMedium?.copyWith(
                              color: colors.onSurface,
                              fontWeight: FontWeight.w600,
                              fontFeatures: AppTypography.tabularFigures,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (meta.isNotEmpty) ...<Widget>[
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.xs,
                        children: <Widget>[
                          for (final item in meta)
                            _MetaValue(icon: item.icon, text: item.text),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (_hasHeaderActions)
            Positioned(
              top: 0,
              right: 0,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (onPauseOrResume != null)
                    IconButton(
                      key: ValueKey<String>(
                        'torrent-pause-resume-${torrent.id}',
                      ),
                      tooltip: isTorrentPaused(torrent) ? 'Resume' : 'Pause',
                      padding: EdgeInsets.zero,
                      onPressed: isPauseToggleBusy ? null : onPauseOrResume,
                      icon: isPauseToggleBusy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              isTorrentPaused(torrent)
                                  ? Icons.play_arrow_rounded
                                  : Icons.pause_rounded,
                              size: 20,
                              color: colors.onSurfaceVariant,
                            ),
                    ),
                  if (_hasMenuActions)
                    PopupMenuButton<_TorrentMenuAction>(
                      key: ValueKey<String>('torrent-menu-${torrent.id}'),
                      tooltip: 'Torrent actions',
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        Icons.more_vert_rounded,
                        size: 20,
                        color: colors.onSurfaceVariant,
                      ),
                      onSelected: _handleMenuAction,
                      itemBuilder: _menuItems,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _semanticLabel({
    required String title,
    required String statusLabel,
    required bool showPercent,
    required int percent,
    required bool indeterminate,
    required String? error,
    required List<({IconData icon, String text, String semantics})> meta,
  }) {
    final parts = <String>[title, statusLabel];
    if (showPercent) {
      parts.add('$percent percent');
    } else if (indeterminate) {
      parts.add('Progress unknown');
    }
    parts.addAll(meta.map((item) => item.semantics));
    if (error != null && error.isNotEmpty) {
      parts.add('Error: $error');
    }
    return '${parts.join('. ')}.';
  }

  void _handleMenuAction(_TorrentMenuAction action) {
    switch (action) {
      case _TorrentMenuAction.pauseOrResume:
        onPauseOrResume?.call();
      case _TorrentMenuAction.recheck:
        onRecheck?.call();
      case _TorrentMenuAction.remove:
        onRemove?.call();
    }
  }

  List<PopupMenuEntry<_TorrentMenuAction>> _menuItems(BuildContext context) {
    final colors = context.colorScheme;
    final paused = isTorrentPaused(torrent);
    return <PopupMenuEntry<_TorrentMenuAction>>[
      if (onPauseOrResume != null)
        PopupMenuItem<_TorrentMenuAction>(
          value: _TorrentMenuAction.pauseOrResume,
          child: _menuRow(
            paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            paused ? 'Resume' : 'Pause',
          ),
        ),
      if (onRecheck != null)
        PopupMenuItem<_TorrentMenuAction>(
          value: _TorrentMenuAction.recheck,
          child: _menuRow(Icons.fact_check_outlined, 'Recheck'),
        ),
      if (onRemove != null) ...<PopupMenuEntry<_TorrentMenuAction>>[
        const PopupMenuDivider(),
        PopupMenuItem<_TorrentMenuAction>(
          value: _TorrentMenuAction.remove,
          child: _menuRow(
            Icons.delete_outline_rounded,
            'Remove',
            color: colors.error,
          ),
        ),
      ],
    ];
  }

  Widget _menuRow(IconData icon, String label, {Color? color}) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 20, color: color),
        const SizedBox(width: AppSpacing.sm),
        Text(label, style: TextStyle(color: color)),
      ],
    );
  }

  List<({IconData icon, String text, String semantics})> _metaEntries() {
    final items = <({IconData icon, String text, String semantics})>[];
    if (torrent.hasMetadata && torrent.totalBytes > 0) {
      final downloaded = formatBytes(torrent.downloadedBytes);
      final total = formatBytes(torrent.totalBytes);
      items.add((
        icon: Icons.storage_rounded,
        text: '$downloaded / $total',
        semantics: 'Downloaded $downloaded of $total',
      ));
    }
    if (torrent.downloadRateBps > 0) {
      final rate = formatTransferRate(torrent.downloadRateBps);
      items.add((
        icon: Icons.south_rounded,
        text: rate,
        semantics: 'Download speed $rate',
      ));
    }
    if (torrent.uploadRateBps > 0) {
      final rate = formatTransferRate(torrent.uploadRateBps);
      items.add((
        icon: Icons.north_rounded,
        text: rate,
        semantics: 'Upload speed $rate',
      ));
    }
    return items;
  }
}

class _MetaValue extends StatelessWidget {
  const _MetaValue({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 14, color: colors.onSurfaceVariant),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            text,
            style: context.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
        ),
      ],
    );
  }
}
