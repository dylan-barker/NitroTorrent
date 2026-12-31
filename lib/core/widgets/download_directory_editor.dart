import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/platform/directory_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'secondary_button.dart';

/// Shows the currently saved download folder with a button to choose a new
/// one. Picked folders are validated before [onPathChanged] is called.
class DownloadDirectoryEditor extends ConsumerStatefulWidget {
  const DownloadDirectoryEditor({
    super.key,
    required this.path,
    required this.onPathChanged,
    this.enabled = true,
    this.errorText,
  });

  final String? path;

  /// Called with a folder that exists and is writable. May return a future;
  /// errors are surfaced inline by the editor.
  final FutureOr<void> Function(String path) onPathChanged;

  final bool enabled;

  /// An external error to show, such as a failed validation on Continue.
  final String? errorText;

  @override
  ConsumerState<DownloadDirectoryEditor> createState() =>
      _DownloadDirectoryEditorState();
}

class _DownloadDirectoryEditorState
    extends ConsumerState<DownloadDirectoryEditor> {
  bool _busy = false;
  String? _error;

  Future<void> _chooseFolder() async {
    if (_busy || !widget.enabled) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    final service = ref.read(directoryServiceProvider);
    try {
      final String? picked;
      try {
        picked = await service.pickDirectory(initialDirectory: widget.path);
      } catch (error) {
        debugPrint('[NitroTorrent] Folder picker failed: $error');
        if (!mounted) return;
        setState(() {
          _error = 'NitroTorrent couldn’t open the folder picker. Try again.';
        });
        return;
      }
      if (!mounted) return;
      if (picked == null) return;
      final String chosenPath = picked;

      final DirectoryValidation validation;
      try {
        validation = await service.validate(chosenPath);
      } catch (error) {
        debugPrint('[NitroTorrent] Folder validation failed: $error');
        if (!mounted) return;
        setState(() {
          _error =
              'NitroTorrent couldn’t check that folder. Try again or choose '
              'another folder.';
        });
        return;
      }
      if (!mounted) return;
      if (!validation.isValid) {
        setState(() {
          _error =
              validation.message ??
              'That folder can’t be used. Choose another folder.';
        });
        return;
      }

      try {
        await Future<void>.sync(() => widget.onPathChanged(chosenPath));
      } catch (error) {
        debugPrint('[NitroTorrent] Saving download folder failed: $error');
        if (!mounted) return;
        setState(() {
          _error = 'NitroTorrent couldn’t save that folder. Try again.';
        });
        return;
      }
      if (!mounted) return;
      setState(() => _error = null);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;
    final path = widget.path;
    final hasPath = path != null && path.trim().isNotEmpty;
    final error = _error ?? widget.errorText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: colors.surfaceContainer.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.folder_outlined,
                  size: 22,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      hasPath ? 'Selected folder' : 'No folder selected',
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasPath ? path : 'Choose a folder for your downloads.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: hasPath
                            ? colors.onSurface
                            : colors.onSurfaceVariant,
                        fontWeight: hasPath ? FontWeight.w500 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (error != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            liveRegion: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.error_outline_rounded,
                    size: 18,
                    color: colors.error,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    error,
                    style: textTheme.bodySmall?.copyWith(color: colors.error),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Align(
          alignment: Alignment.centerLeft,
          child: SecondaryButton(
            key: const Key('download-directory-choose'),
            label: _busy
                ? 'Checking folder…'
                : hasPath
                ? 'Change folder'
                : 'Choose folder',
            icon: Icons.folder_open_rounded,
            isLoading: _busy,
            onPressed: widget.enabled && !_busy ? _chooseFolder : null,
          ),
        ),
      ],
    );
  }
}
