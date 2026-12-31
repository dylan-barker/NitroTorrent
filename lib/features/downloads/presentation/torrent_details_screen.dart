import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/byte_format.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/glass_app_bar.dart';
import '../../../core/widgets/glass_panel.dart';
import '../../../core/widgets/nitro_progress_bar.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/secondary_button.dart';
import '../../../core/widgets/settings_section.dart';
import '../../../data/torrent_engine/torrent_engine.dart';
import '../application/downloads_controller.dart';
import '../application/file_selection.dart';
import 'torrent_actions.dart';
import 'widgets/torrent_status_view.dart';

/// Details for one torrent: live overview, supported engine data and controls.
class TorrentDetailsScreen extends ConsumerWidget {
  const TorrentDetailsScreen({super.key, required this.torrentId});

  final int torrentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloads = ref.watch(downloadsControllerProvider);
    final torrent = downloads.value?[torrentId];

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const GlassAppBar(title: Text('Torrent details')),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding =
                constraints.maxWidth < AppBreakpoints.compact
                ? AppSpacing.lg
                : AppSpacing.xl;
            final child = torrent == null
                ? _missingContent(context, ref, downloads)
                : _DetailsBody(torrent: torrent);
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.detailMaxWidth,
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: child,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _missingContent(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<Object?> downloads,
  ) {
    if (downloads.isLoading && !downloads.hasValue) {
      return const Center(
        key: Key('details-loading'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(),
            SizedBox(height: AppSpacing.lg),
            Text('Loading torrent details…'),
          ],
        ),
      );
    }
    if (downloads.hasError) {
      return EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Torrent engine unavailable',
        message: downloads.error is TorrentEngineException
            ? (downloads.error! as TorrentEngineException).message
            : 'The torrent engine could not be read.',
        action: PrimaryButton(
          label: 'Try again',
          icon: Icons.refresh_rounded,
          onPressed: () => ref.invalidate(downloadsControllerProvider),
        ),
      );
    }
    return EmptyState(
      icon: Icons.search_off_rounded,
      title: 'Torrent not available',
      message: 'This torrent may have been removed.',
      action: SecondaryButton(
        key: const Key('details-back'),
        label: 'Back to downloads',
        icon: Icons.arrow_back_rounded,
        onPressed: () => context.pop(),
      ),
    );
  }
}

class _DetailsBody extends ConsumerWidget {
  const _DetailsBody({required this.torrent});

  final TorrentSnapshot torrent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colorScheme;
    final ratio = torrent.downloadedBytes > 0
        ? (torrent.uploadedBytes / torrent.downloadedBytes).toStringAsFixed(2)
        : '—';
    final statusLabel = torrentStatusVisual(context, torrent.status).label;

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      children: <Widget>[
        _HeaderCard(torrent: torrent),
        const SizedBox(height: AppSpacing.xl),
        SettingsSection(
          title: 'Overview',
          children: <Widget>[
            _InfoRow(
              label: 'Size',
              value: torrent.hasMetadata && torrent.totalBytes > 0
                  ? formatBytes(torrent.totalBytes)
                  : 'Unknown',
            ),
            _InfoRow(
              label: 'Downloaded',
              value: formatBytes(torrent.downloadedBytes),
            ),
            _InfoRow(
              label: 'Uploaded',
              value: formatBytes(torrent.uploadedBytes),
            ),
            _InfoRow(label: 'Ratio', value: ratio),
            _InfoRow(
              label: 'Download speed',
              value: formatTransferRate(torrent.downloadRateBps),
              tabular: true,
            ),
            _InfoRow(
              label: 'Upload speed',
              value: formatTransferRate(torrent.uploadRateBps),
              tabular: true,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        _FilesSection(torrent: torrent),
        const SizedBox(height: AppSpacing.xl),
        SettingsSection(
          title: 'Trackers',
          description:
              'Tracker count reported by the engine. Tracker addresses and '
              'per-tracker status are not listed here.',
          children: <Widget>[
            _InfoRow(label: 'Total', value: '${torrent.trackerCount}'),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        SettingsSection(
          title: 'Peers',
          description:
              'Only connection counts are shown here; peer addresses are not '
              'listed.',
          children: <Widget>[
            _InfoRow(label: 'Connected peers', value: '${torrent.peers}'),
            _InfoRow(label: 'Connected seeds', value: '${torrent.seeds}'),
            _InfoRow(label: 'Known peers', value: '${torrent.knownPeers}'),
            _InfoRow(
              label: 'DHT nodes',
              value: torrent.dhtNodes == null
                  ? 'Disabled'
                  : '${torrent.dhtNodes}',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        SettingsSection(
          title: 'General',
          children: <Widget>[
            _InfoRow(label: 'Status', value: statusLabel),
            _InfoRow(
              label: 'Metadata',
              value: torrent.hasMetadata ? 'Available' : 'Fetching…',
            ),
            _InfoRow(label: 'Save folder', value: torrent.savePath),
            _InfoRow(label: 'Engine torrent id', value: '${torrent.id}'),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const Key('details-remove'),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.error,
              side: BorderSide(color: colors.error.withValues(alpha: 0.5)),
            ),
            onPressed: () async {
              final removed = await removeTorrentWithConfirmation(
                context,
                ref,
                torrent,
              );
              if (removed && context.mounted) context.pop();
            },
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Remove torrent'),
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }
}

class _HeaderCard extends ConsumerWidget {
  const _HeaderCard({required this.torrent});

  final TorrentSnapshot torrent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colorScheme;
    final visual = torrentStatusVisual(context, torrent.status);
    final title = torrentDisplayName(torrent);
    final paused = isTorrentPaused(torrent);
    final showPercent = torrent.hasMetadata || torrent.isComplete;
    final percent = (torrent.progress.clamp(0.0, 1.0) * 100).round();
    final indeterminate =
        !torrent.hasMetadata &&
        torrent.status == TorrentStatus.fetchingMetadata;
    final error = torrent.errorMessage?.trim();
    final isDark = colors.brightness == Brightness.dark;

    return GlassPanel(
      blurSigma: 18,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    visual.color.withValues(alpha: isDark ? 0.065 : 0.04),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    visual.color.withValues(alpha: 0.95),
                    visual.color.withValues(alpha: 0.2),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    TorrentStatusBadge(visual: visual, size: 56),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              style: context.textTheme.titleLarge,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TorrentStatusPill(visual: visual),
                        ],
                      ),
                    ),
                  ],
                ),
                if (error != null && error.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    error,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: colors.error,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: NitroProgressBar(
                        value: indeterminate
                            ? null
                            : torrent.progress.clamp(0.0, 1.0),
                        color: torrentProgressColor(context, torrent.status),
                        height: 8,
                        semanticsLabel: '$title progress',
                        semanticsValue: showPercent ? '$percent%' : null,
                      ),
                    ),
                    if (showPercent) ...<Widget>[
                      const SizedBox(width: AppSpacing.md),
                      Text(
                        '$percent%',
                        style: context.textTheme.labelLarge?.copyWith(
                          fontFeatures: AppTypography.tabularFigures,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.sm,
                  children: <Widget>[
                    if (!torrent.isComplete)
                      PrimaryButton(
                        key: const Key('details-pause-resume'),
                        label: paused ? 'Resume' : 'Pause',
                        icon: paused
                            ? Icons.play_arrow_rounded
                            : Icons.pause_rounded,
                        onPressed: () =>
                            toggleTorrentPause(context, ref, torrent),
                      ),
                    SecondaryButton(
                      key: const Key('details-recheck'),
                      label: 'Recheck',
                      icon: Icons.fact_check_outlined,
                      onPressed: () async {
                        await recheckTorrent(context, ref, torrent);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilesSection extends ConsumerWidget {
  const _FilesSection({required this.torrent});

  final TorrentSnapshot torrent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!torrent.hasMetadata) {
      return SettingsSection(
        title: 'Files',
        description: 'The engine is still fetching torrent metadata.',
        children: const <Widget>[
          _Note('Files will appear when the file list is available.'),
        ],
      );
    }

    final files = ref.watch(torrentFilesProvider(torrent.id));
    return files.when(
      loading: () => SettingsSection(
        title: 'Files',
        children: const <Widget>[
          Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: AppSpacing.md),
                Text('Loading files…'),
              ],
            ),
          ),
        ],
      ),
      error: (error, stackTrace) => SettingsSection(
        title: 'Files',
        children: <Widget>[
          _Note(
            error is TorrentEngineException
                ? error.message
                : 'The engine’s files could not be read.',
          ),
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.lg,
              right: AppSpacing.lg,
              bottom: AppSpacing.lg,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SecondaryButton(
                label: 'Try again',
                icon: Icons.refresh_rounded,
                onPressed: () =>
                    ref.invalidate(torrentFilesProvider(torrent.id)),
              ),
            ),
          ),
        ],
      ),
      data: (files) {
        if (files.isEmpty) {
          return const SettingsSection(
            title: 'Files',
            children: <Widget>[_Note('The engine reported no files.')],
          );
        }
        final savedSelection = ref.watch(
          torrentSelectedFilesProvider(torrent.id),
        );
        final selected = effectiveFileSelection(files, savedSelection);
        final selectedBytes = files
            .where((file) => selected.contains(file.index))
            .fold<int>(0, (sum, file) => sum + file.size);
        return SettingsSection(
          title: 'Files',
          description:
              '${selected.length} of ${files.length} files selected · '
              '${formatBytes(selectedBytes)}. Check files to download them; '
              'changes apply immediately.',
          children: <Widget>[
            for (final file in files)
              _TorrentFileRow(
                file: file,
                selected: selected.contains(file.index),
                canDeselect: selected.length > 1,
                onChanged: (value) {
                  final next = Set<int>.of(selected);
                  if (value) {
                    next.add(file.index);
                  } else {
                    next.remove(file.index);
                  }
                  updateTorrentFileSelection(
                    context,
                    ref,
                    torrent,
                    files,
                    next,
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _TorrentFileRow extends StatelessWidget {
  const _TorrentFileRow({
    required this.file,
    required this.selected,
    required this.canDeselect,
    required this.onChanged,
  });

  final TorrentFile file;
  final bool selected;
  final bool canDeselect;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;
    final percent = (file.progress * 100).round();
    final name = file.name.trim().isEmpty
        ? (file.path.trim().isEmpty ? 'File ${file.index + 1}' : file.path)
        : file.name;
    final showPath = file.path.trim().isNotEmpty && file.path.trim() != name;
    final enabled = !selected || canDeselect;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Checkbox(
                key: ValueKey<String>('details-file-${file.index}'),
                value: selected,
                onChanged: enabled
                    ? (value) => onChanged(value ?? false)
                    : null,
                semanticLabel: 'Download $name',
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(name, style: textTheme.bodyLarge),
                    if (showPath)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          file.path,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Text(
                formatBytes(file.size),
                style: textTheme.bodySmall?.copyWith(
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: LinearProgressIndicator(
                  value: file.progress,
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  backgroundColor: colors.surfaceContainerHighest.withValues(
                    alpha: 0.5,
                  ),
                  color: colors.primary,
                  semanticsLabel: '$name progress',
                  semanticsValue: '$percent%',
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Text(
                '$percent%',
                style: textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.tabular = false,
  });

  final String label;
  final String value;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              flex: 2,
              child: Text(
                label,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              flex: 3,
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: context.textTheme.bodyMedium?.copyWith(
                  fontFeatures: tabular ? AppTypography.tabularFigures : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Text(
        message,
        style: context.textTheme.bodyMedium?.copyWith(
          color: context.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
