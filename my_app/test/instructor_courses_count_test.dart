import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/modules/instructors/controllers/instructor_details_controller.dart';
import 'package:my_app/modules/instructors/views/instructor_details_view.dart';

import 'layout/fakes.dart';
import 'layout/layout_harness.dart';
import 'layout/sample_data.dart';

/// عدد دورات المدرّس يظهر فور وصوله بلا تمرير (كان يبقى «0» حتى أول تمرير)، ولا يُعرض صفر قبل معرفته.
void main() {
  setUpAll(loadAuditFonts);
  tearDown(() {
    FakeApi.reset();
    Get.reset();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<InstructorDetailsController> open(WidgetTester tester) async {
    Get.locale = const Locale('ar');
    Get.routing.args = sampleInstructors().first;
    final c = Get.put(InstructorDetailsController(), tag: 'x');
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      auditApp(
        child: const InstructorDetailsView(controllerTag: 'x'),
        locale: 'ar',
        scale: 1,
        boundaryKey: GlobalKey(),
      ),
    );
    await settle(tester);
    return c;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  String shownCount(WidgetTester tester) {
    final chip = find.ancestor(
      of: find.text('stat_courses'.tr, skipOffstage: false),
      matching: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_StatChip', skipOffstage: false),
    );
    return tester
        .widgetList<Text>(find.descendant(of: chip, matching: find.byType(Text, skipOffstage: false)))
        .first
        .data!;
  }

  testWidgets('the count appears when the courses arrive, without scrolling', (tester) async {
    await registerFakes(loggedIn: true, locale: 'ar');
    final gate = FakeApi.gate = Completer<void>();
    final c = await open(tester);
    expect(shownCount(tester), '—', reason: 'not known yet: no false zero');

    gate.complete();
    await settle(tester);
    expect(c.totalCourses.value, sampleCourses().length);
    expect(shownCount(tester), '${sampleCourses().length}');
    await close(tester);
  });

  testWidgets('a failed load does not claim zero courses, and a retry shows the count', (tester) async {
    await registerFakes(loggedIn: true, locale: 'ar');
    FakeApi.failing.add('fetchInstructorCoursesPage');
    final c = await open(tester);
    expect(shownCount(tester), '—');

    FakeApi.failing.clear();
    unawaited(c.retryCourses());
    await settle(tester);
    expect(shownCount(tester), '${sampleCourses().length}');
    await close(tester);
  });

  testWidgets('an instructor with no courses: no «0 courses» tile', (tester) async {
    await registerFakes(loggedIn: true, locale: 'ar');
    final c = await open(tester);
    c.courses.clear();
    c.totalCourses.value = 0;
    await tester.pump();
    final chips = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_StatChip', skipOffstage: false);
    expect(find.descendant(of: chips, matching: find.text('stat_courses'.tr, skipOffstage: false)), findsNothing);
    await close(tester);
  });
}
