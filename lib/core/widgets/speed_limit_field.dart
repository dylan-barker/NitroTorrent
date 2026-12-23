import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// A labelled toggle plus optional numeric field for one global speed limit.
///
/// [unlimited] is true when no cap is set. The text field is only shown while
/// a limit is enabled, so form validation only runs for active limits.
class SpeedLimitField extends StatelessWidget {
  const SpeedLimitField({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.controller,
    required this.unlimited,
    required this.onUnlimitedChanged,
    this.validator,
    this.enabled = true,
    this.switchKey,
    this.fieldKey,
  });

  final String title;
  final String description;
  final IconData icon;
  final TextEditingController controller;
  final bool unlimited;
  final ValueChanged<bool> onUnlimitedChanged;
  final FormFieldValidator<String>? validator;
  final bool enabled;
  final Key? switchKey;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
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
                  Text(description, style: textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Semantics(
              label: 'Limit ${title.toLowerCase()}',
              child: Switch(
                key: switchKey,
                value: !unlimited,
                onChanged: enabled
                    ? (limited) => onUnlimitedChanged(!limited)
                    : null,
              ),
            ),
          ],
        ),
        if (!unlimited)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: TextFormField(
              key: fieldKey,
              controller: controller,
              enabled: enabled,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: validator,
              style: textTheme.bodyMedium?.copyWith(
                fontFeatures: AppTypography.tabularFigures,
              ),
              decoration: const InputDecoration(
                labelText: 'Speed limit',
                hintText: 'e.g. 10',
                suffixText: 'MB/s',
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.sm,
              left: 38 + AppSpacing.md,
            ),
            child: Text(
              'Unlimited — no cap on transfer speed.',
              style: textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}
