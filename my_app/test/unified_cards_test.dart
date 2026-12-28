import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/modules/institutes/views/institutes_views.dart';
import 'package:my_app/modules/instructors/controllers/instructor_details_controller.dart';
import 'package:my_app/modules/instructors/views/instructor_details_view.dart';
import 'package:my_app/modules/institutes/controllers/institutes_controller.dart';
import 'package:my_app/widgets/app_widgets.dart';

import 'layout/fakes.dart';
import 'layout/layout_harness.dart';
import 'layout/sample_data.dart';

/// دورات المعهد والمدرّس بنفس بطاقة نتائج البحث ([CourseListCard]).
void main() {
  setUpAll(loadAuditFonts);
  tearDown(() {
    FakeApi.reset();
    Get.reset();
  });

  Future<void> open(WidgetTester tester, Widget view, [String? tab]) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(auditApp(child: view, locale: 'ar', scale: 1, boundaryKey: GlobalKey()));
    await tester.pump(const Duration(milliseconds: 600));
    if (tab != null) await tester.tap(find.widgetWithText(Tab, tab.tr));
    // التبويب يطلب دوراته عند فتحه أول مرة.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('instructor → courses: the same list card as everywhere', (tester) async {
    Get.locale = const Locale('ar');
    await registerFakes(loggedIn: true, locale: 'ar');
    Get.routing.args = sampleInstructors().first;
    Get.put(InstructorDetailsController(), tag: 'x');
    await open(tester, const InstructorDetailsView(controllerTag: 'x'));
    expect(find.byType(CourseListCard), findsWidgets);
    expect(find.byType(CourseCard), findsNothing);
    await close(tester);
  });

  testWidgets('institute → courses: the same list card as everywhere', (tester) async {
    Get.locale = const Locale('ar');
    await registerFakes(loggedIn: true, locale: 'ar');
    Get.put(InstituteDetailsController(), tag: 'i').institute.value = sampleInstitutes().first;
    await open(tester, const InstituteDetailsView(controllerTag: 'i'), 'tab_courses');
    final tabView = find.byType(TabBarView);
    expect(find.descendant(of: tabView, matching: find.byType(CourseListCard)), findsWidgets);
    expect(find.descendant(of: tabView, matching: find.byType(ListTile)), findsNothing);
    await close(tester);
  });
}
