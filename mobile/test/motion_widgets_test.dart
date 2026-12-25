import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/core/widgets/app_card.dart';
import 'package:absensi/core/widgets/app_loading.dart';
import 'package:absensi/core/widgets/reveal.dart';
import 'package:absensi/core/widgets/state_visuals.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  double opacity(WidgetTester tester, String text) => tester
      .widget<FadeTransition>(
        find
            .ancestor(
              of: find.text(text),
              matching: find.descendant(
                of: find.byType(Reveal),
                matching: find.byType(FadeTransition),
              ),
            )
            .first,
      )
      .opacity
      .value;

  testWidgets('content enters in order and then rests', (tester) async {
    await tester.pumpWidget(
      _app(Column(children: revealAll(const [Text('satu'), Text('dua')]))),
    );
    expect(opacity(tester, 'satu'), 0);
    await tester.pump(const Duration(milliseconds: 150));
    expect(opacity(tester, 'satu'), greaterThan(opacity(tester, 'dua')));
    await tester.pumpAndSettle();
    expect(opacity(tester, 'satu'), 1);
    expect(opacity(tester, 'dua'), 1);
  });

  testWidgets('reduced motion shows final content without animation', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Column(
          children: [
            Reveal(index: 5, child: Text('isi')),
            CountUp(128),
            AppSkeleton(),
            PulseRings(size: 80, repeating: true, child: Text('lokasi')),
          ],
        ),
        reduced: true,
      ),
    );
    await tester.pump();
    expect(opacity(tester, 'isi'), 1);
    expect(find.text('128'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('count up announces and ends at the server value', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CountUp(128)));
    expect(find.bySemanticsLabel('128'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('128'), findsOneWidget);
  });

  testWidgets('pressing a card shrinks it and still taps once', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(AppCard(onTap: () => taps++, child: const Text('kartu'))),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('kartu')),
    );
    await tester.pump();
    expect(
      tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
      lessThan(1),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1);
    expect(taps, 1);
  });
}

Widget _app(Widget child, {bool reduced = false}) => MaterialApp(
  theme: AppTheme.light,
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: Scaffold(body: Center(child: child)),
  ),
);
