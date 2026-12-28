import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/locale/plural.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/core/utils/course_subject.dart';
import 'package:my_app/modules/courses/controllers/course_details_controller.dart';
import 'package:my_app/modules/courses/views/course_details_view.dart';
import 'package:my_app/modules/institutes/controllers/institutes_controller.dart';
import 'package:my_app/modules/institutes/views/institutes_views.dart';
import 'package:my_app/widgets/app_skeletons.dart';
import 'package:my_app/widgets/app_widgets.dart';
import 'package:my_app/widgets/design_system.dart';

import '../layout/fakes.dart';
import '../layout/layout_harness.dart';
import '../layout/sample_data.dart';

/// قوائم المدرّسين (المادة، المعهد) وتبويب جدول الدورة.
void main() {
  setUpAll(loadAuditFonts);
  tearDown(Get.reset);

  Future<void> settle(WidgetTester tester, [int steps = 10]) async {
    for (var i = 0; i < steps; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> show(
    WidgetTester tester,
    Widget view, {
    double width = 360,
    double height = 780,
    double scale = 1,
    String locale = 'ar',
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(auditApp(child: view, locale: locale, scale: scale, boundaryKey: GlobalKey()));
    await settle(tester);
  }

  InstructorModel teacher({
    int id = 1,
    String name = 'سامر الخطيب',
    String? subject = 'الرياضيات',
    String? gender = 'male',
    bool private = true,
    int years = 8,
    String? address = 'دمشق، المزة',
    int? hourly = 50000,
    int? session = 75000,
  }) => InstructorModel.fromJson({
    'id': id,
    'name_ar': name,
    'name_en': name,
    'gender': ?gender,
    if (subject != null) 'specialization': {'id': subject.hashCode, 'name_ar': subject, 'name_en': subject},
    'experience_years': years,
    'address': ?address,
    'is_private': private ? 1 : 0,
    'hourly_price': ?hourly,
    'session_price': ?session,
  });

  bool cut(WidgetTester tester, String text) =>
      inspectText(tester).any((i) => i.$1 == 'truncated' && i.$2.contains(text));

  group('teacher card', () {
    Widget list(List<Widget> cards) => ListView(padding: const EdgeInsets.all(16), children: cards);

    for (final (width, scale) in [(320.0, 1.0), (320.0, 1.3), (411.0, 1.0)]) {
      testWidgets('experience, address and both prices are readable ($width x$scale)', (tester) async {
        final t = teacher();
        await show(
          tester,
          list([PrivateInstructorListCard(instructor: t)]),
          width: width,
          scale: scale,
        );
        expect(tester.takeException(), isNull);
        final details = '${pluralTr('instructor_experience', 8)}  ·  دمشق، المزة';
        expect(find.text(details), findsOneWidget);
        expect(cut(tester, 'المزة'), isFalse);
        expect(find.textContaining(t.hourlyPrice!, findRichText: true), findsOneWidget);
        expect(find.textContaining(t.sessionPrice!, findRichText: true), findsOneWidget);
        expect(find.byType(FittedBox), findsNothing, reason: 'the price is never shrunk');
        expect(find.text('private_instructor_badge'.tr), findsNothing);
      });
    }

    testWidgets('private teacher without a price says so; institute teacher has no price strip', (tester) async {
      await show(
        tester,
        list([
          PrivateInstructorListCard(instructor: teacher(hourly: null, session: null)),
          PrivateInstructorListCard(
            instructor: teacher(private: false, hourly: null, session: null, years: 0, address: null),
            coursesCount: 2,
          ),
        ]),
      );
      expect(find.text('instructor_price_on_contact'.tr), findsOneWidget);
      expect(find.text(pluralTr('instructor_courses_count', 2)), findsOneWidget);
      final cards = find.byType(PrivateInstructorListCard);
      expect(tester.getSize(cards.last).height, lessThan(80));
      expect(tester.getSize(cards.last).height, lessThan(tester.getSize(cards.first).height));
    });

    testWidgets('narrow screen with large text: the course count goes under the name', (tester) async {
      final card = PrivateInstructorListCard(
        instructor: teacher(private: false, hourly: null, session: null, years: 0, address: null),
        coursesCount: 1,
      );
      Finder count() => find.text('instructor_courses_count_one'.tr);
      await show(tester, list([card]), width: 320, scale: 1.3);
      expect(tester.getRect(count()).top, greaterThan(tester.getRect(find.text('سامر الخطيب')).bottom));
      await show(tester, list([card]));
      expect(tester.getRect(count()).right, lessThan(tester.getRect(find.text('سامر الخطيب')).left));
    });

    testWidgets('the loading placeholder is as tall as a usual card', (tester) async {
      await show(
        tester,
        list([
          PrivateInstructorListCard(instructor: AppSkeletonData.instructor),
          PrivateInstructorListCard(instructor: teacher()),
          PrivateInstructorListCard(instructor: AppSkeletonData.instituteInstructor),
          PrivateInstructorListCard(
            instructor: teacher(private: false, hourly: null, session: null, years: 0, address: null),
            coursesCount: 1,
          ),
        ]),
      );
      final h = [for (var i = 0; i < 4; i++) tester.getSize(find.byType(PrivateInstructorListCard).at(i)).height];
      expect(h[0], closeTo(h[1], 1));
      expect(h[2], closeTo(h[3], 1));
    });

    testWidgets('mixed lists keep the badge, and zero courses are not mentioned', (tester) async {
      await show(
        tester,
        list([PrivateInstructorListCard(instructor: teacher(), showPrivateBadge: true, coursesCount: 0)]),
      );
      expect(find.text('private_instructor_badge'.tr), findsOneWidget);
      expect(find.text(pluralTr('instructor_courses_count', 0)), findsNothing);
    });
  });

  testWidgets('a subject header uses the subject colours and leaves no empty badge slot', (tester) async {
    await show(
      tester,
      const Column(
        children: [
          AppHeroHeader(title: 'الرياضيات', subtitle: 'مدرّسان خصوصيان', subject: CourseSubject.math),
          AppHeroHeader(title: 'دمشق', subtitle: 'معاهد'),
        ],
      ),
    );
    final headers = find.byType(AppHeroHeader);
    expect(tester.getSize(headers.first).height, lessThan(tester.getSize(headers.last).height));
    final box = tester.widget<DecoratedBox>(
      find.descendant(of: headers.first, matching: find.byType(DecoratedBox)).first,
    );
    final colors = ((box.decoration as BoxDecoration).gradient! as LinearGradient).colors;
    expect(colors.first, courseSubjectColors(CourseSubject.math).dark);
  });

  group('institute teachers', () {
    Future<InstituteDetailsController> open(WidgetTester tester, List<InstructorModel> teachers) async {
      await registerFakes(loggedIn: false, locale: 'ar');
      Get.routing.args = sampleInstitutes().first;
      final c = Get.put(InstituteDetailsController(), tag: 'i');
      await show(tester, const InstituteDetailsView(controllerTag: 'i'));
      c.instructors.assignAll(teachers);
      c.courses.assignAll([
        for (final (i, id) in [1, 1, 2].indexed)
          CourseModel.fromJson({
            'id': i + 1,
            'title_ar': 'دورة',
            'price': '1000',
            'instructor': {'id': id, 'name_ar': 'مدرّس'},
          }),
      ]);
      await tester.tap(find.widgetWithText(Tab, 'tab_instructors'.tr));
      await settle(tester);
      return c;
    }

    InstructorModel plain(int id, String name, String subject) => teacher(
      id: id,
      name: name,
      subject: subject,
      private: false,
      hourly: null,
      session: null,
      years: 0,
      address: null,
    );

    testWidgets('filter by subject, most teachers first, with course counts', (tester) async {
      final c = await open(tester, [
        plain(1, 'مناف حسن', 'الجغرافيا'),
        plain(2, 'إسراء عودة', 'الفيزياء'),
        plain(3, 'علي بدوي', 'الفيزياء'),
      ]);
      expect(c.instructorSubjects.map((s) => (s.label, s.count)), [('الفيزياء', 2), ('الجغرافيا', 1)]);
      expect(find.byType(PrivateInstructorListCard), findsNWidgets(3));
      expect(find.text('instructor_courses_count_two'.tr), findsOneWidget);
      expect(find.text('instructor_courses_count_one'.tr), findsOneWidget);

      await tester.tap(find.text('الفيزياء 2'));
      await settle(tester, 4);
      expect(find.byType(PrivateInstructorListCard), findsNWidgets(2));
      expect(find.text('مناف حسن'), findsNothing);

      // المادة اختفت بعد تحديث: القائمة كلها لا قائمة فارغة.
      c.instructors.assignAll([plain(1, 'مناف حسن', 'الجغرافيا'), plain(4, 'سعد', 'التاريخ')]);
      await settle(tester, 4);
      expect(find.byType(PrivateInstructorListCard), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('one subject: no filter row', (tester) async {
      await open(tester, [plain(1, 'علي بدوي', 'الفيزياء'), plain(2, 'إسراء عودة', 'الفيزياء')]);
      expect(find.text('${'filter_all'.tr} 2'), findsNothing);
    });
  });

  group('schedule tab', () {
    String day(int offset) {
      final d = DateTime.now();
      return DateTime(d.year, d.month, d.day + offset).toIso8601String().split('T').first;
    }

    CourseModel course({
      String? start,
      String? end,
      int? hours = 42,
      int? sessions = 14,
      String? whatsapp = '0999999999',
      String? phone,
      String? mode = 'offline',
    }) => CourseModel.fromJson({
      'id': 1,
      'title_ar': 'الفيزياء مع علي بدوي - مكثفة بكالوريا علمي',
      'price': '10500',
      'study_type': ?mode,
      'start_date': ?start,
      'end_date': ?end,
      'duration_hours': ?hours,
      'sessions_count': ?sessions,
      'institute': {
        'id': 7,
        'name_ar': 'معهد اليمان',
        'address_ar': 'دمشق - الميدان',
        'whatsapp': ?whatsapp,
        'phone': ?phone,
      },
    });

    Future<CourseDetailsController> open(
      WidgetTester tester,
      CourseModel c, {
      bool loaded = true,
      double width = 360,
      double scale = 1,
      String locale = 'ar',
    }) async {
      await registerFakes(loggedIn: false, locale: locale);
      final controller = Get.put(CourseDetailsController(), tag: 's');
      controller.course.value = c;
      controller.schedulesLoaded.value = loaded;
      await show(
        tester,
        const CourseDetailsView(controllerTag: 's'),
        width: width,
        height: 1500,
        scale: scale,
        locale: locale,
      );
      await tester.tap(find.text('tab_schedule'.tr));
      await settle(tester);
      return controller;
    }

    for (final (width, scale, locale) in [(360.0, 1.0, 'ar'), (320.0, 1.3, 'ar'), (320.0, 1.3, 'en')]) {
      testWidgets('start, days left, facts, place and the unset times ($width x$scale $locale)', (tester) async {
        await open(
          tester,
          course(start: day(111)),
          width: width,
          scale: scale,
          locale: locale,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('course_starts_on'.tr), findsOneWidget);
        expect(find.text(pluralTr('course_days_left', 111)), findsOneWidget);
        expect(find.text(pluralTr('sessions_unit', 14)), findsOneWidget);
        expect(find.text(pluralTr('hours_unit', 42)), findsOneWidget);
        expect(find.text(pluralTr('hours_unit', 3)), findsOneWidget, reason: '42 / 14');
        expect(find.text('course_weekly_times_unset'.tr), findsOneWidget);
        expect(find.text('ask_institute_whatsapp'.tr), findsOneWidget);
      });
    }

    testWidgets('today, tomorrow and a course that already started', (tester) async {
      final c = await open(tester, course(start: day(0)));
      expect(find.text('course_starts_today'.tr), findsOneWidget);
      c.course.value = course(start: day(1));
      await settle(tester, 4);
      expect(find.text('course_starts_tomorrow'.tr), findsOneWidget);
      c.course.value = course(start: day(-3));
      await settle(tester, 4);
      expect(find.text('course_started_on'.tr), findsOneWidget);
      expect(find.textContaining('باقي'), findsNothing);
    });

    testWidgets('session length only when it is a whole or half hour', (tester) async {
      final c = await open(tester, course(hours: 20, sessions: 12));
      final label = find.text('course_session_length_label'.tr);
      expect(label, findsNothing, reason: '1.67 hours is not a real session length');
      for (final (hours, sessions, text) in [(18, 12, 'ساعة ونصف'), (6, 12, 'نصف ساعة'), (35, 10, '3 ساعات ونصف')]) {
        c.course.value = course(hours: hours, sessions: sessions);
        await settle(tester, 4);
        expect(label, findsOneWidget);
        expect(find.text(text), findsOneWidget);
      }
    });

    testWidgets('unknown times are not blamed on the institute', (tester) async {
      final c = await open(tester, course(start: day(20)), loaded: false);
      expect(find.text('course_weekly_times_unset'.tr), findsNothing);
      c.schedulesLoaded.value = true;
      await settle(tester, 4);
      expect(find.text('course_weekly_times_unset'.tr), findsOneWidget);
      c.schedules.assignAll([ScheduleModel(id: 1, dayOfWeek: 'sunday', startTime: '14:00', endTime: '16:00')]);
      await settle(tester, 4);
      expect(find.text('course_weekly_times_unset'.tr), findsNothing);
      expect(find.text('day_sunday'.tr), findsOneWidget);
      expect(find.text('course_session_length_label'.tr), findsNothing);
    });

    testWidgets('no WhatsApp: call button; no contact: no button; online: no address', (tester) async {
      final c = await open(tester, course(whatsapp: null, phone: '0110000000'));
      expect(find.text('ask_institute_call'.tr), findsOneWidget);
      expect(find.text('دمشق - الميدان'), findsOneWidget);
      c.course.value = course(whatsapp: null, mode: 'online');
      await settle(tester, 4);
      expect(find.text('ask_institute_call'.tr), findsNothing);
      expect(find.text('ask_institute_whatsapp'.tr), findsNothing);
      expect(find.text('دمشق - الميدان'), findsNothing);
    });
  });
}
