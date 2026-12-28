import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/cache/memory_cache.dart';
import 'package:my_app/core/locale/locale_controller.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/core/models/json_helpers.dart';
import 'package:my_app/modules/courses/controllers/course_details_controller.dart';
import 'package:my_app/modules/courses/views/course_details_view.dart';
import 'package:my_app/modules/profile/controllers/my_courses_controller.dart';
import 'package:my_app/modules/profile/views/my_courses_tab_view.dart';
import 'package:my_app/modules/profile/views/settings_view.dart';
import 'package:my_app/widgets/app_skeletons.dart';
import 'package:my_app/widgets/app_widgets.dart';
import 'package:my_app/widgets/design_system.dart';

import '../layout/fakes.dart';
import '../layout/layout_harness.dart';
import '../layout/sample_data.dart';

/// الأشكال الموحّدة: الإعدادات، بطاقة الحجز، تفاصيل الدورة، تبويب المدرّس، بطاقة المعهد، وزر الرجوع.
void main() {
  setUpAll(loadAuditFonts);
  tearDown(() {
    FakeApi.reset();
    MemoryCache.clear();
    Get.reset();
  });

  // مجلد لصور المراجعة (اختياري): --dart-define=SHOTS=...
  const shots = String.fromEnvironment('SHOTS');
  final boundary = GlobalKey();

  Future<void> shoot(WidgetTester tester, String name) async {
    if (shots.isEmpty) return;
    await tester.runAsync(() async {
      final object = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await object.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    String locale = 'ar',
    double width = 360,
    double height = 780,
    double scale = 1,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(auditApp(child: child, locale: locale, scale: scale, boundaryKey: boundary));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  // هاتف عادي، وأضيق هاتف بأكبر خط، باللغتين.
  const variants = [('ar', 360.0, 1.0), ('ar', 320.0, 1.3), ('en', 360.0, 1.0), ('en', 320.0, 1.3)];

  group('settings', () {
    for (final (locale, width, scale) in variants) {
      testWidgets('fits $locale $width x$scale', (tester) async {
        await registerFakes(loggedIn: true, locale: locale);
        await show(tester, const SettingsView(), locale: locale, width: width, scale: scale);
        expect(tester.takeException(), isNull);
        await shoot(tester, 'settings-$locale-${width.toInt()}');
        expect(find.text('settings_security'.tr), findsOneWidget);
        expect(find.byType(Switch), findsOneWidget);
        await close(tester);
      });
    }

    testWidgets('a guest sees neither security nor account deletion', (tester) async {
      await registerFakes(loggedIn: false, locale: 'ar');
      await show(tester, const SettingsView());
      expect(find.text('settings_security'.tr), findsNothing);
      expect(find.text('delete_account'.tr), findsNothing);
      expect(find.text('contact_us'.tr), findsOneWidget);
      await close(tester);
    });

    testWidgets('one tap on English switches the language', (tester) async {
      await registerFakes(loggedIn: true, locale: 'ar');
      final locale = replaceFake<LocaleController>(_RecordingLocale()) as _RecordingLocale;
      await show(tester, const SettingsView());
      await tester.tap(find.text('lang_english'.tr));
      expect(locale.requested, ['en']);
      await close(tester);
    });
  });

  group('my courses', () {
    for (final (locale, width, scale) in variants) {
      testWidgets('booking cards fit $locale $width x$scale', (tester) async {
        await registerFakes(loggedIn: true, locale: locale);
        Get.put(MyCoursesController());
        await show(tester, const MyCoursesTabView(), locale: locale, width: width, scale: scale, height: 1100);
        expect(tester.takeException(), isNull);
        await shoot(tester, 'mycourses-$locale-${width.toInt()}');
        expect(find.byType(CourseTileFrame), findsWidgets);
        await close(tester);
      });
    }

    testWidgets('a paid-in-advance booking shows both its start date and its payment', (tester) async {
      await registerFakes(loggedIn: true, locale: 'ar');
      final c = Get.put(MyCoursesController());
      await show(tester, const MyCoursesTabView(), height: 900);
      c.enrollments.assignAll([
        EnrollmentModel(
          id: 1,
          status: 'pending',
          paymentStatus: 'unpaid',
          courseId: 1,
          course: CourseModel.fromJson({
            'id': 1,
            'title_ar': 'الفيزياء مع علي بدوي - مكثفة بكالوريا علمي',
            'start_date': '2099-04-17',
            'requires_advance_payment': 1,
            'institute': {'id': 1, 'name_ar': 'معهد اليمان', 'name_en': 'Al-Yaman'},
          }),
        ),
      ]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await shoot(tester, 'mycourses-paid');
      expect(find.text('تبدأ 17 نيسان 2099'), findsOneWidget);
      expect(find.text(JsonHelpers.paymentStatusLabel('unpaid')), findsOneWidget);
      await close(tester);
    });

    testWidgets('a pending booking says who we wait for, above the whole title', (tester) async {
      await registerFakes(loggedIn: true, locale: 'ar');
      Get.put(MyCoursesController());
      await show(tester, const MyCoursesTabView(), height: 1100);
      final status = find.text('بانتظار رد المعهد');
      final title = find.text(sampleCourses().first.title);
      expect(status, findsOneWidget);
      expect(tester.getRect(status).bottom, lessThanOrEqualTo(tester.getRect(title.first).top));
      await close(tester);
    });
  });

  group('course page', () {
    CourseModel course() => CourseModel.fromJson({
      'id': 1,
      'title_ar': 'الفيزياء مع علي بدوي - مكثفة بكالوريا علمي',
      'title_en': 'Physics with Ali Badawi - intensive',
      'price': '10500',
      'level': 'intermediate',
      'certificate_available': 1,
      'study_type': 'hybrid',
      'language': 'ar',
      'institute_name': 'معهد اليمان',
      'start_date': '2027-04-17',
      'duration_hours': 42,
      'sessions_count': 21,
      'instructor': {'id': 10, 'name_ar': 'علي بدوي', 'name_en': 'Ali Badawi', 'gender': 'male'},
    });

    Future<void> open(WidgetTester tester, String locale, double width, double scale) async {
      await registerFakes(loggedIn: true, locale: locale);
      Get.put(CourseDetailsController(), tag: 'p').course.value = course();
      await show(
        tester,
        const CourseDetailsView(controllerTag: 'p'),
        locale: locale,
        width: width,
        scale: scale,
        height: 1300,
      );
    }

    for (final (locale, width, scale) in variants) {
      testWidgets('details and teacher tab fit $locale $width x$scale', (tester) async {
        await open(tester, locale, width, scale);
        expect(tester.takeException(), isNull);
        expect(find.text('course_stats_title'.tr), findsOneWidget);
        await shoot(tester, 'course-$locale-${width.toInt()}');

        await tester.tap(find.widgetWithText(Tab, 'tab_instructor'.tr));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        expect(tester.takeException(), isNull);
        await shoot(tester, 'teacher-$locale-${width.toInt()}');
        expect(FakeApi.calls, contains('fetchInstructorCoursesPage'));
        expect(find.byType(CourseListCard), findsWidgets);
        await close(tester);
      });
    }

    testWidgets('the teacher tab keeps the name when his page cannot be loaded', (tester) async {
      await open(tester, 'ar', 360, 1);
      FakeApi.failing.addAll(['fetchInstructorById', 'fetchInstructorCoursesPage']);
      await tester.tap(find.widgetWithText(Tab, 'tab_instructor'.tr));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(tester.takeException(), isNull);
      expect(find.text('علي بدوي'), findsOneWidget);
      expect(find.byType(CourseListCard), findsNothing);
      await close(tester);
    });
  });

  group('institute card', () {
    InstituteModel institute(Map<String, dynamic> extra) =>
        InstituteModel.fromJson({'id': 9, 'name_ar': 'معهد خطوة الأكاديمي', 'name_en': 'Khutwa Academy', ...extra});

    test('initials skip the generic words and stay apart', () {
      expect(instituteInitials('معهد اليمان للعلوم واللغات'), 'ي\u200cل');
      expect(instituteInitials("Ma'had Al-Ferdaws"), 'F');
      expect(instituteInitials('معهد'), 'م');
      expect(instituteInitials('  '), isEmpty);
    });

    testWidgets('a usual card is as tall as its loading shape', (tester) async {
      await registerFakes(loggedIn: false, locale: 'ar');
      final real = institute({
        'courses_count': 33,
        'city': {'id': 1, 'name_ar': 'دمشق', 'name_en': 'Damascus'},
      });
      await show(
        tester,
        Scaffold(
          body: ListView(
            children: [
              InstituteListCard(institute: real),
              InstituteListCard(institute: AppSkeletonData.institute),
            ],
          ),
        ),
      );
      final cards = find.byType(InstituteListCard);
      expect(tester.getSize(cards.at(0)).height, closeTo(tester.getSize(cards.at(1)).height, 1));
      await close(tester);
    });

    testWidgets('no rating is shown until there is one; no courses is said in full', (tester) async {
      await registerFakes(loggedIn: false, locale: 'ar');
      await show(
        tester,
        Scaffold(
          body: ListView(
            children: [
              InstituteListCard(institute: institute({'courses_count': 0})),
            ],
          ),
        ),
      );
      expect(find.byIcon(Icons.star_rounded), findsNothing);
      expect(find.text('لا دورات حالياً'), findsOneWidget);
      await close(tester);
    });

    for (final (locale, width, scale) in variants) {
      testWidgets('list fits $locale $width x$scale', (tester) async {
        await registerFakes(loggedIn: false, locale: locale);
        await show(
          tester,
          Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final i in [
                  ...sampleInstitutes(),
                  institute({'courses_count': 0, 'is_verified': true}),
                ]) ...[InstituteListCard(institute: i, onTap: () {}), const SizedBox(height: 12)],
              ],
            ),
          ),
          locale: locale,
          width: width,
          scale: scale,
        );
        expect(tester.takeException(), isNull);
        await shoot(tester, 'institutes-$locale-${width.toInt()}');
        await close(tester);
      });
    }
  });

  testWidgets('a plain app bar uses the same round back button', (tester) async {
    await registerFakes(loggedIn: false, locale: 'ar');
    await show(tester, const Scaffold(body: SizedBox()));
    Navigator.of(tester.element(find.byType(Scaffold).last)).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(appBar: AppBar(title: const Text('x'))),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AppBackCircle), findsOneWidget);
    await close(tester);
  });
}

class _RecordingLocale extends LocaleController {
  final requested = <String>[];

  @override
  Future<void> setLocale(String newCode) async => requested.add(newCode);
}
