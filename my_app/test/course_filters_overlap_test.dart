import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/modules/courses/controllers/courses_controller.dart';
import 'package:my_app/modules/courses/views/courses_views.dart';
import 'package:my_app/widgets/filter_chips.dart';

import 'layout/fakes.dart';
import 'layout/layout_harness.dart';

/// صف التصنيفات مسحوب: لا يُرسم فوق زر الترتيب. كان يغطيه والزر تحته يأخذ الضغطة، فالضغط على طرف
/// تصنيف ظاهر عند الحافة يفتح «ترتيب حسب».
void main() {
  setUpAll(loadAuditFonts);
  tearDown(Get.reset);

  Future<ui.Image> shoot(WidgetTester tester, GlobalKey key) async => (await tester.runAsync(
    () => (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 3),
  ))!;

  /// بكسلات المستطيل [r] كما تظهر على الشاشة.
  Future<List<int>> pixels(WidgetTester tester, ui.Image image, Rect r) async {
    final data = (await tester.runAsync(() => image.toByteData()))!;
    return [
      for (var y = (r.top * 3).ceil(); y < (r.bottom * 3).floor(); y++)
        for (var x = (r.left * 3).ceil(); x < (r.right * 3).floor(); x++) data.getUint32((y * image.width + x) * 4),
    ];
  }

  for (final locale in ['ar', 'en']) {
    testWidgets('$locale: scrolled categories stop at the sort button; every visible part selects its category', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await registerFakes(loggedIn: false, locale: locale);
      final c = Get.put(CoursesController());
      final screen = GlobalKey();
      await tester.pumpWidget(auditApp(child: const CoursesView(), locale: locale, scale: 1, boundaryKey: screen));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 400));
      expect(c.categories.length, greaterThan(1));

      final rtl = locale == 'ar';
      final row = find.byType(HorizontalCategoryFilters);
      final sort = tester.getRect(find.byType(CourseSortButton));

      final before = await pixels(tester, await shoot(tester, screen), sort);

      // اسحب حتى يصير أول تصنيف مقصوصاً عند زر الترتيب.
      final first = find.descendant(of: row, matching: find.text(c.categories.first.name));
      final edge = rtl ? sort.left : sort.right;
      final centre = tester.getCenter(first).dx;
      await tester.timedDrag(row, Offset(edge - centre, 0), const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      final chip = tester.getRect(first);
      expect(chip.left < edge && chip.right > edge, isTrue, reason: 'the chip is cut by the edge: $chip / $edge');

      // ما يتجاوز الحافة لا يظهر: زر الترتيب كما كان بكسلاً ببكسل.
      final image = await shoot(tester, screen);
      final out = Platform.environment['SHOT'];
      if (out != null) {
        final png = await tester.runAsync(() => image.toByteData(format: ui.ImageByteFormat.png));
        File('$out/$locale.png').writeAsBytesSync(png!.buffer.asUint8List());
      }
      expect(
        listEquals(before, await pixels(tester, image, sort)),
        isTrue,
        reason: 'categories are painted over the sort button',
      );

      // وكل جزء ظاهر من التصنيف يختاره.
      await tester.tapAt(Offset(edge + (rtl ? -9 : 9), chip.center.dy));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('sort_by_title'.tr), findsNothing);
      expect(c.selectedCategoryId.value, c.categories.first.id);
    });
  }
}
