import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/modules/auth/widgets/register_form_widgets.dart';
import 'package:my_app/modules/courses/controllers/booking_controller.dart';
import 'package:my_app/modules/courses/views/booking_view.dart';
import 'package:my_app/modules/payment/controllers/payment_controller.dart';
import 'package:my_app/modules/payment/views/payment_view.dart';
import 'package:my_app/widgets/app_dialog.dart';
import 'package:my_app/widgets/course_thumb.dart';
import 'package:my_app/widgets/registration_closed_dialog.dart';

import '../layout/fakes.dart';
import '../layout/layout_harness.dart';

Map<String, dynamic> _course({bool advance = false, String type = 'offline', String? deadline}) => {
  'id': 7,
  'title_ar': 'الفيزياء مع علي بدوي - مكثفة بكالوريا علمي',
  'title_en': 'Physics with Ali Badawi - scientific baccalaureate intensive',
  'price': '10500',
  'study_type': type,
  'level': 'intermediate',
  'start_date': '2027-04-17',
  'sessions_count': 14,
  'duration_hours': 42,
  'requires_advance_payment': advance,
  if (deadline != null) 'registration_deadline': deadline,
  'institute': {
    'id': 64,
    'name_ar': 'معهد اليمان للعلوم واللغات',
    'name_en': 'Al-Yaman Institute',
    'is_verified': true,
    'address': 'دمشق - الميدان - كورنيش الميدان - دخلة موقف الثريا - مقابل مكتبة الحلبي',
    'phone': '0110000000',
    'whatsapp': '0999999999',
  },
};

const _shamcash = {
  'available': true,
  'account_name': 'معهد اليمان للعلوم واللغات',
  'address': 'a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6',
  'qr_payload': 'a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6',
};

Map<String, dynamic> _payment({num paid = 0, num advance = 0, Map<String, dynamic>? shamcash, num due = 10500}) => {
  'enrollment_id': 42,
  'payment_status': paid == 0
      ? 'unpaid'
      : paid >= due
      ? 'paid'
      : 'partial',
  'currency': 'SYP',
  'amount_due': due,
  'advance_amount': advance,
  'amount_paid': paid,
  'amount_remaining': due - paid,
  'advance_remaining': advance > paid ? advance - paid : 0,
  'shamcash': shamcash ?? {'available': false},
  'payments': [],
};

/// صفحتا تأكيد الحجز والدفع، والنافذة الموحّدة.
void main() {
  setUpAll(loadAuditFonts);
  tearDown(Get.reset);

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

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> show(WidgetTester tester, Widget child, String locale, double width, double scale) async {
    tester.view.physicalSize = Size(width, width == 320 ? 568 : 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(auditApp(child: child, locale: locale, scale: scale, boundaryKey: boundary));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> booking(WidgetTester tester, Map<String, dynamic> course, String locale, double w, double s) async {
    Get.locale = Locale(locale);
    await registerFakes(loggedIn: true, locale: locale);
    Get.routing.args = CourseModel.fromJson(course);
    Get.put(BookingController());
    await show(tester, const CourseBookingView(), locale, w, s);
  }

  Future<PaymentController> payment(
    WidgetTester tester,
    Map<String, dynamic> details,
    String locale,
    double w,
    double s, {
    Map<String, dynamic>? course,
  }) async {
    Get.locale = Locale(locale);
    await registerFakes(loggedIn: true, locale: locale);
    fakePaymentJson = details;
    Get.routing.args = EnrollmentModel.fromJson({
      'id': 42,
      'status': 'pending',
      'payment_status': details['payment_status'],
      'course': course ?? _course(),
    });
    final c = Get.put(PaymentController());
    await show(tester, const PaymentView(), locale, w, s);
    return c;
  }

  const variants = [('ar', 360.0, 1.0), ('ar', 320.0, 1.3), ('en', 360.0, 1.0), ('en', 320.0, 1.3)];

  for (final (locale, width, scale) in variants) {
    final tag = '$locale-${width.toInt()}';

    testWidgets('booking fits $tag', (tester) async {
      await booking(tester, _course(), locale, width, scale);
      expect(tester.takeException(), isNull);
      expect(find.text('confirm_booking'.tr), findsNWidgets(2), reason: 'title and button');
      expect(find.text('booking_no_payment_now'.tr), findsOneWidget);
      expect(
        tester.getBottomLeft(find.byType(RegisterGradientButton)).dy,
        lessThanOrEqualTo(tester.view.physicalSize.height),
        reason: 'the button is always visible',
      );
      await shoot(tester, 'booking-$tag');
      await close(tester);
    });

    testWidgets('payment at the institute fits $tag', (tester) async {
      await payment(tester, _payment(), locale, width, scale);
      expect(tester.takeException(), isNull);
      expect(find.byType(CourseThumb), findsOneWidget, reason: 'which course this payment is for');
      await tester.scrollUntilVisible(find.text('contact_map'.tr), 120, scrollable: find.byType(Scrollable).first);
      expect(find.text('contact_whatsapp'.tr), findsOneWidget);
      await shoot(tester, 'pay-institute-$tag');
      await close(tester);
    });

    testWidgets('ShamCash fits $tag', (tester) async {
      await payment(tester, _payment(paid: 3000, shamcash: _shamcash), locale, width, scale);
      expect(tester.takeException(), isNull);
      expect(find.widgetWithText(RegisterGradientButton, 'payment_submit'.tr), findsOneWidget);
      await shoot(tester, 'pay-shamcash-$tag');
      await close(tester);
    });

    testWidgets('popups fit $tag', (tester) async {
      Get.locale = Locale(locale);
      await registerFakes(loggedIn: true, locale: locale);
      await show(tester, const Scaffold(), locale, width, scale);
      bool? answer;
      Future<void> ask(String name, Future<bool> Function() open, Finder tap, bool expected) async {
        answer = null;
        open().then((v) => answer = v);
        await settle(tester);
        expect(tester.takeException(), isNull, reason: name);
        await shoot(tester, 'dialog-$name-$tag');
        await tester.tap(tap);
        await settle(tester);
        expect(answer, expected, reason: name);
      }

      final course = CourseModel.fromJson(_course());
      Future<bool> cancel() => AppDialog.confirm(
        icon: Icons.event_busy_rounded,
        tone: AppDialogTone.danger,
        title: 'cancel_booking_title'.tr,
        message: 'cancel_booking_confirm'.tr,
        detail: CourseDialogDetail(course: course),
        confirmLabel: 'cancel_booking'.tr,
        cancelLabel: 'dialog_back'.tr,
      );
      await ask('cancel', cancel, find.text('dialog_back'.tr), false);
      await ask('cancel', cancel, find.text('cancel_booking'.tr), true);
      await ask('logout', confirmLogoutDialog, find.text('logout_stay'.tr), false);
      await close(tester);
    });

    testWidgets('registration closed uses the same popup $tag', (tester) async {
      Get.locale = Locale(locale);
      await registerFakes(loggedIn: true, locale: locale);
      await show(tester, const Scaffold(), locale, width, scale);
      RegistrationClosedDialog.show(CourseModel.fromJson(_course(deadline: '2026-01-01')));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(AppDialog), findsOneWidget);
      await shoot(tester, 'dialog-closed-$tag');
      await tester.ensureVisible(find.text('dialog_close'.tr));
      await tester.tap(find.text('dialog_close'.tr));
      await settle(tester);
      expect(find.byType(AppDialog), findsNothing);
      await close(tester);
    });
  }

  testWidgets('a course with an advance never says «you pay nothing now»', (tester) async {
    await booking(tester, _course(advance: true), 'ar', 360, 1);
    expect(find.text('booking_no_payment_now'.tr), findsNothing);
    expect(find.text('after_booking_advance'.tr), findsOneWidget);
    await shoot(tester, 'booking-advance');
    await close(tester);
  });

  testWidgets('advance due: the header asks for the advance only', (tester) async {
    await payment(tester, _payment(advance: 3000, shamcash: _shamcash), 'ar', 360, 1);
    expect(find.text('payment_required_now'.tr), findsOneWidget);
    expect(find.text('3,000 ل.س'), findsNWidgets(2), reason: 'header and advance row');
    expect(find.text('7,500 ل.س'), findsOneWidget, reason: 'left for the institute');
    await shoot(tester, 'pay-advance');
    await close(tester);
  });

  testWidgets('no price yet: not «0», and no progress bar', (tester) async {
    await payment(tester, _payment(due: 0), 'ar', 360, 1);
    expect(find.text('price_on_request'.tr), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await close(tester);
  });

  testWidgets('online course: no address and no map', (tester) async {
    await payment(tester, _payment(), 'ar', 360, 1, course: _course(type: 'online'));
    expect(find.text('payment_online_direct'.tr), findsOneWidget);
    expect(find.text('contact_map'.tr), findsNothing);
    expect(find.text('contact_whatsapp'.tr), findsOneWidget);
    await close(tester);
  });

  testWidgets('paid: no transfer steps and no submit button', (tester) async {
    await payment(tester, _payment(paid: 10500, shamcash: _shamcash), 'ar', 360, 1);
    expect(find.text('payment_fully_paid'.tr), findsOneWidget);
    expect(find.text('payment_submit'.tr), findsNothing);
    await shoot(tester, 'pay-paid');
    await close(tester);
  });

  testWidgets('after booking: the payment page gets the full course', (tester) async {
    Get.locale = const Locale('ar');
    await registerFakes(loggedIn: true, locale: 'ar');
    fakePaymentJson = _payment();
    Get.routing.args = (
      enrollment: EnrollmentModel.fromJson({'id': 42, 'status': 'pending', 'payment_status': 'unpaid', 'course_id': 7}),
      course: CourseModel.fromJson(_course()),
    );
    final c = Get.put(PaymentController());
    expect((c.enrollmentId, c.courseId, c.course?.id), (42, 7, 7));
    await show(tester, const PaymentView(), 'ar', 360, 1);
    expect(find.byType(CourseThumb), findsOneWidget);
    await close(tester);
  });
}
