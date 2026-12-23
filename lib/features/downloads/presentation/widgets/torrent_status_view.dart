import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../data/torrent_engine/torrent_engine.dart';

/// Visual tokens for one torrent status; always paired with a text label.
class TorrentStatusVisual {
  const TorrentStatusVisual({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;
}

/// Display name, keeping metadata fetching explicit when the engine has none.
String torrentDisplayName(TorrentSnapshot torrent) {
  final name = torrent.name.trim();
  return name.isEmpty ? 'Torrent' : name;
}

/// Whether the engine currently reports the torrent as paused.
bool isTorrentPaused(TorrentSnapshot torrent) {
  return torrent.isPaused || torrent.status == TorrentStatus.paused;
}

TorrentStatusVisual torrentStatusVisual(
  BuildContext context,
  TorrentStatus status,
) {
  final colors = context.colorScheme;
  return switch (status) {
    TorrentStatus.queued => TorrentStatusVisual(
      label: 'Queued',
      icon: Icons.schedule_rounded,
      color: colors.onSurfaceVariant,
    ),
    TorrentStatus.checking => TorrentStatusVisual(
      label: 'Checking',
      icon: Icons.fact_check_outlined,
      color: colors.primary,
    ),
    TorrentStatus.fetchingMetadata => TorrentStatusVisual(
      label: 'Fetching torrent info…',
      icon: Icons.travel_explore_rounded,
      color: colors.primary,
    ),
    TorrentStatus.downloading => TorrentStatusVisual(
      label: 'Downloading',
      icon: Icons.downloading_rounded,
      color: colors.primary,
    ),
    TorrentStatus.seeding => TorrentStatusVisual(
      label: 'Seeding',
      icon: Icons.upload_rounded,
      color: context.semanticColors.success,
    ),
    TorrentStatus.completed => TorrentStatusVisual(
      label: 'Completed',
      icon: Icons.check_circle_rounded,
      color: context.semanticColors.success,
    ),
    TorrentStatus.paused => TorrentStatusVisual(
      label: 'Paused',
      icon: Icons.pause_circle_outline_rounded,
      color: colors.onSurfaceVariant,
    ),
    TorrentStatus.error => TorrentStatusVisual(
      label: 'Error',
      icon: Icons.error_outline_rounded,
      color: colors.error,
    ),
    TorrentStatus.unknown => TorrentStatusVisual(
      label: 'Unknown',
      icon: Icons.help_outline_rounded,
      color: colors.onSurfaceVariant,
    ),
  };
}

Color torrentProgressColor(BuildContext context, TorrentStatus status) {
  final colors = context.colorScheme;
  return switch (status) {
    TorrentStatus.error => colors.error,
    TorrentStatus.completed ||
    TorrentStatus.seeding => context.semanticColors.success,
    _ => colors.primary,
  };
}
