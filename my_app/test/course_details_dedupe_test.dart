import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/locale/plural.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/modules/courses/controllers/course_details_controller.dart';
import 'package:my_app/modules/courses/views/course_details_view.dart';

import 'layout/fakes.dart';
import 'layout/layout_harness.dart';

/// تفاصيل الدورة: عدد الطلاب في بطاقة السعة وحدها، «هجين» مرة واحدة، وبطاقة «تفاصيل الدورة» تعرض
/// ما نعرفه فقط، كل معلومة باسمها.
void main() {
  setUpAll(loadAuditFonts);
  tearDown(Get.reset);

  CourseModel course({String? studyType = 'hybrid', bool certificate = true}) => CourseModel.fromJson({
    'id': 1,
    'title_ar': 'أساسيات البرمجة بلغة بايثون',
    'title_en': 'Python basics',
    'price': '350000',
    'category': {'id': 1, 'name_ar': 'البرمجة', 'name_en': 'Programming'},
    'level': 'beginner',
    'certificate_available': certificate ? 1 : 0,
    'study_type': ?studyType,
    'institute_name': 'معهد الرواد',
    'start_date': '2026-10-22',
    'end_date': '2026-12-17',
    'duration_hours': 8,
    'max_students': 30,
    'current_students': 28,
  });

  Future<void> open(WidgetTester tester, CourseModel c, {String locale = 'ar', double scale = 1}) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await registerFakes(loggedIn: true, locale: locale);
    final controller = Get.put(CourseDetailsController(), tag: 'dedupe');
    controller.course.value = c;
    await tester.pumpWidget(
      auditApp(
        child: const CourseDetailsView(controllerTag: 'dedupe'),
        locale: locale,
        scale: scale,
        boundaryKey: GlobalKey(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
  }

  testWidgets('the student count appears once: the capacity card', (tester) async {
    final c = course();
    await open(tester, c);
    expect(find.text(c.seatsLabel), findsNothing, reason: 'no «28 / 30 طالب» line on the cover or in the info card');
    expect(find.text('seats_filled'.trParams({'current': '28', 'max': '30'})), findsOneWidget);
    expect(find.byIcon(Icons.people_alt_outlined), findsNothing);
    expect(find.byIcon(Icons.groups_rounded), findsNothing);
  });

  testWidgets('the study mode appears in the header line and once in the info card', (tester) async {
    await open(tester, course());
    // الصف تحت العنوان (تاريخ · وقت · نمط) + بطاقة «تفاصيل الدورة» — لا أكثر.
    expect(find.text('study_hybrid'.tr), findsNWidgets(2));
  });

  testWidgets('the info card names each fact: start, hours, mode, level, certificate', (tester) async {
    final c = course();
    await open(tester, c);
    expect(find.text(c.level), findsOneWidget);
    expect(find.text('study_hybrid'.tr), findsNWidgets(2), reason: 'card + header line');
    expect(find.text('course_certificate_yes'.tr), findsOneWidget, reason: 'only in the card, not also as a badge');
    for (final label in ['course_hours_label', 'course_mode_label', 'course_level_label', 'course_certificate_label']) {
      expect(find.text(label.tr), findsOneWidget, reason: label);
    }
    expect(find.text('course_language_short'.tr), findsNothing, reason: 'unknown: not shown');
  });

  testWidgets('no certificate: no «no certificate» tile', (tester) async {
    await open(tester, course(certificate: false));
    expect(find.text('course_certificate_no'.tr), findsNothing);
    expect(find.byIcon(Icons.cancel_outlined), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no study mode: no tile for it, no overflow', (tester) async {
    await open(tester, course(studyType: null));
    expect(tester.takeException(), isNull);
    expect(find.text('course_mode_label'.tr), findsNothing);
    expect(find.byIcon(Icons.bar_chart_rounded), findsOneWidget);
  });

  for (final locale in ['ar', 'en']) {
    testWidgets('the tiles fit at text scale 1.3 ($locale)', (tester) async {
      await open(tester, course(), locale: locale, scale: 1.3);
      expect(tester.takeException(), isNull);
    });
  }

  group('duration and sessions sit with the timeline', () {
    Future<void> openSchedule(WidgetTester tester, CourseModel c) async {
      await open(tester, c);
      await tester.tap(find.text('tab_schedule'.tr));
      // حتى تنتهي حركة التبويب: بعدها لا يبقى من «نظرة عامة» شيء في الشجرة.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    CourseModel withHours({int? hours = 8, int? sessions = 12}) => CourseModel.fromJson({
      'id': 1,
      'title_ar': 'أساسيات البرمجة',
      'title_en': 'Python basics',
      'price': '350000',
      'level': 'beginner',
      'institute_name': 'معهد الرواد',
      'start_date': '2026-10-22',
      'end_date': '2026-12-17',
      'duration_hours': ?hours,
      'sessions_count': ?sessions,
      'max_students': 30,
      'current_students': 28,
    });

    testWidgets('the timeline card shows the hours and sessions', (tester) async {
      await openSchedule(tester, withHours());
      expect(find.text(pluralTr('hours_unit', 8)), findsOneWidget);
      expect(find.text(pluralTr('sessions_unit', 12)), findsOneWidget);
      expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);
    });

    testWidgets('no hours or sessions: no chips and no divider', (tester) async {
      await openSchedule(tester, withHours(hours: null, sessions: null));
      expect(find.byIcon(Icons.schedule_rounded), findsNothing);
      expect(find.byIcon(Icons.event_note_rounded), findsNothing);
    });

    testWidgets('hours only', (tester) async {
      await openSchedule(tester, withHours(sessions: null));
      expect(find.text(pluralTr('hours_unit', 8)), findsOneWidget);
      expect(find.byIcon(Icons.event_note_rounded), findsNothing);
    });
  });
}
