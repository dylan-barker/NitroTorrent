import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/format/byte_format.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/glass_dialog.dart';
import '../../../../data/torrent_engine/torrent_engine.dart';
import '../../application/downloads_controller.dart';
import '../../application/downloads_view_state.dart';

/// What the user chose in [FileSelectionDialog].
class FileSelectionResult {
  const FileSelectionResult._(this.confirmed, this.selectedIndexes);

  const FileSelectionResult.cancel() : this._(false, null);

  /// [selectedIndexes] is null when every file should download without
  /// waiting for metadata to load.
  const FileSelectionResult.confirmed(Set<int>? selectedIndexes)
    : this._(true, selectedIndexes);

  final bool confirmed;

  /// Native file indexes to download, or null for every file.
  final Set<int>? selectedIndexes;
}

/// Shows the file picker for [torrentId]. Resolves to a cancelled result if
/// the dialog is dismissed without a choice.
Future<FileSelectionResult> showFileSelectionDialog(
  BuildContext context, {
  required int torrentId,
  List<TorrentFile>? initialFiles,
}) async {
  final result = await showDialog<FileSelectionResult>(
    context: context,
    barrierDismissible: false,
    builder: (context) =>
        FileSelectionDialog(torrentId: torrentId, initialFiles: initialFiles),
  );
  return result ?? const FileSelectionResult.cancel();
}

/// Modal picker shown after adding a torrent, before payload data downloads.
///
/// For magnets the file list is unknown at first; the dialog shows a waiting
/// state with Cancel and Download all until metadata arrives.
class FileSelectionDialog extends ConsumerStatefulWidget {
  const FileSelectionDialog({
    super.key,
    required this.torrentId,
    this.initialFiles,
  });

  final int torrentId;
  final List<TorrentFile>? initialFiles;

  @override
  ConsumerState<FileSelectionDialog> createState() =>
      _FileSelectionDialogState();
}

class _FileSelectionDialogState extends ConsumerState<FileSelectionDialog> {
  /// Files the user unchecked. Everything is selected by default.
  final Set<int> _deselected = <int>{};

  void _toggle(int fileIndex, bool selected) {
    setState(() {
      if (selected) {
        _deselected.remove(fileIndex);
      } else {
        _deselected.add(fileIndex);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final initialFiles = widget.initialFiles;
    if (initialFiles != null) {
      return _buildPicker(context, initialFiles);
    }

    final snapshot = ref.watch(torrentSnapshotProvider(widget.torrentId));
    if (snapshot == null || !snapshot.hasMetadata) {
      return _buildWaiting(context);
    }

    final files = ref.watch(torrentFilesProvider(widget.torrentId));
    return files.when(
      loading: () => _buildWaiting(context),
      error: (error, stackTrace) => _buildError(context, error),
      data: (files) {
        if (files.isEmpty) {
          return _buildError(
            context,
            const TorrentEngineException(
              TorrentEngineErrorKind.filesFailed,
              'The torrent reported no files to download.',
            ),
          );
        }
        return _buildPicker(context, files);
      },
    );
  }

  Widget _buildWaiting(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;
    return GlassDialog(
      key: const Key('file-picker-dialog'),
      title: const Text('Choose files to download'),
      content: SizedBox(
        width: 440,
        child: Semantics(
          liveRegion: true,
          child: Column(
            key: const Key('file-picker-waiting'),
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const CircularProgressIndicator(),
              const SizedBox(height: AppSpacing.lg),
              Text('Fetching torrent metadata…', style: textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'NitroTorrent is connecting to peers to read the file list. '
                'The download pauses once the list arrives, before any files '
                'are transferred, until you choose files.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          key: const Key('file-picker-cancel'),
          onPressed: () =>
              Navigator.of(context).pop(const FileSelectionResult.cancel()),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('file-picker-download-all'),
          onPressed: () =>
              Navigator.of(context)
                  .pop(const FileSelectionResult.confirmed(null)),
          child: const Text('Download all'),
        ),
      ],
    );
  }

  Widget _buildError(BuildContext context, Object error) {
    final colors = context.colorScheme;
    final message = error is TorrentEngineException
        ? error.message
        : 'The torrent’s files could not be read.';
    return GlassDialog(
      key: const Key('file-picker-dialog'),
      title: const Text('Choose files to download'),
      content: SizedBox(
        width: 440,
        child: Semantics(
          liveRegion: true,
          child: Text(
            message,
            key: const Key('file-picker-error'),
            style: context.textTheme.bodyMedium?.copyWith(color: colors.error),
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          key: const Key('file-picker-cancel'),
          onPressed: () =>
              Navigator.of(context).pop(const FileSelectionResult.cancel()),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('file-picker-retry'),
          onPressed: () {
            setState(() => _deselected.clear());
            ref.invalidate(torrentFilesProvider(widget.torrentId));
          },
          child: const Text('Try again'),
        ),
      ],
    );
  }

  Widget _buildPicker(BuildContext context, List<TorrentFile> files) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;
    final allIndexes = <int>{for (final file in files) file.index};
    final selected = allIndexes.difference(_deselected);
    final selectedBytes = files
        .where((file) => selected.contains(file.index))
        .fold<int>(0, (sum, file) => sum + file.size);
    final noneSelected = selected.isEmpty;

    return GlassDialog(
      key: const Key('file-picker-dialog'),
      title: const Text('Choose files to download'),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${selected.length} of ${files.length} files · '
                    '${formatBytes(selectedBytes)} selected',
                    key: const Key('file-picker-summary'),
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontFeatures: AppTypography.tabularFigures,
                    ),
                  ),
                ),
                TextButton(
                  key: const Key('file-picker-select-all'),
                  onPressed: _deselected.isEmpty
                      ? null
                      : () => setState(_deselected.clear),
                  child: const Text('Select all'),
                ),
                TextButton(
                  key: const Key('file-picker-select-none'),
                  onPressed: noneSelected
                      ? null
                      : () => setState(
                          () => _deselected
                            ..clear()
                            ..addAll(allIndexes),
                        ),
                  child: const Text('Select none'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: files.length,
                itemBuilder: (context, index) {
                  final file = files[index];
                  return _FileOption(
                    key: ValueKey<String>('file-option-${file.index}'),
                    file: file,
                    selected: selected.contains(file.index),
                    onChanged: (value) => _toggle(file.index, value),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          key: const Key('file-picker-cancel'),
          onPressed: () =>
              Navigator.of(context).pop(const FileSelectionResult.cancel()),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('file-picker-confirm'),
          onPressed: noneSelected
              ? null
              : () =>
                    Navigator.of(context)
                        .pop(FileSelectionResult.confirmed(selected)),
          child: const Text('Download selected'),
        ),
      ],
    );
  }
}

class _FileOption extends StatelessWidget {
  const _FileOption({
    super.key,
    required this.file,
    required this.selected,
    required this.onChanged,
  });

  final TorrentFile file;
  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;
    final name = file.name.trim().isEmpty
        ? (file.path.trim().isEmpty ? 'File ${file.index + 1}' : file.path)
        : file.name;
    final showPath = file.path.trim().isNotEmpty && file.path.trim() != name;
    return CheckboxListTile(
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      value: selected,
      onChanged: (value) => onChanged(value ?? false),
      title: Text(
        name,
        style: textTheme.bodyMedium,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: showPath
          ? Text(
              file.path,
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : null,
      secondary: Text(
        formatBytes(file.size),
        style: textTheme.bodySmall?.copyWith(
          color: colors.onSurfaceVariant,
          fontFeatures: AppTypography.tabularFigures,
        ),
      ),
    );
  }
}
