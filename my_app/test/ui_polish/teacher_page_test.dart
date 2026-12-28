import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/core/utils/course_subject.dart';
import 'package:my_app/modules/instructors/controllers/instructor_details_controller.dart';
import 'package:my_app/modules/instructors/views/instructor_details_view.dart';
import 'package:my_app/modules/instructors/widgets/instructor_hero.dart';
import 'package:my_app/modules/instructors/widgets/instructor_institutes_card.dart';
import 'package:my_app/widgets/app_selection_sheet.dart';
import 'package:my_app/widgets/app_widgets.dart';

import '../layout/fakes.dart';
import '../layout/layout_harness.dart';

/// صفحة الأستاذ: صفحة واحدة بلون المادة. المعلومة الناقصة لا تظهر، والمعاهد الكثيرة تنضمّ في سطر.
void main() {
  setUpAll(loadAuditFonts);
  tearDown(() {
    FakeApi.reset();
    Get.reset();
  });

  // مجلد لصور المراجعة (اختياري): --dart-define=SHOTS=...
  const shots = String.fromEnvironment('SHOTS');
  final boundary = GlobalKey();

  Map<String, dynamic> institute(int id) => {
    'id': id,
    'name_ar': [
      'معهد اليمان للعلوم واللغات',
      'معهد خطوة الأكاديمي',
      'معهد النهضة الأكاديمي - Arc',
      'معهد الإدريسي',
      'مركز الشام التعليمي',
      'معهد دار الفنون',
    ][id - 1],
    'name_en': 'Institute $id',
  };

  CourseModel course(int id, int instituteId, {String title = 'الفيزياء مع علي بدوي - مكثفة بكالوريا علمي'}) =>
      CourseModel.fromJson({
        'id': id,
        'title_ar': title,
        'title_en': 'Physics $id',
        'price': '10500',
        'duration_hours': 42,
        'institute': institute(instituteId),
      });

  InstructorModel teacher(Map<String, dynamic> extra) => InstructorModel.fromJson({
    'id': 900,
    'name_ar': 'علي بدوي',
    'name_en': 'Ali Badawi',
    'gender': 'male',
    'specialization_ar': 'الفيزياء',
    'specialization_en': 'Physics',
    ...extra,
  });

  final private = teacher({
    'name_ar': 'اسم الأستاذ',
    'name_en': 'Teacher Name',
    'specialization_ar': 'الرياضيات',
    'specialization_en': 'Mathematics',
    'is_private': true,
    'experience_years': 8,
    'hourly_price': 50000,
    'session_price': 75000,
    'bio': 'مدرّس رياضيات للتاسع والبكالوريا، شرح مبسّط مع حل نماذج دورات سابقة.',
    'address': 'دمشق، المزة',
    'mobile': '0999999999',
  });

  Future<InstructorDetailsController> open(
    WidgetTester tester,
    InstructorModel item, {
    List<CourseModel> courses = const [],
    List<ReviewModel> reviews = const [],
    Size size = const Size(360, 780),
    double scale = 1,
    String locale = 'ar',
    String? shot,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Get.locale = Locale(locale);
    await registerFakes(loggedIn: true, locale: locale);
    // لا شبكة: البيانات توضع مباشرة.
    FakeApi.failing.addAll(['fetchInstructorById', 'fetchInstructorCoursesPage', 'fetchReviews']);
    Get.routing.args = item;
    final c = Get.put(InstructorDetailsController(), tag: 't');
    await tester.pumpWidget(
      auditApp(
        child: const InstructorDetailsView(controllerTag: 't'),
        locale: locale,
        scale: scale,
        boundaryKey: boundary,
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    c.coursesError.value = null;
    c.reviewsError.value = null;
    c.hasMoreCourses.value = false;
    c.courses.assignAll(courses);
    c.totalCourses.value = courses.length;
    c.reviews.assignAll(reviews);
    await tester.pump(const Duration(milliseconds: 300));
    if (shot != null && shots.isNotEmpty) await _shoot(tester, boundary, '$shots/$shot.png');
    return c;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('two institutes: a line each, the courses right below, nothing for what is missing', (tester) async {
    await open(
      tester,
      teacher({
        'institutes': [institute(1), institute(2)],
      }),
      courses: [
        course(1, 1),
        course(2, 1, title: 'الفيزياء والكيمياء مع علي بدوي - مكثفة الصف التاسع'),
      ],
      shot: 'two',
    );
    expect(find.text('أستاذ الفيزياء'), findsOneWidget);
    expect(find.text('يدرّس في'), findsNWidgets(2));
    expect(find.text('دورتان'), findsOneWidget);
    expect(find.text('معهدان'), findsOneWidget);
    expect(find.byType(CourseListCard), findsNWidgets(2));
    expect(find.byType(Tab), findsNothing);
    expect(find.text('no_description'.tr), findsNothing);
    expect(find.text('about_instructor'.tr), findsNothing);
    expect(find.text('tab_reviews'.tr), findsNothing);
    expect(find.text('contact_whatsapp'.tr), findsNothing);
    expect(find.text('filter_all'.tr), findsNothing, reason: 'all courses in one institute: no filter');
    await close(tester);
  });

  testWidgets('six institutes: one line that opens the full list; courses can be filtered by institute', (
    tester,
  ) async {
    final c = await open(
      tester,
      teacher({
        'institutes': [for (var i = 1; i <= 6; i++) institute(i)],
      }),
      courses: [course(1, 1), course(2, 1), course(3, 1), course(4, 2), course(5, 2), course(6, 3)],
      shot: 'six',
    );
    expect(find.text('يدرّس في 6 معاهد'), findsOneWidget);
    expect(find.byType(InstructorLine), findsOneWidget);
    expect(c.visibleCourses, hasLength(4));

    // تصفية حسب المعهد.
    await tester.tap(find.text('خطوة الأكاديمي 2'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(c.visibleCourses.map((e) => e.id), [4, 5]);
    expect(c.canShowAllCourses, isFalse);
    await tester.tap(find.text('filter_all'.tr));
    await tester.pump(const Duration(milliseconds: 300));

    // عرض الكل.
    final all = find.text('عرض كل الدورات (6)');
    await tester.scrollUntilVisible(all, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(all);
    await tester.pump(const Duration(milliseconds: 300));
    expect(c.visibleCourses, hasLength(6));
    expect(all, findsNothing);

    // قائمة المعاهد كاملة.
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await tester.pump();
    await tester.tap(find.text('يدرّس في 6 معاهد'));
    await tester.pumpAndSettle();
    if (shots.isNotEmpty) await _shoot(tester, boundary, '$shots/sheet.png');
    final sheet = find.byType(AppFloatingSheetFrame);
    expect(find.descendant(of: sheet, matching: find.byType(InstructorLine)), findsNWidgets(6));
    expect(find.descendant(of: sheet, matching: find.text('3 دورات')), findsOneWidget);
    await close(tester);
  });

  testWidgets('a full private teacher: prices, bio, place and the contact bar', (tester) async {
    await open(
      tester,
      private,
      reviews: [
        ReviewModel(id: 1, rating: 5, studentName: 'سارة', comment: 'شرح واضح'),
        ReviewModel(id: 2, rating: 4, studentName: 'عمر', comment: 'ممتاز'),
      ],
      shot: 'private',
    );
    expect(find.text('hourly_price'.tr), findsOneWidget);
    expect(find.text('session_price'.tr), findsOneWidget);
    expect(find.text('خبرة 8 سنوات'), findsOneWidget);
    expect(find.text('4.5'), findsWidgets);
    expect(find.text('دمشق، المزة'), findsOneWidget);
    expect(find.text('contact_whatsapp'.tr), findsOneWidget);
    expect(find.text('contact_call'.tr), findsOneWidget);
    expect(find.text('no_courses_for_instructor'.tr), findsNothing);
    await close(tester);
  });

  testWidgets('gender: feminine wording, and neutral when it is unknown', (tester) async {
    await open(
      tester,
      teacher({
        'gender': 'female',
        'institutes': [institute(1)],
      }),
      courses: [course(1, 1)],
    );
    expect(find.text('أستاذة الفيزياء'), findsOneWidget);
    expect(find.text('تدرّس في'), findsOneWidget);
    await close(tester);
    Get.reset();

    await open(
      tester,
      teacher({
        'gender': null,
        'institutes': [institute(1)],
      }),
      courses: [course(1, 1)],
    );
    expect(find.text('الفيزياء'), findsOneWidget);
    expect(find.text('المعهد'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a speciality that already names the role is not doubled', (tester) async {
    for (final label in ['مدرس اللغة العربية', 'مدرّسة رياضيات', 'أستاذ فيزياء']) {
      await open(tester, teacher({'specialization_ar': label}), courses: [course(1, 1)]);
      expect(find.text(label), findsOneWidget);
      await close(tester);
      Get.reset();
    }
  });

  testWidgets('nothing known but the name: one message instead of an empty page', (tester) async {
    await open(tester, teacher({'specialization_ar': null, 'specialization_en': null}), shot: 'bare');
    expect(find.text('no_courses_for_instructor'.tr), findsOneWidget);
    await close(tester);
  });

  testWidgets('scrolling: the name moves into the bar', (tester) async {
    await open(
      tester,
      teacher({
        'institutes': [institute(1)],
      }),
      courses: [for (var i = 1; i < 6; i++) course(i, 1)],
    );
    double barTitle() => tester
        .widget<AnimatedOpacity>(
          find.descendant(of: find.byType(SliverAppBar), matching: find.byType(AnimatedOpacity)).first,
        )
        .opacity;
    expect(barTitle(), 0);
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -200));
    await tester.pump(const Duration(milliseconds: 400));
    expect(barTitle(), 1);
    await tester.pump(const Duration(milliseconds: 400));
    if (shots.isNotEmpty) await _shoot(tester, boundary, '$shots/scrolled.png');
    await close(tester);
  });

  testWidgets('no overflow on small, large and wide screens, with large text and in English', (tester) async {
    final many = teacher({
      'name_ar': 'د. عبد الرحمن محمد الخطيب الحسيني',
      'name_en': 'Dr. Abdulrahman Mohammad Al-Khatib Al-Husseini',
      'specialization_ar': 'هندسة البرمجيات والذكاء الاصطناعي',
      'specialization_en': 'Software Engineering and Artificial Intelligence',
      'is_private': true,
      'experience_years': 15,
      'hourly_price': 1250000,
      'session_price': 2500000,
      'bio': 'نبذة طويلة. ' * 20,
      'address': 'ريف دمشق - جرمانا - شارع الروضة - مقابل الحديقة العامة',
      'mobile': '0999999999',
      'institutes': [for (var i = 1; i <= 6; i++) institute(i)],
    });
    for (final (name, size, scale, locale) in [
      ('small', const Size(320, 568), 1.0, 'ar'),
      ('small_big_text', const Size(320, 640), 1.5, 'ar'),
      ('english', const Size(360, 780), 1.3, 'en'),
      ('tall', const Size(412, 915), 1.0, 'ar'),
      ('tablet', const Size(800, 1280), 1.0, 'ar'),
      ('landscape', const Size(780, 360), 1.0, 'ar'),
    ]) {
      await open(
        tester,
        many,
        courses: [course(1, 1), course(2, 2)],
        size: size,
        scale: scale,
        locale: locale,
        shot: name,
      );
      expect(tester.takeException(), isNull, reason: name);
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -2000));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: '$name, scrolled to the end');
      await close(tester);
      Get.reset();
    }
  });

  test('white text stays readable over every subject colour', () {
    double contrast(Color background) => 1.05 / (background.computeLuminance() + 0.05);
    for (final subject in CourseSubject.values) {
      final bottom = InstructorHero.bottomColor(subject);
      expect(contrast(InstructorHero.topColor(subject)), greaterThanOrEqualTo(4.5), reason: '$subject top');
      expect(contrast(bottom), greaterThanOrEqualTo(4.5), reason: '$subject bottom');
      expect(
        contrast(Color.alphaBlend(InstructorHero.chipColor, bottom)),
        greaterThanOrEqualTo(4.5),
        reason: '$subject chip',
      );
    }
  });
}

Future<void> _shoot(WidgetTester tester, GlobalKey boundary, String path) async {
  await tester.runAsync(() async {
    final box = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await box.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
