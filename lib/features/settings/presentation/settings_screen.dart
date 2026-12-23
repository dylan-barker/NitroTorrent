import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_preferences_controller.dart';
import '../../../app/directory_guard.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/download_directory_editor.dart';
import '../../../core/widgets/settings_section.dart';
import '../../../core/widgets/theme_mode_selector.dart';
import 'widgets/engine_diagnostics.dart';
import 'widgets/speed_limits_editor.dart';

/// Settings destination: downloads, speed limits, appearance and engine
/// diagnostics. Every choice can be changed after onboarding.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(appPreferencesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxWidth < AppBreakpoints.compact;
            final horizontalPadding = isCompact ? AppSpacing.lg : AppSpacing.xl;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.contentMaxWidth,
                ),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    AppSpacing.lg,
                    horizontalPadding,
                    AppSpacing.xxl,
                  ),
                  children: <Widget>[
                    SettingsSection(
                      title: 'Downloads',
                      description:
                          'Where new downloads are saved. NitroTorrent checks '
                          'the folder can be written to before saving it. '
                          'Torrents already in the list keep the folder they '
                          'started in.',
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: DownloadDirectoryEditor(
                            path: preferences.downloadDirectory,
                            onPathChanged: (path) async {
                              await ref
                                  .read(appPreferencesProvider.notifier)
                                  .setDownloadDirectory(path);
                              ref
                                  .read(directoryGuardProvider.notifier)
                                  .confirmUsable(path);
                              if (!context.mounted) return;
                              final messenger = ScaffoldMessenger.maybeOf(
                                context,
                              );
                              messenger
                                ?..hideCurrentSnackBar()
                                ..showSnackBar(
                                  const SnackBar(
                                    content: Text('Download folder saved.'),
                                  ),
                                );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const SettingsSection(
                      title: 'Speed limits',
                      description:
                          'Optional global caps for downloads and uploads. '
                          'Saved limits apply to the running engine.',
                      children: <Widget>[SpeedLimitsEditor()],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    SettingsSection(
                      title: 'Appearance',
                      description: 'Choose a theme or match your device.',
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: ThemeModeSelector(
                            selected: preferences.themeMode,
                            onChanged: (mode) {
                              ref
                                  .read(appPreferencesProvider.notifier)
                                  .setThemeMode(mode);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const SettingsSection(
                      title: 'Engine',
                      description:
                          'Engine initialization, supported settings and '
                          'platform limitations.',
                      children: <Widget>[EngineDiagnostics()],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
