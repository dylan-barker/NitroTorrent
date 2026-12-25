import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/app_toast.dart';
import '../../../data/torrent_engine/engine_probe.dart'
    show torrentEngineProvider;
import '../../../data/torrent_engine/torrent_engine.dart';
import '../../../data/torrent_engine/torrent_input.dart';
import '../application/downloads_controller.dart';
import '../application/file_selection.dart';
import '../application/torrent_metadata.dart';
import 'widgets/file_selection_dialog.dart';

/// Adds the `.torrent` file at [filePath] and lets the user pick its files.
///
/// Multi-file torrents open the file picker; single-file torrents are applied
/// directly. Returns true when the torrent was added.
Future<bool> addTorrentFileWithFilePicker(
  BuildContext context,
  WidgetRef ref,
  String filePath,
) async {
  final path = filePath.trim();
  final validation = torrentFileValidationError(path);
  if (validation != null) {
    _showMessage(context, validation, kind: AppToastKind.error);
    return false;
  }

  final controller = ref.read(downloadsControllerProvider.notifier);
  int? id;
  try {
    id = await controller.addTorrentFilePending(path);
    // A .torrent file already contains its metadata, so the file list is
    // available without waiting for peers.
    final files = await controller.getTorrentFiles(id);
    if (!context.mounted) {
      await _cancelPending(controller, id);
      return false;
    }
    if (files.isEmpty) {
      await _cancelPending(controller, id);
      if (context.mounted) {
        _showMessage(
          context,
          'The torrent has no files to download.',
          kind: AppToastKind.error,
        );
      }
      return false;
    }

    if (files.length == 1) {
      final priorities = buildFilePriorities(files, <int>{files.single.index});
      if (priorities == null) {
        await _cancelPending(controller, id);
        if (context.mounted) {
          _showMessage(
            context,
            'The torrent has no files to download.',
            kind: AppToastKind.error,
          );
        }
        return false;
      }
      await controller.confirmTorrentFileAdded(
        id: id,
        sourcePath: path,
        priorities: priorities,
        selectedFiles: null,
      );
      if (context.mounted) {
        _showMessage(context, 'Torrent added.', kind: AppToastKind.success);
      }
      return true;
    }

    final result = await showFileSelectionDialog(
      context,
      torrentId: id,
      initialFiles: files,
    );
    if (!result.confirmed) {
      await _cancelPending(controller, id);
      if (context.mounted) _showMessage(context, 'Adding torrent cancelled.');
      return false;
    }

    final selected = effectiveFileSelection(files, result.selectedIndexes);
    final priorities = buildFilePriorities(files, selected);
    if (priorities == null) {
      await _cancelPending(controller, id);
      if (context.mounted) {
        _showMessage(
          context,
          'Choose at least one file to download.',
          kind: AppToastKind.error,
        );
      }
      return false;
    }
    final storedSelection = selectsAllFiles(files, selected) ? null : selected;
    await controller.confirmTorrentFileAdded(
      id: id,
      sourcePath: path,
      priorities: priorities,
      selectedFiles: storedSelection,
    );
    if (context.mounted) {
      _showMessage(context, 'Torrent added.', kind: AppToastKind.success);
    }
    return true;
  } catch (error) {
    if (id != null) await _cancelPending(controller, id);
    if (context.mounted) {
      _showMessage(context, _errorMessage(error), kind: AppToastKind.error);
    }
    return false;
  }
}

/// Adds [magnetUri] and lets the user pick files once metadata arrives.
///
/// The picker opens immediately in a waiting state; the user can cancel or
/// choose to download every file without waiting. Returns true when the
/// torrent was added.
Future<bool> addMagnetWithFilePicker(
  BuildContext context,
  WidgetRef ref,
  String magnetUri,
) async {
  final link = magnetUri.trim();
  final validation = magnetLinkValidationError(link);
  if (validation != null) {
    _showMessage(context, validation, kind: AppToastKind.error);
    return false;
  }

  final controller = ref.read(downloadsControllerProvider.notifier);
  int? id;
  try {
    id = await controller.addMagnetPending(link);
  } catch (error) {
    if (context.mounted) {
      _showMessage(context, _errorMessage(error), kind: AppToastKind.error);
    }
    return false;
  }
  if (!context.mounted) {
    await _cancelPending(controller, id);
    return false;
  }

  final result = await showFileSelectionDialog(context, torrentId: id);
  if (!result.confirmed) {
    await _cancelPending(controller, id);
    if (context.mounted) _showMessage(context, 'Adding torrent cancelled.');
    return false;
  }

  try {
    final selectedIndexes = result.selectedIndexes;
    if (selectedIndexes == null) {
      // Download all was chosen before metadata was known.
      await controller.confirmMagnetDownloadAllPending(id: id, magnetUri: link);
    } else {
      final files = await _loadFiles(ref, controller, id);
      final selected = effectiveFileSelection(files, selectedIndexes);
      final priorities = buildFilePriorities(files, selected);
      if (priorities == null) {
        throw const TorrentEngineException(
          TorrentEngineErrorKind.invalidInput,
          'Choose at least one file to download.',
        );
      }
      final storedSelection = selectsAllFiles(files, selected)
          ? null
          : selected;
      await controller.confirmMagnetAdded(
        id: id,
        magnetUri: link,
        priorities: priorities,
        selectedFiles: storedSelection,
      );
    }
    if (context.mounted) {
      _showMessage(context, 'Torrent added.', kind: AppToastKind.success);
    }
    return true;
  } catch (error) {
    await _cancelPending(controller, id);
    if (context.mounted) {
      _showMessage(context, _errorMessage(error), kind: AppToastKind.error);
    }
    return false;
  }
}

Future<List<TorrentFile>> _loadFiles(
  WidgetRef ref,
  DownloadsController controller,
  int id,
) async {
  var files = await controller.getTorrentFiles(id);
  if (files.isNotEmpty) return files;
  final engine = ref.read(torrentEngineProvider);
  if (await waitForTorrentMetadata(engine, id)) {
    files = await controller.getTorrentFiles(id);
  }
  return files;
}

Future<void> _cancelPending(DownloadsController controller, int id) async {
  try {
    await controller.cancelPendingTorrent(id);
  } catch (_) {
    // Best effort; the pending torrent may already be gone.
  }
}

String _errorMessage(Object error) {
  return error is TorrentEngineException
      ? error.message
      : 'The torrent could not be added. Try again.';
}

void _showMessage(
  BuildContext context,
  String message, {
  AppToastKind kind = AppToastKind.info,
}) {
  showAppToast(context, message, kind: kind);
}
