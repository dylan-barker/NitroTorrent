import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/format/speed_limit_format.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_logo.dart';
import '../../../../core/widgets/download_directory_editor.dart';
import '../../../../core/widgets/glass_panel.dart';
import '../../../../core/widgets/speed_limit_field.dart';
import '../../../../core/widgets/theme_mode_selector.dart';
import '../../../../data/platform/directory_service.dart';

/// Title and supporting copy shown at the top of each onboarding step.
class OnboardingStepHeader extends StatelessWidget {
  const OnboardingStepHeader({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: context.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.sm),
        Text(
          subtitle,
          style: context.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Step 1: a short introduction and value statement.
class WelcomeStep extends StatelessWidget {
  const WelcomeStep({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: SizedBox(
            width: 148,
            height: 148,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    colors.primary.withValues(alpha: 0.28),
                    colors.tertiary.withValues(alpha: 0.12),
                    colors.primary.withValues(alpha: 0),
                  ],
                  stops: const <double>[0, 0.58, 1],
                ),
              ),
              child: Center(
                child: Container(
                  width: 108,
                  height: 108,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.surfaceContainerLow.withValues(alpha: 0.55),
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.18),
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: colors.primary.withValues(alpha: 0.18),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: const AppLogo(size: 80, semanticLabel: null),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          'Welcome to NitroTorrent',
          style: textTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'A calm, focused torrent downloader for your desktop. Add a magnet '
          'link or .torrent file, follow real progress, and keep downloaded '
          'files wherever you choose.',
          style: textTheme.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xl),
        const GlassPanel(
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: <Widget>[
                _WelcomePoint(
                  icon: Icons.lock_outline_rounded,
                  title: 'Local and private',
                  message:
                      'Your torrents and files stay on this computer. No '
                      'account is needed.',
                ),
                SizedBox(height: AppSpacing.lg),
                _WelcomePoint(
                  icon: Icons.folder_outlined,
                  title: 'You stay in control',
                  message:
                      'Next, pick where downloads are saved and set optional '
                      'speed limits. You can change them later in Settings.',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _WelcomePoint extends StatelessWidget {
  const _WelcomePoint({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: colors.secondaryContainer,
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          child: Icon(icon, size: 20, color: colors.onSecondaryContainer),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(message, style: textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

/// Step 2: pick and validate the download folder.
class DownloadLocationStep extends StatelessWidget {
  const DownloadLocationStep({
    super.key,
    required this.path,
    required this.errorText,
    required this.loadingDefault,
    required this.enabled,
    required this.onPathChanged,
  });

  final String? path;
  final String? errorText;
  final bool loadingDefault;
  final bool enabled;
  final FutureOr<void> Function(String path) onPathChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const OnboardingStepHeader(
          title: 'Choose your download folder',
          subtitle:
              'New downloads are saved here unless you pick another folder '
              'for a torrent. You can change this later in Settings.',
        ),
        const SizedBox(height: AppSpacing.xl),
        GlassPanel(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(Icons.shield_outlined, size: 22, color: colors.primary),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    directoryAccessExplanation(),
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (loadingDefault)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Row(
              children: <Widget>[
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Looking for your Downloads folder…',
                    style: textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        DownloadDirectoryEditor(
          path: path,
          errorText: errorText,
          enabled: enabled,
          onPathChanged: onPathChanged,
        ),
      ],
    );
  }
}

/// Step 3: optional global download and upload limits.
class SpeedLimitsStep extends StatelessWidget {
  const SpeedLimitsStep({
    super.key,
    required this.formKey,
    required this.downloadController,
    required this.uploadController,
    required this.downloadUnlimited,
    required this.uploadUnlimited,
    required this.onDownloadUnlimitedChanged,
    required this.onUploadUnlimitedChanged,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController downloadController;
  final TextEditingController uploadController;
  final bool downloadUnlimited;
  final bool uploadUnlimited;
  final ValueChanged<bool> onDownloadUnlimitedChanged;
  final ValueChanged<bool> onUploadUnlimitedChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const OnboardingStepHeader(
          title: 'Set speed limits',
          subtitle:
              'Optional caps for all torrent transfers. Leave both unlimited '
              'if you don’t need a limit; you can change these later in '
              'Settings.',
        ),
        const SizedBox(height: AppSpacing.xl),
        Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SpeedLimitField(
                title: 'Download limit',
                description: 'Maximum combined download speed.',
                icon: Icons.download_rounded,
                controller: downloadController,
                unlimited: downloadUnlimited,
                onUnlimitedChanged: onDownloadUnlimitedChanged,
                validator: (value) => validateSpeedLimitInput(
                  value,
                  unlimited: downloadUnlimited,
                ),
                switchKey: const Key('onboarding-download-limit-switch'),
                fieldKey: const Key('onboarding-download-limit-field'),
              ),
              const SizedBox(height: AppSpacing.xl),
              SpeedLimitField(
                title: 'Upload limit',
                description: 'Maximum combined upload speed.',
                icon: Icons.upload_rounded,
                controller: uploadController,
                unlimited: uploadUnlimited,
                onUnlimitedChanged: onUploadUnlimitedChanged,
                validator: (value) =>
                    validateSpeedLimitInput(value, unlimited: uploadUnlimited),
                switchKey: const Key('onboarding-upload-limit-switch'),
                fieldKey: const Key('onboarding-upload-limit-field'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Limits are entered in MB/s. Unlimited is the default.',
          style: textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// Step 4: System, Light or Dark appearance.
class AppearanceStep extends StatelessWidget {
  const AppearanceStep({
    super.key,
    required this.themeMode,
    required this.onChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onChanged;

  String _hint() {
    return switch (themeMode) {
      ThemeMode.system => 'Follows your device’s light or dark setting.',
      ThemeMode.light => 'Always uses the light theme.',
      ThemeMode.dark => 'Always uses the dark theme.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const OnboardingStepHeader(
          title: 'Choose how NitroTorrent looks',
          subtitle:
              'Match your system or pick a theme. You can change this at any '
              'time in Settings.',
        ),
        const SizedBox(height: AppSpacing.xl),
        ThemeModeSelector(selected: themeMode, onChanged: onChanged),
        const SizedBox(height: AppSpacing.md),
        Text(
          _hint(),
          style: context.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Step 5: concise summary before finishing.
class ReviewStep extends StatelessWidget {
  const ReviewStep({
    super.key,
    required this.downloadDirectory,
    required this.downloadLimitLabel,
    required this.uploadLimitLabel,
    required this.themeMode,
  });

  final String? downloadDirectory;
  final String downloadLimitLabel;
  final String uploadLimitLabel;
  final ThemeMode themeMode;

  String get _themeLabel {
    return switch (themeMode) {
      ThemeMode.system => 'System',
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const OnboardingStepHeader(
          title: 'Review your setup',
          subtitle:
              'Check these choices before you finish. You can change all of '
              'them later in Settings.',
        ),
        const SizedBox(height: AppSpacing.xl),
        GlassPanel(
          child: Column(
            children: <Widget>[
              _ReviewRow(
                icon: Icons.folder_outlined,
                label: 'Download folder',
                value: downloadDirectory ?? 'Not chosen',
              ),
              const Divider(indent: AppSpacing.lg, endIndent: AppSpacing.lg),
              _ReviewRow(
                icon: Icons.download_rounded,
                label: 'Download limit',
                value: downloadLimitLabel,
              ),
              const Divider(indent: AppSpacing.lg, endIndent: AppSpacing.lg),
              _ReviewRow(
                icon: Icons.upload_rounded,
                label: 'Upload limit',
                value: uploadLimitLabel,
              ),
              const Divider(indent: AppSpacing.lg, endIndent: AppSpacing.lg),
              _ReviewRow(
                icon: Icons.brightness_6_outlined,
                label: 'Appearance',
                value: _themeLabel,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Finishing only saves your setup. NitroTorrent will not start any '
          'downloads or change existing files.',
          style: textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colors.secondaryContainer,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: Icon(icon, size: 20, color: colors.onSecondaryContainer),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
