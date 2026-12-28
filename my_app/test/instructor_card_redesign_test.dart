import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/core/utils/course_subject.dart';
import 'package:my_app/widgets/app_widgets.dart';
import 'package:my_app/widgets/design_system.dart';

import 'layout/layout_harness.dart';

/// بطاقة المدرّس في شريط الرئيسية: رأس بلون مادته، الصورة الدائرية على حدّه، الاسم والمادة والخبرة في المنتصف،
/// وسعر الساعة في الأسفل.
void main() {
  setUpAll(loadAuditFonts);
  tearDown(Get.reset);

  InstructorModel tutor([Map<String, dynamic> extra = const {}]) => InstructorModel.fromJson({
    'id': 9,
    'name_ar': 'أحمد سعيد',
    'name_en': 'Ahmad Saeed',
    'gender': 'male',
    'specialization_ar': 'الرياضيات',
    'specialization_en': 'Mathematics',
    'experience_years': 3,
    'hourly_price': 50000,
    'is_private': 1,
    ...extra,
  });

  Future<void> pump(WidgetTester tester, InstructorModel instructor, {String locale = 'ar'}) async {
    Get.locale = Locale(locale);
    tester.view.physicalSize = const Size(400, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // GetMaterialApp لا يعيد بناء home إن تغيّر: شجرة جديدة.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      auditApp(
        locale: locale,
        scale: 1,
        boundaryKey: GlobalKey(),
        child: Center(child: PrivateInstructorMiniCard(instructor: instructor)),
      ),
    );
  }

  Finder inCard(Finder f) => find.descendant(of: find.byType(PrivateInstructorMiniCard), matching: f);

  LinearGradient band(WidgetTester tester) {
    final boxes = tester.widgetList<DecoratedBox>(
      inCard(
        find.byWidgetPredicate(
          (w) => w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).gradient != null,
        ),
      ),
    );
    return (boxes.single.decoration as BoxDecoration).gradient! as LinearGradient;
  }

  for (final locale in ['ar', 'en']) {
    testWidgets('subject band, photo over its edge, centred text and the hourly price ($locale)', (tester) async {
      await pump(tester, tutor(), locale: locale);
      final card = tester.getRect(find.byType(PrivateInstructorMiniCard));
      final photo = tester.getRect(inCard(find.byType(ClipOval)));
      expect(photo.center.dx, moreOrLessEquals(card.center.dx, epsilon: 0.5));
      expect(card.top + 78, inExclusiveRange(photo.top, photo.bottom), reason: 'the photo crosses the band edge');

      final name = tester.getRect(find.text(tutor().name));
      expect(name.top, greaterThan(photo.bottom));
      expect(name.center.dx, moreOrLessEquals(card.center.dx, epsilon: 1));
      expect(find.text(locale == 'ar' ? 'أستاذ الرياضيات' : 'Mathematics teacher'), findsOneWidget);
      expect(find.text(tutor().hourlyPrice!), findsOneWidget);
      expect(find.text('price_per_hour'.tr), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the band takes the colour of the subject, like the course cards', (tester) async {
    await pump(tester, tutor());
    final math = courseSubjectColors(CourseSubject.math);
    expect(band(tester).colors, [math.light, math.dark]);
    await pump(tester, tutor({'specialization_ar': 'الكيمياء', 'specialization_en': 'Chemistry', 'gender': 'female'}));
    final chemistry = courseSubjectColors(CourseSubject.chemistry);
    expect(band(tester).colors, [chemistry.light, chemistry.dark]);
    expect(find.text('أستاذة الكيمياء'), findsOneWidget);
  });

  testWidgets('no price: opens the page, never promises a booking', (tester) async {
    await pump(tester, tutor({'hourly_price': null}));
    expect(find.text('instructor_open_page'.tr), findsOneWidget);
    expect(find.text('book_now'.tr), findsNothing);
    expect(find.text('price_per_hour'.tr), findsNothing);
  });

  testWidgets('missing experience and price keep the same card height', (tester) async {
    await pump(tester, tutor());
    final full = tester.getSize(find.byType(PrivateInstructorMiniCard)).height;
    await pump(tester, tutor({'experience_years': 0, 'hourly_price': null}));
    expect(tester.getSize(find.byType(PrivateInstructorMiniCard)).height, full);
  });

  testWidgets('two whole cards fit a 360 wide phone', (tester) async {
    await pump(tester, tutor());
    final width = tester.getSize(find.byType(PrivateInstructorMiniCard)).width;
    expect(16 + width * 2 + 12, lessThanOrEqualTo(360));
  });
}
