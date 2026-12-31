import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_preferences_controller.dart';
import '../../../app/directory_guard.dart';
import '../../../app/router.dart';
import '../../../core/format/speed_limit_format.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/secondary_button.dart';
import '../../../data/platform/directory_service.dart';
import 'widgets/onboarding_steps.dart';

/// Five-step first-run setup: welcome, download folder, speed limits,
/// appearance and review. Each step persists its choices when continued;
/// onboarding is only marked complete after Finish.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const int _stepCount = 5;

  int _step = 0;
  bool _busy = false;
  bool _loadingDefaultDirectory = false;

  String? _downloadDirectory;
  String? _directoryError;

  bool _downloadUnlimited = true;
  bool _uploadUnlimited = true;
  ThemeMode _themeMode = ThemeMode.system;

  final GlobalKey<FormState> _speedFormKey = GlobalKey<FormState>();
  final TextEditingController _downloadController = TextEditingController(
    text: '10',
  );
  final TextEditingController _uploadController = TextEditingController(
    text: '10',
  );

  @override
  void initState() {
    super.initState();
    final preferences = ref.read(appPreferencesProvider);
    _themeMode = preferences.themeMode;
    _downloadDirectory = preferences.hasDownloadDirectory
        ? preferences.downloadDirectory
        : null;
    _downloadUnlimited = preferences.downloadLimitBps <= 0;
    _uploadUnlimited = preferences.uploadLimitBps <= 0;
    if (!_downloadUnlimited) {
      _downloadController.text = formatSpeedLimitMb(
        preferences.downloadLimitBps,
      );
    }
    if (!_uploadUnlimited) {
      _uploadController.text = formatSpeedLimitMb(preferences.uploadLimitBps);
    }

    if (_downloadDirectory == null) {
      _loadingDefaultDirectory = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadDefaultDirectory());
      });
    }
  }

  @override
  void dispose() {
    _downloadController.dispose();
    _uploadController.dispose();
    super.dispose();
  }

  Future<void> _loadDefaultDirectory() async {
    final service = ref.read(directoryServiceProvider);
    String? suggested;
    try {
      suggested = await service.suggestDefaultDirectory();
      if (!mounted) return;

      // A manual choice made while the lookup was running wins.
      if (_downloadDirectory != null ||
          suggested == null ||
          suggested.trim().isEmpty) {
        if (_loadingDefaultDirectory) {
          setState(() => _loadingDefaultDirectory = false);
        }
        return;
      }

      // Show the OS default immediately. Write access is checked when the
      // user continues, so a protected default still appears as the starting
      // choice and can be reselected with the folder picker.
      setState(() {
        _loadingDefaultDirectory = false;
        _downloadDirectory = suggested;
      });
    } catch (error) {
      debugPrint('[NitroTorrent] Default folder lookup failed: $error');
      if (mounted && _loadingDefaultDirectory) {
        setState(() => _loadingDefaultDirectory = false);
      }
    }
  }

  void _onDirectoryChanged(String path) {
    if (!mounted) return;
    setState(() {
      _downloadDirectory = path;
      _directoryError = null;
      _loadingDefaultDirectory = false;
    });
  }

  void _goBack() {
    if (_busy || _step == 0) return;
    setState(() => _step -= 1);
  }

  Future<void> _handleContinue() async {
    if (_busy) return;
    if (_step == 0) {
      setState(() => _step = 1);
      return;
    }
    if (_step == 1) {
      await _completeDirectoryStep();
      return;
    }
    if (_step == 2) {
      await _completeSpeedLimitsStep();
      return;
    }
    if (_step == 3) {
      await _completeAppearanceStep();
      return;
    }
    await _finishOnboarding();
  }

  Future<void> _completeDirectoryStep() async {
    final path = _downloadDirectory;
    if (path == null || path.trim().isEmpty) {
      setState(() {
        _directoryError =
            'Choose a folder for your downloads before continuing.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _directoryError = null;
    });

    DirectoryValidation validation;
    try {
      validation = await ref.read(directoryServiceProvider).validate(path);
    } catch (error) {
      debugPrint('[NitroTorrent] Folder validation failed: $error');
      validation = const DirectoryValidation.invalid(
        DirectoryProblem.unavailable,
        'NitroTorrent couldn’t check that folder. Check the drive and try again.',
      );
    }
    if (!mounted) return;
    if (!validation.isValid) {
      setState(() {
        _busy = false;
        _directoryError =
            validation.message ??
            'That folder can’t be used. Choose another folder.';
      });
      return;
    }

    try {
      await ref
          .read(appPreferencesProvider.notifier)
          .setDownloadDirectory(path);
    } catch (error) {
      debugPrint('[NitroTorrent] Saving download folder failed: $error');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _directoryError = 'NitroTorrent couldn’t save that folder. Try again.';
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _directoryError = null;
      _step = 2;
    });
  }

  Future<void> _completeSpeedLimitsStep() async {
    final form = _speedFormKey.currentState;
    if (form == null || !form.validate()) return;

    final downloadLimitBps = _downloadUnlimited
        ? 0
        : speedLimitMbToBytes(parseSpeedLimitMb(_downloadController.text)!);
    final uploadLimitBps = _uploadUnlimited
        ? 0
        : speedLimitMbToBytes(parseSpeedLimitMb(_uploadController.text)!);

    setState(() => _busy = true);
    try {
      await ref
          .read(appPreferencesProvider.notifier)
          .setSpeedLimits(
            downloadLimitBps: downloadLimitBps,
            uploadLimitBps: uploadLimitBps,
          );
    } catch (error) {
      debugPrint('[NitroTorrent] Saving speed limits failed: $error');
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage('Couldn’t save your speed limits. Try again.');
      return;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _step = 3;
    });
  }

  Future<void> _completeAppearanceStep() async {
    setState(() => _busy = true);
    try {
      await ref.read(appPreferencesProvider.notifier).setThemeMode(_themeMode);
    } catch (error) {
      debugPrint('[NitroTorrent] Saving appearance failed: $error');
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage('Couldn’t save your appearance choice. Try again.');
      return;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _step = 4;
    });
  }

  Future<void> _finishOnboarding() async {
    final path = _downloadDirectory;
    if (path == null || path.trim().isEmpty) {
      setState(() {
        _step = 1;
        _directoryError =
            'Choose a folder for your downloads before finishing.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _directoryError = null;
    });

    DirectoryValidation validation;
    try {
      validation = await ref.read(directoryServiceProvider).validate(path);
    } catch (error) {
      debugPrint('[NitroTorrent] Folder validation failed: $error');
      validation = const DirectoryValidation.invalid(
        DirectoryProblem.unavailable,
        'NitroTorrent couldn’t check that folder. Check the drive and try again.',
      );
    }
    if (!mounted) return;
    if (!validation.isValid) {
      setState(() {
        _busy = false;
        _step = 1;
        _directoryError =
            validation.message ??
            'That folder can’t be used. Choose another folder.';
      });
      return;
    }

    try {
      final controller = ref.read(appPreferencesProvider.notifier);
      await controller.setDownloadDirectory(path);
      // Confirm the guard before marking onboarding complete so the router
      // moves straight to Downloads without a startup detour.
      ref.read(directoryGuardProvider.notifier).confirmUsable(path);
      await controller.completeOnboarding();
    } catch (error) {
      debugPrint('[NitroTorrent] Finishing onboarding failed: $error');
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage('Couldn’t save your setup. Try again.');
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    context.go(AppRoutes.downloads);
  }

  void _showMessage(String message) {
    showAppToast(context, message, kind: AppToastKind.error);
  }

  String _limitLabel(bool unlimited, TextEditingController controller) {
    if (unlimited) return 'Unlimited';
    final value = parseSpeedLimitMb(controller.text);
    if (value == null) return 'Custom';
    return '${formatSpeedLimitMb(speedLimitMbToBytes(value))} MB/s';
  }

  Widget _buildStep() {
    return switch (_step) {
      0 => const WelcomeStep(),
      1 => DownloadLocationStep(
        path: _downloadDirectory,
        errorText: _directoryError,
        loadingDefault: _loadingDefaultDirectory,
        enabled: !_busy,
        onPathChanged: _onDirectoryChanged,
      ),
      2 => SpeedLimitsStep(
        formKey: _speedFormKey,
        downloadController: _downloadController,
        uploadController: _uploadController,
        downloadUnlimited: _downloadUnlimited,
        uploadUnlimited: _uploadUnlimited,
        onDownloadUnlimitedChanged: (unlimited) {
          setState(() {
            _downloadUnlimited = unlimited;
            if (!unlimited && _downloadController.text.trim().isEmpty) {
              _downloadController.text = '10';
            }
          });
        },
        onUploadUnlimitedChanged: (unlimited) {
          setState(() {
            _uploadUnlimited = unlimited;
            if (!unlimited && _uploadController.text.trim().isEmpty) {
              _uploadController.text = '10';
            }
          });
        },
      ),
      3 => AppearanceStep(
        themeMode: _themeMode,
        onChanged: (mode) => setState(() => _themeMode = mode),
      ),
      4 => ReviewStep(
        downloadDirectory: _downloadDirectory,
        downloadLimitLabel: _limitLabel(
          _downloadUnlimited,
          _downloadController,
        ),
        uploadLimitLabel: _limitLabel(_uploadUnlimited, _uploadController),
        themeMode: _themeMode,
      ),
      _ => const SizedBox.shrink(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < AppBreakpoints.compact;
    final horizontalPadding = compact ? AppSpacing.lg : AppSpacing.xl;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final transitionDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final waitingForDefault =
        _step == 1 &&
        _loadingDefaultDirectory &&
        (_downloadDirectory == null || _downloadDirectory!.isEmpty);
    final canContinue = !_busy && !waitingForDefault;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: AppSpacing.lg,
              ),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const AppLogo(size: 36, semanticLabel: null),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'NitroTorrent',
                          style: textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        'Step ${_step + 1} of $_stepCount',
                        style: textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Semantics(
                    label: 'Onboarding progress',
                    value: 'Step ${_step + 1} of $_stepCount',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.control),
                      child: LinearProgressIndicator(
                        value: (_step + 1) / _stepCount,
                        minHeight: 6,
                        backgroundColor: colors.surfaceContainerHighest
                            .withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: transitionDuration,
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      layoutBuilder: (currentChild, previousChildren) {
                        return Stack(
                          alignment: Alignment.topCenter,
                          children: <Widget>[
                            ...previousChildren,
                            ?currentChild,
                          ],
                        );
                      },
                      child: KeyedSubtree(
                        key: ValueKey<int>(_step),
                        child: SizedBox(
                          width: double.infinity,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.md,
                            ),
                            child: _buildStep(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: <Widget>[
                      if (_step > 0) ...<Widget>[
                        Expanded(
                          child: SecondaryButton(
                            label: 'Back',
                            expand: true,
                            onPressed: _busy ? null : _goBack,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                      ],
                      Expanded(
                        child: PrimaryButton(
                          key: const Key('onboarding-primary'),
                          label: _step == _stepCount - 1
                              ? 'Finish'
                              : 'Continue',
                          expand: true,
                          isLoading: _busy,
                          onPressed: canContinue ? _handleContinue : null,
                        ),
                      ),
                    ],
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
