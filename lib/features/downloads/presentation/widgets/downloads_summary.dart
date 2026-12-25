import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/format/byte_format.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../data/torrent_engine/torrent_engine.dart';
import '../../application/downloads_controller.dart';

/// Live aggregate of the current transfer list: overall speeds and status
/// counts. This is a small widget of its own so speed updates do not rebuild
/// the list rows.
class DownloadsSummary extends ConsumerWidget {
  const DownloadsSummary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colorScheme;
    final torrents =
        ref.watch(downloadsControllerProvider).value ??
        const <int, TorrentSnapshot>{};
    if (torrents.isEmpty) return const SizedBox.shrink();

    var downloadRate = 0;
    var uploadRate = 0;
    var activeCount = 0;
    var completedCount = 0;
    for (final torrent in torrents.values) {
      downloadRate += torrent.downloadRateBps;
      uploadRate += torrent.uploadRateBps;
      if (torrent.isComplete ||
          torrent.status == TorrentStatus.completed ||
          torrent.status == TorrentStatus.seeding) {
        completedCount += 1;
      } else if (!torrent.isPaused &&
          torrent.status != TorrentStatus.paused &&
          torrent.status != TorrentStatus.error &&
          torrent.status != TorrentStatus.unknown &&
          torrent.status != TorrentStatus.queued) {
        activeCount += 1;
      }
    }

    final isDark = colors.brightness == Brightness.dark;
    final downloadMetric = _SpeedMetric(
      key: const Key('downloads-summary-download'),
      icon: Icons.south_rounded,
      color: colors.primary,
      label: 'Download',
      value: formatTransferRate(downloadRate),
    );
    final uploadMetric = _SpeedMetric(
      key: const Key('downloads-summary-upload'),
      icon: Icons.north_rounded,
      color: colors.tertiary,
      label: 'Upload',
      value: formatTransferRate(uploadRate),
    );
    final counts = Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: <Widget>[
        _CountPill(
          key: const Key('downloads-summary-active'),
          icon: Icons.bolt_rounded,
          color: colors.primary,
          label: '$activeCount active',
        ),
        _CountPill(
          key: const Key('downloads-summary-completed'),
          icon: Icons.check_circle_rounded,
          color: context.semanticColors.success,
          label: '$completedCount completed',
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 640;
        final metrics = compact
            ? Row(
                children: <Widget>[
                  Expanded(child: downloadMetric),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(child: uploadMetric),
                ],
              )
            : Row(
                children: <Widget>[
                  Expanded(child: downloadMetric),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(child: uploadMetric),
                  const SizedBox(width: AppSpacing.xl),
                  counts,
                ],
              );

        return Container(
          key: const Key('downloads-summary'),
          padding: EdgeInsets.all(compact ? AppSpacing.lg : AppSpacing.xl),
          decoration: BoxDecoration(
            borderRadius: AppRadius.cardBorder,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Color.alphaBlend(
                  colors.primary.withValues(alpha: isDark ? 0.16 : 0.08),
                  colors.surfaceContainerLow,
                ),
                colors.surfaceContainerLow,
                Color.alphaBlend(
                  colors.tertiary.withValues(alpha: isDark ? 0.08 : 0.04),
                  colors.surfaceContainerLow,
                ),
              ],
              stops: const <double>[0, 0.55, 1],
            ),
            border: Border.all(
              color: colors.primary.withValues(alpha: isDark ? 0.26 : 0.16),
            ),
            boxShadow: isDark
                ? <BoxShadow>[
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.08),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                  ]
                : null,
          ),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    metrics,
                    const SizedBox(height: AppSpacing.md),
                    counts,
                  ],
                )
              : metrics,
        );
      },
    );
  }
}

class _SpeedMetric extends StatelessWidget {
  const _SpeedMetric({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Row(
      children: <Widget>[
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                color.withValues(alpha: 0.22),
                color.withValues(alpha: 0.06),
              ],
            ),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Icon(icon, size: 22, color: color),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                label.toUpperCase(),
                style: context.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: context.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: AppTypography.tabularFigures,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: AppSpacing.xs),
          Text(
            label,
            style: context.textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
