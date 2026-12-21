import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/locale/app_translations.dart';
import 'package:my_app/core/utils/app_toast.dart';
import 'package:my_app/widgets/motion/booking_stamp_dialog.dart';

import '../layout/layout_harness.dart';
import '../layout/sample_data.dart';

/// «ختم التذكرة»: يظهر بعد الحجز، يُغلق وحده، ومع «تقليل الحركة» يبقى التنبيه القديم.
void main() {
  setUpAll(loadAuditFonts);
  tearDown(() {
    AppToast.onShow = null;
    Get.reset();
  });

  Future<void> pumpApp(WidgetTester tester, {bool reduceMotion = false, double width = 360}) async {
    tester.view.physicalSize = Size(width, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('ar'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: const Scaffold(body: SizedBox()),
      ),
    );
  }

  for (final width in [320.0, 412.0]) {
    testWidgets('the ticket appears, the stamp lands, and it closes by itself (width $width)', (tester) async {
      await pumpApp(tester, width: width);
      var done = false;
      BookingStampDialog.show(sampleCourses()[1]).then((_) => done = true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byType(BookingStampDialog), findsOneWidget);
      expect(find.text('تم الحجز'), findsNothing); // الختم لم ينزل بعد

      await tester.pump(const Duration(milliseconds: 850));
      expect(find.text('تم الحجز'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pump(BookingStampDialog.autoClose);
      await tester.pumpAndSettle();
      expect(find.byType(BookingStampDialog), findsNothing);
      expect(done, isTrue);
    });
  }

  testWidgets('a tap closes it early', (tester) async {
    await pumpApp(tester);
    var done = false;
    BookingStampDialog.show(sampleCourses()[0]).then((_) => done = true);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tapAt(const Offset(180, 380));
    await tester.pumpAndSettle();
    expect(find.byType(BookingStampDialog), findsNothing);
    expect(done, isTrue);
  });

  testWidgets('reduced motion keeps the old top toast and shows no dialog', (tester) async {
    await pumpApp(tester, reduceMotion: true);
    final toasts = <String>[];
    AppToast.onShow = (title, _, kind) => toasts.add(title);
    await BookingStampDialog.show(sampleCourses()[0]);
    await tester.pump();
    expect(find.byType(BookingStampDialog), findsNothing);
    expect(toasts, ['booking_success_title'.tr]);
  });
}
