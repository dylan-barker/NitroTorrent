import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/core/theme/app_theme.dart';
import 'package:nitro_torrent/core/widgets/app_toast.dart';

void main() {
  testWidgets('toast hugs content bottom-right, replaces and dismisses', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    late BuildContext context;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (builderContext) {
              context = builderContext;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );

    showAppToast(context, 'Saved');
    await tester.pump();
    await tester.pumpAndSettle();

    final toast = find.byKey(const Key('app-toast'));
    expect(toast, findsOneWidget);
    final rect = tester.getRect(toast);
    expect(rect.width, lessThanOrEqualTo(380));
    expect(rect.right, closeTo(1000 - 16, 0.5));
    expect(rect.bottom, closeTo(700 - 16, 0.5));

    showAppToast(context, 'Something failed', kind: AppToastKind.error);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsNothing);
    expect(find.text('Something failed'), findsOneWidget);

    await tester.tap(find.byTooltip('Dismiss'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('app-toast')), findsNothing);
  });
}
