import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/core/models/json_helpers.dart';
import 'package:my_app/modules/courses/controllers/course_details_controller.dart';
import 'package:my_app/modules/courses/views/course_details_view.dart';

import 'layout/fakes.dart';
import 'layout/layout_harness.dart';

/// تفاصيل الدورة: اسم المعهد مرة واحدة (بطاقة المعهد)، جلسة اليوم الواحد بتاريخ واحد،
/// الوقت فقط إن تطابق في كل الجلسات، ولا خانات فارغة/سلبية في «تفاصيل الدورة».
void main() {
  setUpAll(loadAuditFonts);
  tearDown(Get.reset);

  CourseModel course({
    String start = '2026-12-24',
    String end = '2026-12-24',
    String? level = 'beginner',
    List<Map<String, dynamic>> schedules = const [],
    String? phone,
  }) => CourseModel.fromJson({
    'id': 1,
    'title_ar': 'ورشة الاحتمالات',
    'title_en': 'Probability workshop',
    'price': '50000',
    'level': ?level,
    'certificate_available': 0,
    'institute': {'id': 7, 'name_ar': 'معهد الرواد', 'name_en': 'Al Rowad', 'phone': ?phone},
    'start_date': start,
    'end_date': end,
    'schedules': schedules,
  });

  Future<void> open(WidgetTester tester, CourseModel c, {String locale = 'ar'}) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await registerFakes(loggedIn: true, locale: locale);
    final controller = Get.put(CourseDetailsController(), tag: 'polish');
    controller.course.value = c;
    await tester.pumpWidget(
      auditApp(
        child: const CourseDetailsView(controllerTag: 'polish'),
        locale: locale,
        scale: 1,
        boundaryKey: GlobalKey(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
  }

  Future<void> openSchedule(WidgetTester tester) async {
    await tester.tap(find.text('tab_schedule'.tr));
    // حتى تنتهي حركة التبويب ولا يبقى من «نظرة عامة» شيء.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  test('isSingleDay', () {
    expect(course().isSingleDay, isTrue);
    expect(course(end: '2026-12-25').isSingleDay, isFalse);
    expect(course(start: '2026-12-24T10:00:00', end: '2026-12-24').isSingleDay, isTrue);
  });

  testWidgets('institute name appears once: in the institute card, not under the title', (tester) async {
    await open(tester, course());
    expect(find.text('معهد الرواد'), findsOneWidget);
    expect(find.text('course_institute_section'.tr), findsOneWidget);
  });

  testWidgets('single-day session: header shows the day once', (tester) async {
    final c = course();
    await open(tester, c);
    final day = c.startShortDate!;
    expect(find.text(day), findsOneWidget);
    expect(find.text('$day – $day'), findsNothing);
  });

  testWidgets('multi-day course keeps the range', (tester) async {
    final c = course(end: '2026-12-30');
    await open(tester, c);
    expect(find.text('${JsonHelpers.formatShortDateRange(c.startDate, c.endDate)}'), findsOneWidget);
  });

  testWidgets('single-day timeline: one «session date» row, no start/end', (tester) async {
    await open(tester, course());
    await openSchedule(tester);
    expect(find.text('course_session_date'.tr), findsOneWidget);
    expect(find.text('course_starts_on'.tr), findsNothing);
    expect(find.text('course_end_date'.tr), findsNothing);
    expect(find.text('الخميس 24 كانون الأول 2026'), findsOneWidget);
    // التاريخ ظاهر: لا «لا يوجد جدول بعد».
    expect(find.text('no_schedule_yet'.tr), findsNothing);
  });

  testWidgets('same time every day: header shows start – end', (tester) async {
    await open(
      tester,
      course(
        end: '2026-12-30',
        schedules: [
          {'id': 1, 'day_of_week': 'sunday', 'start_time': '14:00', 'end_time': '14:30'},
          {'id': 2, 'day_of_week': 'tuesday', 'start_time': '14:00:00', 'end_time': '14:30:00'},
        ],
      ),
    );
    expect(find.text('2:00 – 2:30 ${'time_noon'.tr}'), findsOneWidget);
  });

  testWidgets('different times: no time in the header', (tester) async {
    await open(
      tester,
      course(
        end: '2026-12-30',
        schedules: [
          {'id': 1, 'day_of_week': 'sunday', 'start_time': '10:00', 'end_time': '12:00'},
          {'id': 2, 'day_of_week': 'tuesday', 'start_time': '16:00', 'end_time': '18:00'},
        ],
      ),
    );
    expect(find.textContaining('time_morning'.tr), findsNothing);
    expect(find.textContaining('time_evening'.tr), findsNothing);
  });

  testWidgets('no level: no «—» tile', (tester) async {
    await open(tester, course(level: null));
    expect(find.byIcon(Icons.bar_chart_rounded), findsNothing);
    expect(find.text('—'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('institute phone is tappable', (tester) async {
    await open(tester, course(phone: '0933000000'));
    final phone = find.text('0933000000');
    expect(phone, findsOneWidget);
    expect(find.ancestor(of: phone, matching: find.byType(InkWell)), findsWidgets);
  });
}
