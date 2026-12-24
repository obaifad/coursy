import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/modules/auth/controllers/auth_controller.dart';
import 'package:my_app/modules/auth/views/register_view.dart';
import 'package:my_app/modules/auth/widgets/change_email_sheet.dart';
import 'package:my_app/modules/payment/controllers/payment_controller.dart';
import 'package:my_app/modules/payment/views/payment_view.dart';

import 'layout/fakes.dart';
import 'layout/layout_harness.dart';

/// لوحة المفاتيح العربية تكتب ٠١٢: كانت الحقول الرقمية ترمي هذه الأرقام فيبقى الحقل فارغاً.
void main() {
  setUpAll(loadAuditFonts);
  tearDown(Get.reset);

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(auditApp(child: child, locale: 'ar', scale: 1, boundaryKey: GlobalKey()));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
  }

  Finder field(TextEditingController controller) =>
      find.byWidgetPredicate((w) => w is EditableText && w.controller == controller);

  testWidgets('payment transaction number', (tester) async {
    await registerFakes(loggedIn: true, locale: 'ar');
    const shamcash = {
      'available': true,
      'account_name': 'معهد مسار للتدريب والتطوير المهني',
      'address': 'SC-ADDRESS-123456789ABCDEF',
      'qr_payload': 'shamcash://pay/SC-ADDRESS-123456789ABCDEF',
    };
    const base = {
      'enrollment_id': 42,
      'payment_status': 'unpaid',
      'currency': 'SYP',
      'amount_due': 1250000,
      'advance_amount': 300000,
      'amount_paid': 0,
      'amount_remaining': 1250000,
      'advance_remaining': 300000,
      'shamcash': shamcash,
      'payments': [],
    };
    fakePaymentJson = base;
    final c = Get.put(PaymentController(enrollmentId: 42));
    await pump(tester, const PaymentView());
    await tester.enterText(field(c.transactionController), '١٢٣ ۴۵٦٧');
    expect(c.transactionController.text, '1234567');
  });

  testWidgets('register phone', (tester) async {
    await registerFakes(loggedIn: false, locale: 'ar');
    final c = Get.isRegistered<AuthController>() ? Get.find<AuthController>() : Get.put(AuthController());
    await pump(tester, const RegisterView());
    await tester.enterText(field(c.phoneController), '٠٩٣٣١٢٣٤٥٦');
    expect(c.phoneController.text, '0933123456');
  });

  testWidgets('change number sheet', (tester) async {
    await registerFakes(loggedIn: true, locale: 'ar');
    await pump(
      tester,
      Scaffold(
        body: ChangeEmailSheet(initialEmail: '', isPhone: true, onSubmit: (_, __) async => null),
      ),
    );
    await tester.enterText(find.byType(EditableText).first, '٠٩٣٣١٢٣٤٥٦');
    expect(tester.widget<EditableText>(find.byType(EditableText).first).controller.text, '0933123456');
  });
}
