import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:get_storage/get_storage.dart';
import 'package:my_app/core/data/repositories/auth_repository.dart';
import 'package:my_app/core/network/api_exception.dart';
import 'package:my_app/modules/auth/controllers/phone_verification_controller.dart';
import 'package:my_app/modules/auth/views/phone_verification_view.dart';
import 'package:my_app/theme/app_colors.dart';
import 'package:my_app/widgets/otp_code_field.dart';

import 'layout/fakes.dart';
import 'layout/layout_harness.dart';

/// شاشة تأكيد الرقم: الرمز الخاطئ يظهر على الخانات نفسها، وزر الرجوع لا يُخرج من الحساب بلا سؤال،
/// ولا فيض على الشاشات الصغيرة مع لوحة المفاتيح.
class _Repo extends AuthRepository {
  _Repo(super.client, super.tokenStorage);

  int verifies = 0;

  @override
  Future<Map<String, dynamic>?> verifyMobileCode(String code) async {
    verifies++;
    throw ApiException('الرمز غير صحيح', statusCode: 422);
  }
}

void main() {
  late _Repo repo;
  var loggedOut = 0;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = await Directory.systemTemp.createTemp('phone_verification_view_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dir.path,
    );
    await GetStorage.init();
    await loadAuditFonts();
  });
  tearDown(Get.reset);

  final boundary = GlobalKey();

  Future<PhoneVerificationController> open(
    WidgetTester tester, {
    Size size = const Size(360, 640),
    double keyboard = 0,
    double scale = 1,
    String locale = 'ar',
    bool mandatory = true,
    int step = 1,
    int seconds = 12,
  }) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = size * 2;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 2);
    addTearDown(tester.view.reset);
    loggedOut = 0;
    late PhoneVerificationController c;
    await tester.runAsync(() async {
      final tokens = await registerFakes(loggedIn: true, locale: locale);
      replaceFake<AuthRepository>(repo = _Repo(Get.find(), tokens));
      // بلا رقم: لا إرسال تلقائي عند الفتح — كل حالة تُضبط هنا.
      tokens.userPhone.value = null;
      c = Get.put(PhoneVerificationController(mandatory: mandatory, onLogout: () => loggedOut++, onUseEmail: () {}));
      tokens.userPhone.value = '0912345678';
    });
    c.step.value = step;
    c.resendSeconds.value = seconds;
    await tester.pumpWidget(
      auditApp(child: const SizedBox.shrink(), locale: locale, scale: scale, boundaryKey: boundary),
    );
    // كصفحة مستقلة: إطار الفحص Scaffold يستهلك مساحة لوحة المفاتيح قبلها.
    unawaited(Get.to<void>(() => const PhoneVerificationView(), transition: Transition.noTransition));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return c;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (layoutDumpDir.isEmpty) return;
    await tester.runAsync(() async {
      final image = await (boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(
        pixelRatio: 2,
      );
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$layoutDumpDir/$name.png').writeAsBytes(png!.buffer.asUint8List());
    });
  }

  testWidgets('a wrong code turns the boxes red, and going back to them starts empty', (tester) async {
    final c = await open(tester, size: const Size(390, 800));
    expect(find.textContaining('0912 345 678', findRichText: true), findsOneWidget);
    c.otpController.text = '482715';
    await tester.pump();
    await shot(tester, 'code');
    await tester.tap(find.text('تأكيد الرمز'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    OtpCodeField field() => tester.widget(find.byType(OtpCodeField));
    expect(repo.verifies, 1);
    expect(find.text('الرمز غير صحيح'), findsOneWidget);
    expect(field().hasError, isTrue);
    expect(c.otpController.text, '482715');
    await shot(tester, 'wrong');

    await tester.tap(find.byType(OtpCodeField));
    await tester.pump(const Duration(milliseconds: 300));
    expect(c.otpController.text, isEmpty);
    expect(field().hasError, isFalse);
    expect(find.text('الرمز غير صحيح'), findsNothing);
    await close(tester);
  });

  testWidgets('an incomplete code is not sent', (tester) async {
    final c = await open(tester);
    c.otpController.text = '482';
    await tester.tap(find.text('تأكيد الرمز'));
    await tester.pump(const Duration(seconds: 1));
    expect(repo.verifies, 0);
    expect(find.text('أدخل رمز التحقق كاملاً'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the back button asks before logging out', (tester) async {
    await open(tester);
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('إلغاء'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(loggedOut, 0);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(TextButton, 'تسجيل الخروج'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(loggedOut, 1);
    await close(tester);
  });

  testWidgets('with the keyboard open the boxes and the button stay above it', (tester) async {
    final c = await open(tester, keyboard: 260);
    c.otpController.text = '482';
    c.codeFocus.requestFocus();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getBottomLeft(find.byType(OtpCodeField)).dy, lessThan(380));
    expect(tester.getBottomLeft(find.text('تأكيد الرمز')).dy, lessThan(380));
    await tester.pump(const Duration(milliseconds: 300));
    final next = tester
        .widgetList<AnimatedContainer>(
          find.descendant(of: find.byType(OtpCodeField), matching: find.byType(AnimatedContainer)),
        )
        .elementAt(3);
    expect(((next.decoration! as BoxDecoration).border! as Border).top.color, AppColors.primary);
    await shot(tester, 'typing');
    await close(tester);
  });

  testWidgets('no overflow on any phone, language, text size or step', (tester) async {
    for (final size in const [Size(320, 568), Size(360, 640), Size(411, 914), Size(844, 390), Size(768, 1024)]) {
      for (final locale in ['ar', 'en']) {
        for (final scale in [1.0, 1.3]) {
          for (final step in [0, 1]) {
            await open(tester, size: size, locale: locale, scale: scale, step: step, mandatory: step == 1);
            expect(tester.takeException(), isNull, reason: '$size $locale $scale step $step');
            final squeezed = inspectText(tester).where((i) => i.$1 == 'squeezed-text');
            expect(squeezed, isEmpty, reason: '$size $locale $scale step $step');
            if (size.width == 360 && scale == 1) await shot(tester, 'small-$locale-$step');
            await close(tester);
            Get.reset();
          }
        }
      }
    }
  });

  testWidgets('the wrong-code colour is the app danger colour', (tester) async {
    final c = await open(tester);
    c.codeRejected.value = true;
    await tester.pump(const Duration(milliseconds: 300));
    final box = tester.widget<AnimatedContainer>(
      find.descendant(of: find.byType(OtpCodeField), matching: find.byType(AnimatedContainer)).first,
    );
    expect(((box.decoration! as BoxDecoration).border! as Border).top.color, AppColors.danger);
    await close(tester);
  });

  test('the number is grouped for reading; other formats stay as they are', () {
    expect(formatPhoneForDisplay('0912345678'), '0912 345 678');
    expect(formatPhoneForDisplay('+963912345678'), '+963912345678');
    expect(formatPhoneForDisplay(''), '');
  });
}
