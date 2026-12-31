import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_glass.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_logo.dart';
import '../../../../core/widgets/glass_panel.dart';

/// Desktop navigation sidebar with large, keyboard-accessible destination
/// buttons. It is used at medium and wide window sizes.
class AppSidebar extends StatelessWidget {
  const AppSidebar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.expanded,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final tokens = AppGlassTokens.of(context);
    final destinations =
        <
          ({String keyName, IconData icon, IconData selectedIcon, String label})
        >[
          (
            keyName: 'sidebar-nav-downloads',
            icon: Icons.download_outlined,
            selectedIcon: Icons.download_rounded,
            label: 'Downloads',
          ),
          (
            keyName: 'sidebar-nav-settings',
            icon: Icons.settings_outlined,
            selectedIcon: Icons.settings_rounded,
            label: 'Settings',
          ),
        ];

    return SizedBox(
      width: expanded ? 248 : 96,
      child: GlassPanel(
        key: const Key('app-sidebar'),
        chrome: true,
        borderRadius: BorderRadius.zero,
        blurSigma: 20,
        showShadow: false,
        border: Border(right: BorderSide(color: tokens.chromeBorder)),
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: expanded
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.center,
            children: <Widget>[
              Padding(
                padding: EdgeInsets.fromLTRB(
                  expanded ? AppSpacing.xl : 0,
                  expanded ? AppSpacing.xl : AppSpacing.lg,
                  expanded ? AppSpacing.lg : 0,
                  expanded ? AppSpacing.xl : AppSpacing.lg,
                ),
                child: _BrandMark(showWordmark: expanded),
              ),
              for (var index = 0; index < destinations.length; index++)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    expanded ? AppSpacing.md : AppSpacing.sm,
                    0,
                    expanded ? AppSpacing.md : AppSpacing.sm,
                    AppSpacing.sm,
                  ),
                  child: _SidebarButton(
                    key: Key(destinations[index].keyName),
                    selected: selectedIndex == index,
                    expanded: expanded,
                    icon: destinations[index].icon,
                    selectedIcon: destinations[index].selectedIcon,
                    label: destinations[index].label,
                    onTap: () => onDestinationSelected(index),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarButton extends StatelessWidget {
  const _SidebarButton({
    super.key,
    required this.selected,
    required this.expanded,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final bool expanded;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;
    final foreground = selected
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;
    final radius = BorderRadius.circular(16);
    final iconWidget = Icon(
      selected ? selectedIcon : icon,
      size: 25,
      color: foreground,
    );
    final labelWidget = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: expanded
          ? (selected ? textTheme.titleSmall : textTheme.bodyLarge)?.copyWith(
              color: foreground,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            )
          : textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
            ),
    );
    final content = expanded
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Row(
              children: <Widget>[
                iconWidget,
                const SizedBox(width: AppSpacing.md),
                Expanded(child: labelWidget),
              ],
            ),
          )
        : Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              iconWidget,
              const SizedBox(height: AppSpacing.xs),
              labelWidget,
            ],
          );

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: selected
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      colors.primaryContainer,
                      Color.alphaBlend(
                        colors.primary.withValues(alpha: 0.18),
                        colors.primaryContainer,
                      ),
                    ],
                  )
                : null,
            border: selected
                ? Border.all(color: colors.primary.withValues(alpha: 0.28))
                : null,
            boxShadow: selected
                ? <BoxShadow>[
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.16),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            hoverColor: selected
                ? null
                : colors.primary.withValues(alpha: 0.06),
            child: SizedBox(
              height: expanded ? 64 : 72,
              width: double.infinity,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.showWordmark});

  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final logo = AppLogo(
      size: 34,
      semanticLabel: showWordmark ? null : 'NitroTorrent',
    );
    final badge = Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(17),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            colors.primary.withValues(alpha: 0.22),
            colors.tertiary.withValues(alpha: 0.12),
          ],
        ),
        border: Border.all(color: colors.primary.withValues(alpha: 0.26)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: colors.primary.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: logo,
    );

    if (showWordmark) {
      return Row(
        children: <Widget>[
          badge,
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              'NitroTorrent',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
    }

    return badge;
  }
}
