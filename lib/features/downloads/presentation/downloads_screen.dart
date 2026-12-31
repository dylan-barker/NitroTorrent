import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/glass_app_bar.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/secondary_button.dart';
import '../../../data/torrent_engine/torrent_engine.dart';
import '../application/downloads_controller.dart';
import '../application/downloads_filter.dart';
import '../application/downloads_view_state.dart';
import 'torrent_actions.dart';
import 'widgets/add_torrent_sheet.dart';
import 'widgets/downloads_summary.dart';
import 'widgets/torrent_list_item.dart';

/// Downloads destination: starts the engine session, lists live torrents and
/// opens the add-torrent sheet.
class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key});

  Future<void> _openAddTorrent(BuildContext context, WidgetRef ref) async {
    final added = await showAddTorrentSheet(context);
    if (!context.mounted || added != true) return;
    final query = ref.read(downloadsQueryProvider);
    if (query.filter != TorrentFilter.all) {
      ref.read(downloadsQueryProvider.notifier).setFilter(TorrentFilter.all);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(downloadsViewProvider);
    final query = ref.watch(downloadsQueryProvider);
    final hasTorrents = view.totalCount > 0;
    final isCompact = MediaQuery.sizeOf(context).width < AppBreakpoints.compact;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: GlassAppBar(
        title: Text(isCompact ? 'NitroTorrent' : 'Downloads'),
        actions: <Widget>[
          if (hasTorrents && !isCompact)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: FilledButton.icon(
                key: const Key('downloads-add'),
                onPressed: () => _openAddTorrent(context, ref),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add torrent'),
              ),
            ),
          if (hasTorrents)
            PopupMenuButton<TorrentSort>(
              key: const Key('downloads-sort'),
              tooltip: 'Sort torrents',
              icon: const Icon(Icons.sort_rounded),
              onSelected: (sort) =>
                  ref.read(downloadsQueryProvider.notifier).setSort(sort),
              itemBuilder: (context) => <PopupMenuEntry<TorrentSort>>[
                for (final sort in TorrentSort.values)
                  PopupMenuItem<TorrentSort>(
                    value: sort,
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 24,
                          child: sort == query.sort
                              ? const Icon(Icons.check_rounded, size: 18)
                              : null,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(_sortLabel(sort)),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding =
                constraints.maxWidth < AppBreakpoints.compact
                ? AppSpacing.lg
                : AppSpacing.xl;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.wideContentMaxWidth,
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: _buildBody(context, ref, view, query),
                ),
              ),
            );
          },
        ),
      ),
      floatingActionButton: hasTorrents && isCompact
          ? FloatingActionButton.extended(
              key: const Key('downloads-add'),
              onPressed: () => _openAddTorrent(context, ref),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add torrent'),
            )
          : null,
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    DownloadsViewState view,
    DownloadsQuery query,
  ) {
    if (view.phase == DownloadsViewPhase.loading) {
      return const _LoadingState();
    }
    if (view.phase == DownloadsViewPhase.error) {
      return _ErrorState(
        error: view.error!,
        onRetry: () => ref.invalidate(downloadsControllerProvider),
      );
    }
    if (view.totalCount == 0) {
      return EmptyState(
        icon: Icons.download_outlined,
        title: 'No torrents yet',
        message: 'Magnet links and .torrent files you add will appear here.',
        action: PrimaryButton(
          key: const Key('downloads-add-empty'),
          label: 'Add torrent',
          icon: Icons.add_rounded,
          onPressed: () => _openAddTorrent(context, ref),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: AppSpacing.lg),
        const DownloadsSummary(),
        const SizedBox(height: AppSpacing.xs),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final filter in TorrentFilter.values)
                ChoiceChip(
                  key: Key('downloads-filter-${filter.name}'),
                  label: Text(_filterLabel(filter)),
                  selected: query.filter == filter,
                  onSelected: (_) => ref
                      .read(downloadsQueryProvider.notifier)
                      .setFilter(filter),
                ),
            ],
          ),
        ),
        Expanded(
          child: view.visibleIds.isEmpty
              ? EmptyState(
                  icon: Icons.filter_alt_off_outlined,
                  title: 'No torrents match this filter',
                  message: 'Choose another filter or show all torrents.',
                  action: SecondaryButton(
                    label: 'Show all',
                    onPressed: () => ref
                        .read(downloadsQueryProvider.notifier)
                        .setFilter(TorrentFilter.all),
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    0,
                    AppSpacing.xs,
                    0,
                    AppSpacing.xxl + AppSpacing.xl,
                  ),
                  itemCount: view.visibleIds.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final id = view.visibleIds[index];
                    return _TorrentRow(key: ValueKey<int>(id), torrentId: id);
                  },
                ),
        ),
      ],
    );
  }
}

/// Watches one torrent so engine progress changes rebuild only that row.
class _TorrentRow extends ConsumerStatefulWidget {
  const _TorrentRow({super.key, required this.torrentId});

  final int torrentId;

  @override
  ConsumerState<_TorrentRow> createState() => _TorrentRowState();
}

class _TorrentRowState extends ConsumerState<_TorrentRow> {
  bool _pauseToggleBusy = false;

  Future<void> _togglePause(TorrentSnapshot torrent) async {
    if (_pauseToggleBusy) return;
    setState(() => _pauseToggleBusy = true);
    try {
      await toggleTorrentPause(context, ref, torrent);
    } finally {
      if (mounted) setState(() => _pauseToggleBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final torrent = ref.watch(torrentSnapshotProvider(widget.torrentId));
    if (torrent == null) return const SizedBox.shrink();

    return TorrentListItem(
      torrent: torrent,
      onTap: () => context.push(AppRoutes.torrentDetails(torrent.id)),
      onPauseOrResume: () => _togglePause(torrent),
      isPauseToggleBusy: _pauseToggleBusy,
      onRecheck: () => recheckTorrent(context, ref, torrent),
      onRemove: () => removeTorrentWithConfirmation(context, ref, torrent),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Semantics(
      liveRegion: true,
      child: Center(
        key: const Key('downloads-loading'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const CircularProgressIndicator(),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Starting torrent engine…',
              style: context.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final message = error is TorrentEngineException
        ? (error as TorrentEngineException).message
        : 'The torrent engine could not be started.';
    return Semantics(
      liveRegion: true,
      child: EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Torrent engine unavailable',
        message: message,
        action: PrimaryButton(
          key: const Key('downloads-retry'),
          label: 'Try again',
          icon: Icons.refresh_rounded,
          onPressed: onRetry,
        ),
      ),
    );
  }
}

String _filterLabel(TorrentFilter filter) {
  return switch (filter) {
    TorrentFilter.all => 'All',
    TorrentFilter.active => 'Active',
    TorrentFilter.queued => 'Queued',
    TorrentFilter.completed => 'Completed',
    TorrentFilter.paused => 'Paused',
    TorrentFilter.failed => 'Error',
  };
}

String _sortLabel(TorrentSort sort) {
  return switch (sort) {
    TorrentSort.status => 'Status',
    TorrentSort.name => 'Name',
    TorrentSort.progress => 'Progress',
    TorrentSort.size => 'Size',
  };
}
