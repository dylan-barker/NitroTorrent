import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/glass_panel.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../../../../data/platform/torrent_file_picker.dart';
import '../../../../data/torrent_engine/torrent_input.dart';
import '../add_torrent_flow.dart';

enum _AddMode { magnet, file }

/// Opens the add-torrent sheet. Resolves to true when a torrent was added.
Future<bool?> showAddTorrentSheet(BuildContext context) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    showDragHandle: false,
    constraints: const BoxConstraints(maxWidth: 680),
    builder: (context) => const AddTorrentSheet(),
  );
}

/// Modal form for adding a magnet link or a `.torrent` file.
class AddTorrentSheet extends ConsumerStatefulWidget {
  const AddTorrentSheet({super.key});

  @override
  ConsumerState<AddTorrentSheet> createState() => _AddTorrentSheetState();
}

class _AddTorrentSheetState extends ConsumerState<AddTorrentSheet> {
  final TextEditingController _magnetController = TextEditingController();
  _AddMode _mode = _AddMode.magnet;
  String? _filePath;
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _magnetController.dispose();
    super.dispose();
  }

  void _selectMode(_AddMode mode) {
    if (_submitting || mode == _mode) return;
    setState(() {
      _mode = mode;
      _error = null;
    });
  }

  Future<void> _pasteMagnet() async {
    if (_submitting) return;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted) return;
      final text = data?.text?.trim();
      if (text == null || text.isEmpty) {
        setState(() => _error = 'The clipboard doesn’t contain text to paste.');
        return;
      }
      _magnetController.text = text;
      _magnetController.selection = TextSelection.collapsed(
        offset: text.length,
      );
      setState(() => _error = null);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not read the clipboard. Paste manually.');
    }
  }

  Future<void> _chooseFile() async {
    if (_submitting) return;
    try {
      final path = await ref.read(torrentFilePickerProvider).pickTorrentFile();
      if (!mounted) return;
      if (path == null) return;
      setState(() {
        _filePath = path;
        _error = torrentFileValidationError(path);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not open the file picker. Try again.');
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final validation = _mode == _AddMode.magnet
        ? magnetLinkValidationError(_magnetController.text)
        : torrentFileValidationError(_filePath);
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    final bool added;
    if (_mode == _AddMode.magnet) {
      added = await addMagnetWithFilePicker(
        context,
        ref,
        _magnetController.text,
      );
    } else {
      added = await addTorrentFileWithFilePicker(
        context,
        ref,
        _filePath!.trim(),
      );
    }
    if (!mounted) return;
    if (added) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxSheetHeight =
        MediaQuery.sizeOf(context).height - bottomInset - AppSpacing.xl * 2;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md + bottomInset,
      ),
      child: SizedBox(
        width: double.infinity,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxSheetHeight),
          child: GlassPanel(
            borderRadius: BorderRadius.circular(28),
            blurSigma: 24,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final availableHeight = constraints.hasBoundedHeight
                    ? constraints.maxHeight
                    : MediaQuery.sizeOf(context).height -
                          bottomInset -
                          AppSpacing.xl * 2;
                final listMaxHeight = (availableHeight - 24).clamp(
                  0.0,
                  double.infinity,
                );
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.onSurfaceVariant.withValues(
                            alpha: 0.45,
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: 560,
                          maxHeight: listMaxHeight,
                        ),
                        child: ListView(
                          primary: false,
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.xl,
                            AppSpacing.sm,
                            AppSpacing.xl,
                            AppSpacing.xl,
                          ),
                          children: <Widget>[
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Semantics(
                                  header: true,
                                  child: Text(
                                    'Add torrent',
                                    style: textTheme.headlineSmall,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  'Paste a magnet link or choose a .torrent file. Files are '
                                  'saved in your download folder.',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.lg),
                                SegmentedButton<_AddMode>(
                                  segments: const <ButtonSegment<_AddMode>>[
                                    ButtonSegment<_AddMode>(
                                      value: _AddMode.magnet,
                                      icon: Icon(Icons.link_rounded),
                                      label: Text('Magnet link'),
                                    ),
                                    ButtonSegment<_AddMode>(
                                      value: _AddMode.file,
                                      icon: Icon(Icons.description_outlined),
                                      label: Text('.torrent file'),
                                    ),
                                  ],
                                  selected: <_AddMode>{_mode},
                                  onSelectionChanged: _submitting
                                      ? null
                                      : (selection) =>
                                            _selectMode(selection.first),
                                ),
                                const SizedBox(height: AppSpacing.lg),
                                if (_mode == _AddMode.magnet)
                                  _buildMagnetInput(context)
                                else
                                  _buildFileInput(context),
                                if (_error != null) ...<Widget>[
                                  const SizedBox(height: AppSpacing.md),
                                  Semantics(
                                    liveRegion: true,
                                    child: Row(
                                      key: const Key('add-torrent-error'),
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Icon(
                                          Icons.error_outline_rounded,
                                          size: 18,
                                          color: colors.error,
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Expanded(
                                          child: Text(
                                            _error!,
                                            style: textTheme.bodySmall
                                                ?.copyWith(color: colors.error),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: AppSpacing.xl),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: SecondaryButton(
                                        key: const Key('add-torrent-cancel'),
                                        label: 'Cancel',
                                        onPressed: _submitting
                                            ? null
                                            : () =>
                                                  Navigator.of(context)
                                                      .pop(false),
                                        expand: true,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.md),
                                    Expanded(
                                      child: PrimaryButton(
                                        key: const Key('add-torrent-submit'),
                                        label: 'Add torrent',
                                        icon: Icons.add_rounded,
                                        isLoading: _submitting,
                                        onPressed: _submitting ? null : _submit,
                                        expand: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMagnetInput(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          key: const Key('add-torrent-magnet-field'),
          controller: _magnetController,
          enabled: !_submitting,
          minLines: 2,
          maxLines: 4,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'Magnet link',
            hintText: 'magnet:?xt=urn:btih:…',
            prefixIcon: Icon(Icons.link_rounded),
          ),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: AppSpacing.xs),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            key: const Key('add-torrent-paste'),
            onPressed: _submitting ? null : _pasteMagnet,
            icon: const Icon(Icons.content_paste_rounded, size: 18),
            label: const Text('Paste'),
          ),
        ),
      ],
    );
  }

  Widget _buildFileInput(BuildContext context) {
    final colors = context.colorScheme;
    final filePath = _filePath;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SecondaryButton(
          key: const Key('add-torrent-choose-file'),
          label: filePath == null
              ? 'Choose .torrent file'
              : 'Choose another file',
          icon: Icons.folder_open_rounded,
          onPressed: _submitting ? null : _chooseFile,
        ),
        if (filePath != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              Icon(
                Icons.description_outlined,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  p.basename(filePath),
                  style: context.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
