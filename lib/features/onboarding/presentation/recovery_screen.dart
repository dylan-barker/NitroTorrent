import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_preferences_controller.dart';
import '../../../app/directory_guard.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/download_directory_editor.dart';
import '../../../core/widgets/glass_panel.dart';
import '../../../core/widgets/secondary_button.dart';

/// Shown at startup when the previously saved download folder is missing or
/// cannot be written to. Never changes the saved folder on its own; the user
/// must choose a replacement.
class RecoveryScreen extends ConsumerStatefulWidget {
  const RecoveryScreen({super.key});

  @override
  ConsumerState<RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends ConsumerState<RecoveryScreen> {
  bool _checking = false;

  Future<void> _chooseReplacement(String path) async {
    final controller = ref.read(appPreferencesProvider.notifier);
    await controller.setDownloadDirectory(path);
    ref.read(directoryGuardProvider.notifier).confirmUsable(path);
  }

  Future<void> _recheck() async {
    if (_checking) return;
    setState(() => _checking = true);
    await ref.read(directoryGuardProvider.notifier).recheck();
    if (!mounted) return;
    setState(() => _checking = false);

    final state = ref.read(directoryGuardProvider).value;
    if (state is DirectoryUsable) {
      // The router will move on to the main app.
      return;
    }
    showAppToast(
      context,
      'That folder is still unavailable. Choose another folder.',
      kind: AppToastKind.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;
    final guard = ref.watch(directoryGuardProvider);
    final state = guard.value;
    final unusable = state is DirectoryUnusable ? state : null;
    final savedPath = unusable?.path;
    final message =
        unusable?.validation.message ??
        'That folder isn’t available right now. Check the drive or choose '
            'another folder.';

    return Scaffold(
      key: const Key('recovery-screen'),
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const AppLogo(size: 36, semanticLabel: null),
                      const SizedBox(width: AppSpacing.sm),
                      Text('NitroTorrent', style: textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: colors.errorContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.folder_off_outlined,
                        size: 36,
                        color: colors.onErrorContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Download folder unavailable',
                    style: textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Your saved download folder can’t be used right now, so '
                    'NitroTorrent paused instead of picking a different '
                    'folder for you. Choose another folder to continue.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  GlassPanel(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: Icon(
                              Icons.error_outline_rounded,
                              size: 20,
                              color: colors.error,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  message,
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurface,
                                  ),
                                ),
                                if (savedPath != null &&
                                    savedPath.trim().isNotEmpty) ...<Widget>[
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    'Saved folder',
                                    style: textTheme.labelMedium?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    savedPath,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  DownloadDirectoryEditor(
                    path: savedPath,
                    enabled: !_checking,
                    onPathChanged: _chooseReplacement,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SecondaryButton(
                      key: const Key('recovery-recheck'),
                      label: _checking
                          ? 'Checking…'
                          : 'Check the saved folder again',
                      icon: Icons.refresh_rounded,
                      isLoading: _checking,
                      onPressed: _checking ? null : _recheck,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
