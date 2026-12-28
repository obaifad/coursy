import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:get_storage/get_storage.dart';
import 'package:my_app/modules/auth/controllers/email_verification_controller.dart';
import 'package:my_app/modules/auth/views/email_verification_view.dart';
import 'package:my_app/modules/auth/widgets/verification_orbit.dart';
import 'package:my_app/modules/auth/widgets/verification_page.dart';
import 'package:my_app/widgets/app_dialog.dart';
import 'package:my_app/widgets/otp_code_field.dart';

import 'layout/fakes.dart';
import 'layout/layout_harness.dart';

/// شاشة تأكيد البريد بقالب شاشة تأكيد الرقم: لا فيض على أي هاتف، والخروج الإجباري يُسأل عنه.
void main() {
  var loggedOut = 0;
  final boundary = GlobalKey();

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = await Directory.systemTemp.createTemp('email_verification_view_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dir.path,
    );
    await GetStorage.init();
    await loadAuditFonts();
  });
  setUp(EmailVerificationController.resetSendHistory);
  tearDown(Get.reset);

  Future<EmailVerificationController> open(
    WidgetTester tester, {
    Size size = const Size(360, 640),
    double keyboard = 0,
    double scale = 1,
    String locale = 'ar',
    bool mandatory = true,
    bool codeStep = true,
    String email = 'student@example.com',
  }) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = size * 2;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 2);
    addTearDown(tester.view.reset);
    loggedOut = 0;
    late EmailVerificationController c;
    await tester.runAsync(() async {
      await registerFakes(loggedIn: true, locale: locale);
      c = Get.put(EmailVerificationController(initialEmail: email, mandatory: mandatory, onLogout: () => loggedOut++));
    });
    c.codeSent.value = codeStep;
    c.resendSeconds.value = codeStep ? 12 : 0;
    await tester.pumpWidget(
      auditApp(child: const SizedBox.shrink(), locale: locale, scale: scale, boundaryKey: boundary),
    );
    unawaited(Get.to<void>(() => const EmailVerificationView(), transition: Transition.noTransition));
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
      await File('$layoutDumpDir/email-$name.png').writeAsBytes(png!.buffer.asUint8List());
    });
  }

  testWidgets('same page as the phone, with an envelope and the email', (tester) async {
    final c = await open(tester, size: const Size(390, 800), codeStep: false, mandatory: false);
    expect(find.byType(VerificationPage), findsOneWidget);
    expect(tester.widget<VerificationOrbit>(find.byType(VerificationOrbit)).glyph, VerificationGlyph.mail);
    expect(find.textContaining('student@example.com', findRichText: true), findsOneWidget);
    expect(find.text('الخطوة 1 من 2'), findsOneWidget);
    await shot(tester, 'send');
    c.codeSent.value = true;
    c.resendSeconds.value = 48;
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('الخطوة 2 من 2'), findsOneWidget);
    expect(find.byType(OtpCodeField), findsOneWidget);
    await shot(tester, 'code');
    c.errorMessage.value = 'email_code_invalid'.tr;
    c.codeRejected.value = true;
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<OtpCodeField>(find.byType(OtpCodeField)).hasError, isTrue);
    await shot(tester, 'wrong');
    c.verified.value = true;
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<VerificationOrbit>(find.byType(VerificationOrbit)).glyph, VerificationGlyph.done);
    expect(find.text('تم تأكيد بريدك'), findsOneWidget);
    expect(find.byType(OtpCodeField), findsNothing);
    await shot(tester, 'done');
    await close(tester);
  });

  testWidgets('mandatory: both ways out ask before logging out', (tester) async {
    await open(tester);
    expect(find.text('تخطي الآن'), findsNothing);
    for (final exit in [find.byIcon(Icons.arrow_back_rounded), find.text('تسجيل الخروج')]) {
      await tester.tap(exit);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('البقاء'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(loggedOut, 0);
    }
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.descendant(of: find.byType(AppDialog), matching: find.byType(FilledButton)));
    await tester.pump(const Duration(milliseconds: 400));
    expect(loggedOut, 1);
    await close(tester);
  });

  testWidgets('with the keyboard open the boxes and the button stay above it', (tester) async {
    await open(tester, keyboard: 260);
    expect(tester.getBottomLeft(find.byType(OtpCodeField)).dy, lessThan(380));
    expect(tester.getBottomLeft(find.text('تأكيد الرمز')).dy, lessThan(380));
    await close(tester);
  });

  testWidgets('no overflow on any phone, language, text size or step, even with a long email', (tester) async {
    for (final size in const [Size(320, 568), Size(360, 640), Size(411, 914), Size(844, 390), Size(768, 1024)]) {
      for (final locale in ['ar', 'en']) {
        for (final scale in [1.0, 1.3]) {
          for (final codeStep in [false, true]) {
            await open(
              tester,
              size: size,
              locale: locale,
              scale: scale,
              codeStep: codeStep,
              mandatory: codeStep,
              email: 'student.with.a.long.address@university-domain.edu.sy',
            );
            expect(tester.takeException(), isNull, reason: '$size $locale $scale $codeStep');
            final squeezed = inspectText(tester).where((i) => i.$1 == 'squeezed-text');
            expect(squeezed, isEmpty, reason: '$size $locale $scale $codeStep');
            await close(tester);
            Get.reset();
            EmailVerificationController.resetSendHistory();
          }
        }
      }
    }
  });
}
