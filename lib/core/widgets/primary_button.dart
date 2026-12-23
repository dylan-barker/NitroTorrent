import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Primary filled action button with an optional leading icon and loading state.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final Widget button;
    if (isLoading) {
      button = FilledButton(
        onPressed: null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: context.colorScheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(label),
          ],
        ),
      );
    } else if (icon != null) {
      button = FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        label: Text(label),
      );
    } else {
      button = FilledButton(onPressed: onPressed, child: Text(label));
    }

    if (!expand) return button;
    return SizedBox(width: double.infinity, child: button);
  }
}
