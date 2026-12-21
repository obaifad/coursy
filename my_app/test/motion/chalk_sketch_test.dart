import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/widgets/design_system.dart';
import 'package:my_app/widgets/motion/chalk_sketch.dart';

/// «رسم بالطبشورة»: الشاشات الفاضية الكاملة ترسم رسمتها مرة واحدة، والصغيرة داخل الأقسام تبقى ثابتة.
void main() {
  Widget app(Widget child, {bool reduceMotion = false}) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(size: const Size(360, 760), disableAnimations: reduceMotion),
      child: Scaffold(body: child),
    ),
  );

  Animation<double> sketch(WidgetTester tester) =>
      tester
              .widget<AnimatedBuilder>(
                find.descendant(of: find.byType(ChalkSketch), matching: find.byType(AnimatedBuilder)).first,
              )
              .listenable
          as Animation<double>;

  for (final icon in [Icons.favorite_border_rounded, Icons.search_off_rounded, Icons.menu_book_outlined]) {
    testWidgets('a full empty state draws once ($icon)', (tester) async {
      await tester.pumpWidget(app(AppEmptyState(message: 'فاضي', subtitle: 'شرح', icon: icon)));
      expect(find.byType(ChalkSketch), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 700));
      expect(sketch(tester).status, AnimationStatus.forward);
      await tester.pump(ChalkSketch.duration);
      expect(sketch(tester).status, AnimationStatus.completed);
      expect(tester.takeException(), isNull);
      // الرسالة ظاهرة من البداية: لا تنتظر الرسمة.
      expect(find.text('فاضي'), findsOneWidget);

      // إعادة البناء لا تعيد الرسم.
      await tester.pumpWidget(app(AppEmptyState(message: 'فاضي', subtitle: 'شرح', icon: icon)));
      await tester.pump();
      expect(sketch(tester).status, AnimationStatus.completed);
    });
  }

  testWidgets('the generic sketch still shows the icon', (tester) async {
    await tester.pumpWidget(app(const AppEmptyState(message: 'فاضي', icon: Icons.apartment_outlined)));
    await tester.pump(ChalkSketch.duration);
    expect(find.byIcon(Icons.apartment_outlined), findsOneWidget);
  });

  testWidgets('reduced motion shows the finished drawing at once', (tester) async {
    await tester.pumpWidget(
      app(const AppEmptyState(message: 'فاضي', icon: Icons.favorite_border_rounded), reduceMotion: true),
    );
    expect(sketch(tester).value, 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('compact empty states inside sections stay still', (tester) async {
    await tester.pumpWidget(app(AppEmptyState.inline(message: 'لا شيء')));
    expect(find.byType(ChalkSketch), findsNothing);
    expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
  });
}
