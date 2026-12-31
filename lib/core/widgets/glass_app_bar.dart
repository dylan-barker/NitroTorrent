import 'package:flutter/material.dart';

import '../theme/app_glass.dart';
import 'glass_panel.dart';

/// App bar with a frosted chrome strip and a transparent toolbar.
class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GlassAppBar({
    super.key,
    required this.title,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
  });

  final Widget title;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final tokens = AppGlassTokens.of(context);
    return AppBar(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: automaticallyImplyLeading,
      leading: leading,
      title: title,
      actions: actions,
      flexibleSpace: GlassPanel(
        chrome: true,
        borderRadius: BorderRadius.zero,
        blurSigma: 24,
        showShadow: false,
        border: Border(bottom: BorderSide(color: tokens.chromeBorder)),
        child: const SizedBox.expand(),
      ),
    );
  }
}
