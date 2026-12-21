import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/locale/app_translations.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/widgets/app_widgets.dart';
import 'package:my_app/widgets/motion/course_poster_hero.dart';

import '../layout/layout_harness.dart';

/// «البوستر الطاير»: نفس الدورة مرتين بالشاشة لا تكسر الانتقال، والصورة تطير بالذهاب والرجوع.
void main() {
  setUpAll(loadAuditFonts);
  setUp(() => Get.locale = const Locale('ar'));
  tearDown(() {
    CoursePosterHero.active.value = null;
    Get.reset();
  });

  final course = CourseModel.fromJson({
    'id': 7,
    'title_ar': 'التكامل والتفاضل',
    'title_en': 'Calculus',
    'image': 'courses/calc.jpg',
    'price': 120000,
  });

  Widget details() => Scaffold(
        body: SizedBox(
          height: 330,
          width: double.infinity,
          child: CoursePosterHero.destination(
            courseId: course.id,
            url: course.resolvedImageUrl,
            child: const ColoredBox(key: ValueKey('cover'), color: Colors.purple),
          ),
        ),
      );

  Future<void> pumpList(WidgetTester tester, {bool reduceMotion = false}) async {
    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('ar'),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
            child: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (var i = 0; i < 2; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: CourseListCard(
                        key: ValueKey('card$i'),
                        course: course,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => details())),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  // شكل الطيران وحده فيه تمويه (الوجهة هنا مربع ملوّن).
  bool flying(WidgetTester tester) => find.byType(ImageFiltered).evaluate().isNotEmpty;

  testWidgets('the same course twice on screen: the tapped poster flies to the course page and back', (tester) async {
    await pumpList(tester);
    // نسختان من الدورة نفسها: بطل واحد مفعّل فقط عند الضغط.
    await tester.tap(find.byKey(const ValueKey('card1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);
    final enabled = tester.widgetList<HeroMode>(find.byType(HeroMode)).where((m) => m.enabled).length;
    expect(enabled, 1);
    expect(flying(tester), isTrue);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cover')), findsOneWidget);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);
    expect(flying(tester), isTrue);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cover')), findsNothing);
  });

  testWidgets('with reduced motion no card hero is enabled', (tester) async {
    await pumpList(tester, reduceMotion: true);
    await tester.tap(find.byKey(const ValueKey('card0')));
    await tester.pump();
    expect(CoursePosterHero.active.value, isNull);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cover')), findsOneWidget);
  });
}
