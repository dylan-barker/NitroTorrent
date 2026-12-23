import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_preferences_controller.dart';
import '../../../../app/engine_settings_controller.dart';
import '../../../../core/format/speed_limit_format.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/speed_limit_field.dart';

/// Settings form for global speed limits. Uses an explicit Save action so
/// both fields are validated and stored together.
class SpeedLimitsEditor extends ConsumerStatefulWidget {
  const SpeedLimitsEditor({super.key});

  @override
  ConsumerState<SpeedLimitsEditor> createState() => _SpeedLimitsEditorState();
}

class _SpeedLimitsEditorState extends ConsumerState<SpeedLimitsEditor> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _downloadController = TextEditingController();
  final TextEditingController _uploadController = TextEditingController();

  late bool _downloadUnlimited;
  late bool _uploadUnlimited;
  late int _savedDownloadBps;
  late int _savedUploadBps;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final preferences = ref.read(appPreferencesProvider);
    _savedDownloadBps = preferences.downloadLimitBps;
    _savedUploadBps = preferences.uploadLimitBps;
    _downloadUnlimited = _savedDownloadBps <= 0;
    _uploadUnlimited = _savedUploadBps <= 0;
    if (!_downloadUnlimited) {
      _downloadController.text = formatSpeedLimitMb(_savedDownloadBps);
    }
    if (!_uploadUnlimited) {
      _uploadController.text = formatSpeedLimitMb(_savedUploadBps);
    }
  }

  @override
  void dispose() {
    _downloadController.dispose();
    _uploadController.dispose();
    super.dispose();
  }

  int? _draftBps(TextEditingController controller, bool unlimited) {
    if (unlimited) return 0;
    final mb = parseSpeedLimitMb(controller.text);
    if (mb == null) return null;
    return speedLimitMbToBytes(mb);
  }

  bool get _hasChanges {
    return _draftBps(_downloadController, _downloadUnlimited) !=
            _savedDownloadBps ||
        _draftBps(_uploadController, _uploadUnlimited) != _savedUploadBps;
  }

  void _setDownloadUnlimited(bool unlimited) {
    setState(() {
      _downloadUnlimited = unlimited;
      if (!unlimited && _downloadController.text.trim().isEmpty) {
        _downloadController.text = '10';
      }
    });
  }

  void _setUploadUnlimited(bool unlimited) {
    setState(() {
      _uploadUnlimited = unlimited;
      if (!unlimited && _uploadController.text.trim().isEmpty) {
        _uploadController.text = '10';
      }
    });
  }

  Future<void> _save() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    final download = _downloadUnlimited
        ? 0
        : speedLimitMbToBytes(parseSpeedLimitMb(_downloadController.text)!);
    final upload = _uploadUnlimited
        ? 0
        : speedLimitMbToBytes(parseSpeedLimitMb(_uploadController.text)!);

    setState(() => _saving = true);
    try {
      await ref
          .read(engineSettingsControllerProvider)
          .applySpeedLimits(downloadLimitBps: download, uploadLimitBps: upload);
      await ref
          .read(appPreferencesProvider.notifier)
          .setSpeedLimits(downloadLimitBps: download, uploadLimitBps: upload);
      if (!mounted) return;
      setState(() {
        _savedDownloadBps = download;
        _savedUploadBps = upload;
        if (!_downloadUnlimited) {
          _downloadController.text = formatSpeedLimitMb(download);
        }
        if (!_uploadUnlimited) {
          _uploadController.text = formatSpeedLimitMb(upload);
        }
        _saving = false;
      });
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Speed limits saved.')));
    } catch (error) {
      debugPrint('[NitroTorrent] Saving speed limits failed: $error');
      if (!mounted) return;
      setState(() => _saving = false);
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Couldn’t save speed limits. Try again.'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSave = _hasChanges && !_saving;

    return Form(
      key: _formKey,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SpeedLimitField(
              title: 'Download limit',
              description: 'Maximum combined download speed.',
              icon: Icons.download_rounded,
              controller: _downloadController,
              unlimited: _downloadUnlimited,
              onUnlimitedChanged: _setDownloadUnlimited,
              validator: (value) =>
                  validateSpeedLimitInput(value, unlimited: _downloadUnlimited),
              enabled: !_saving,
              switchKey: const Key('settings-download-limit-switch'),
              fieldKey: const Key('settings-download-limit-field'),
            ),
            const SizedBox(height: AppSpacing.lg),
            SpeedLimitField(
              title: 'Upload limit',
              description: 'Maximum combined upload speed.',
              icon: Icons.upload_rounded,
              controller: _uploadController,
              unlimited: _uploadUnlimited,
              onUnlimitedChanged: _setUploadUnlimited,
              validator: (value) =>
                  validateSpeedLimitInput(value, unlimited: _uploadUnlimited),
              enabled: !_saving,
              switchKey: const Key('settings-upload-limit-switch'),
              fieldKey: const Key('settings-upload-limit-field'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Limits are entered in MB/s. Unlimited is the default. Changes '
              'apply to the running engine immediately.',
              style: context.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            Align(
              alignment: Alignment.centerRight,
              child: PrimaryButton(
                key: const Key('settings-save-limits'),
                label: 'Save limits',
                icon: Icons.check_rounded,
                isLoading: _saving,
                onPressed: canSave ? _save : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
