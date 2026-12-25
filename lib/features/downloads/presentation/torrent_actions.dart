import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../data/torrent_engine/torrent_engine.dart';
import '../application/downloads_controller.dart';
import '../application/file_selection.dart';
import 'widgets/torrent_status_view.dart';

/// Pauses or resumes [torrent] through the Downloads controller.
Future<void> toggleTorrentPause(
  BuildContext context,
  WidgetRef ref,
  TorrentSnapshot torrent,
) async {
  // Completed torrents never seed again; there is nothing to pause/resume.
  if (torrent.isComplete) return;
  final wasPaused = isTorrentPaused(torrent);
  final controller = ref.read(downloadsControllerProvider.notifier);
  try {
    if (wasPaused) {
      await controller.resumeTorrent(torrent.id);
    } else {
      await controller.pauseTorrent(torrent.id);
    }
    if (!context.mounted) return;
    _showMessage(context, wasPaused ? 'Torrent resumed.' : 'Torrent paused.');
  } catch (error) {
    if (!context.mounted) return;
    _showMessage(context, _actionError(error), kind: AppToastKind.error);
  }
}

/// Applies a new file selection for [torrent] and remembers it.
///
/// The engine resumes a torrent when priorities change, so a paused torrent is
/// paused again afterwards.
Future<void> updateTorrentFileSelection(
  BuildContext context,
  WidgetRef ref,
  TorrentSnapshot torrent,
  List<TorrentFile> files,
  Set<int> selectedIndexes,
) async {
  final priorities = buildFilePriorities(files, selectedIndexes);
  if (priorities == null) {
    _showMessage(
      context,
      'Choose at least one file to download.',
      kind: AppToastKind.error,
    );
    return;
  }
  final storedSelection = selectsAllFiles(files, selectedIndexes)
      ? null
      : selectedIndexes;
  final wasPaused = isTorrentPaused(torrent);
  final controller = ref.read(downloadsControllerProvider.notifier);
  try {
    await controller.updateFileSelection(
      id: torrent.id,
      priorities: priorities,
      selectedFiles: storedSelection,
    );
    if (wasPaused) await controller.pauseTorrent(torrent.id);
  } catch (error) {
    if (context.mounted) {
      _showMessage(context, _actionError(error), kind: AppToastKind.error);
    }
  }
}

/// Asks the engine to recheck [torrent]'s files.
Future<void> recheckTorrent(
  BuildContext context,
  WidgetRef ref,
  TorrentSnapshot torrent,
) async {
  final controller = ref.read(downloadsControllerProvider.notifier);
  try {
    await controller.recheckTorrent(torrent.id);
    if (!context.mounted) return;
    _showMessage(context, 'Recheck requested.');
  } catch (error) {
    if (!context.mounted) return;
    _showMessage(context, _actionError(error), kind: AppToastKind.error);
  }
}

/// Removes [torrent] only after an explicit keep/delete choice.
///
/// Deletion requires a second, separate confirmation that states the data is
/// permanently deleted. Returns true when the engine accepted the removal.
Future<bool> removeTorrentWithConfirmation(
  BuildContext context,
  WidgetRef ref,
  TorrentSnapshot torrent,
) async {
  final controller = ref.read(downloadsControllerProvider.notifier);
  final name = torrentDisplayName(torrent);
  final choice = await showDialog<TorrentRemoveChoice>(
    context: context,
    builder: (dialogContext) => _RemoveChoiceDialog(name: name),
  );
  if (choice == null || !context.mounted) return false;

  if (choice == TorrentRemoveChoice.deleteFiles) {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _DeleteFilesDialog(name: name),
    );
    if (confirmed != true || !context.mounted) return false;
  }

  final deleteFiles = choice == TorrentRemoveChoice.deleteFiles;
  try {
    await controller.removeTorrent(torrent.id, deleteFiles: deleteFiles);
    if (context.mounted) {
      _showMessage(
        context,
        deleteFiles
            ? 'Torrent and downloaded files removed.'
            : 'Torrent removed. Downloaded files kept.',
      );
    }
    return true;
  } catch (error) {
    if (context.mounted) {
      _showMessage(context, _actionError(error), kind: AppToastKind.error);
    }
    return false;
  }
}

enum TorrentRemoveChoice { keepFiles, deleteFiles }

class _RemoveChoiceDialog extends StatelessWidget {
  const _RemoveChoiceDialog({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return AlertDialog(
      title: const Text('Remove torrent?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Choose what happens to downloaded files for “$name”.'),
            const SizedBox(height: 12),
            Text(
              'Keep files leaves the data on disk. Delete files removes the '
              'data permanently after one more confirmation.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          key: const Key('remove-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: const Key('remove-keep-files'),
          onPressed: () =>
              Navigator.of(context).pop(TorrentRemoveChoice.keepFiles),
          child: const Text('Keep files'),
        ),
        FilledButton(
          key: const Key('remove-delete-files'),
          style: FilledButton.styleFrom(
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
          ),
          onPressed: () =>
              Navigator.of(context).pop(TorrentRemoveChoice.deleteFiles),
          child: const Text('Delete files…'),
        ),
      ],
    );
  }
}

class _DeleteFilesDialog extends StatelessWidget {
  const _DeleteFilesDialog({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return AlertDialog(
      title: const Text('Delete downloaded files?'),
      content: SingleChildScrollView(
        child: Text(
          'This permanently deletes the downloaded files for “$name”. '
          'This cannot be undone.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: colors.onSurface),
        ),
      ),
      actions: <Widget>[
        TextButton(
          key: const Key('delete-cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('delete-confirm'),
          style: FilledButton.styleFrom(
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Delete files'),
        ),
      ],
    );
  }
}

String _actionError(Object error) {
  return error is TorrentEngineException
      ? error.message
      : 'That action could not be completed.';
}

void _showMessage(
  BuildContext context,
  String message, {
  AppToastKind kind = AppToastKind.info,
}) {
  showAppToast(context, message, kind: kind);
}
