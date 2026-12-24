import 'dart:ui' as ui;

import 'package:absensi/app/navigation/main_navigation_screen.dart';
import 'package:absensi/app/navigation/widgets/global_app_bar.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

void main() {
  const user = UserModel(name: 'Pengguna', email: 'user@example.test');

  for (final role in ['hr', 'employee']) {
    testWidgets('$role tabs show notifications and account in navigation', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MainNavigationScreen(
            user: user,
            tenant: TenantModel(id: '1', name: 'Perusahaan', role: role),
          ),
        ),
      );

      final count = role == 'hr' ? 5 : 3;
      for (var index = 0; index < count; index++) {
        await tester.tap(find.byType(NavigationDestination).at(index));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Notifikasi'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(GlobalAppBar),
            matching: find.byIcon(AppIcons.personRounded),
          ),
          findsNothing,
        );
        expect(find.byType(NavigationDestination), findsNWidgets(count));
      }
    });

    testWidgets('$role can open and dismiss the notification dropdown', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: MainNavigationScreen(
            user: user,
            tenant: TenantModel(id: '1', name: 'Perusahaan', role: role),
          ),
        ),
      );

      await tester.tap(find.byTooltip('Notifikasi'));
      await tester.pumpAndSettle();
      final message = find.text('Notifikasi belum terhubung');
      expect(message, findsOneWidget);
      final menu = find.byKey(const ValueKey('notification-dropdown'));
      final scrollable = find.ancestor(
        of: menu,
        matching: find.byType(Scrollable),
      );
      final rect = tester.getRect(scrollable.first);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(320));
      expect(
        rect.top,
        greaterThanOrEqualTo(
          tester.getBottomLeft(find.byTooltip('Notifikasi')).dy,
        ),
      );
      expect(rect.bottom, lessThanOrEqualTo(480));

      final tip = find.descendant(
        of: find.byKey(const ValueKey('notification-bubble-tip')),
        matching: find.byType(CustomPaint),
      );
      final tipRect = tester.getRect(tip);
      final anchorCenter = tester.getCenter(find.byTooltip('Notifikasi'));
      final tipX = (anchorCenter.dx - tipRect.left).round();
      final painter = tester.widget<CustomPaint>(tip).painter!;
      final recorder = ui.PictureRecorder();
      painter.paint(ui.Canvas(recorder), tipRect.size);
      final pixels = await tester.runAsync(() async {
        final image = await recorder.endRecording().toImage(
          tipRect.width.ceil(),
          tipRect.height.ceil(),
        );
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        image.dispose();
        return bytes!;
      });
      final stride = tipRect.width.ceil() * 4;
      expect(pixels!.getUint8(5 * stride + tipX * 4 + 3), greaterThan(200));
      expect(pixels.getUint8(5 * stride + (tipX - 18) * 4 + 3), 0);

      await tester.ensureVisible(message);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 350));
      await tester.pumpAndSettle();
      expect(message, findsNothing);

      await tester.tap(find.byTooltip('Notifikasi'));
      await tester.pumpAndSettle();
      expect(message, findsOneWidget);
      await tester.tap(find.byTooltip('Notifikasi'));
      await tester.pumpAndSettle();
      expect(message, findsNothing);
    });
  }
}
