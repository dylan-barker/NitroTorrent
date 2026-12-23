import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/core/theme/app_theme.dart';
import 'package:nitro_torrent/core/widgets/empty_state.dart';
import 'package:nitro_torrent/core/widgets/primary_button.dart';
import 'package:nitro_torrent/core/widgets/secondary_button.dart';
import 'package:nitro_torrent/core/widgets/settings_section.dart';
import 'package:nitro_torrent/core/widgets/settings_tile.dart';
import 'package:nitro_torrent/core/widgets/theme_mode_selector.dart';

void main() {
  Future<void> pumpGallery(
    WidgetTester tester,
    ThemeData theme, {
    VoidCallback? onPrimary,
    VoidCallback? onTile,
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                PrimaryButton(
                  label: 'Primary',
                  icon: Icons.add_rounded,
                  onPressed: onPrimary,
                ),
                const SizedBox(height: 8),
                const PrimaryButton(
                  label: 'Loading',
                  isLoading: true,
                  onPressed: null,
                ),
                const SizedBox(height: 8),
                SecondaryButton(
                  label: 'Secondary',
                  icon: Icons.refresh_rounded,
                  onPressed: () {},
                ),
                const SizedBox(height: 16),
                SettingsSection(
                  title: 'Section',
                  description: 'Section description',
                  children: <Widget>[
                    SettingsTile(
                      title: 'Tile',
                      subtitle: 'Tile subtitle',
                      leadingIcon: Icons.info_outline_rounded,
                      onTap: onTile,
                    ),
                    const SettingsTile(
                      title: 'Toggle',
                      trailing: Switch(value: true, onChanged: null),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ThemeModeSelector(
                  selected: ThemeMode.system,
                  onChanged: (_) {},
                ),
                const SizedBox(height: 16),
                EmptyState(
                  icon: Icons.download_outlined,
                  title: 'Empty title',
                  message: 'Empty message',
                  action: PrimaryButton(
                    label: 'Empty action',
                    onPressed: () {},
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // The loading button shows an indeterminate spinner, so settle would
    // never complete; a single pump renders the gallery.
    await tester.pump();
  }

  for (final (name, theme) in <(String, ThemeData)>[
    ('light', AppTheme.light()),
    ('dark', AppTheme.dark()),
  ]) {
    testWidgets('shared components render in $name theme without overflow', (
      tester,
    ) async {
      await pumpGallery(tester, theme);

      expect(find.text('Primary'), findsOneWidget);
      expect(find.text('Loading'), findsOneWidget);
      expect(find.text('Secondary'), findsOneWidget);
      expect(find.text('Section'), findsOneWidget);
      expect(find.text('Section description'), findsOneWidget);
      expect(find.text('Tile'), findsOneWidget);
      expect(find.text('Toggle'), findsOneWidget);
      expect(find.byType(SegmentedButton<ThemeMode>), findsOneWidget);
      expect(find.text('Empty title'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('buttons and tappable tiles invoke callbacks', (tester) async {
    var primaryTaps = 0;
    var tileTaps = 0;

    await pumpGallery(
      tester,
      AppTheme.light(),
      onPrimary: () => primaryTaps++,
      onTile: () => tileTaps++,
    );

    await tester.tap(find.text('Primary'));
    await tester.tap(find.text('Tile'));
    await tester.pump();

    expect(primaryTaps, 1);
    expect(tileTaps, 1);
  });

  testWidgets('theme selector reports the chosen mode', (tester) async {
    ThemeMode? selected;
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ThemeModeSelector(
            selected: ThemeMode.system,
            onChanged: (mode) => selected = mode,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Light'));
    await tester.pump();

    expect(selected, ThemeMode.light);
  });
}
