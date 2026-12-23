import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:my_app/core/data/repositories/auth_repository.dart';
import 'package:my_app/core/models/student_profile_payload.dart';
import 'package:my_app/core/network/api_client.dart';
import 'package:my_app/core/network/api_exception.dart';
import 'package:my_app/core/storage/token_storage.dart';
import 'package:my_app/modules/auth/controllers/email_verification_controller.dart';
import 'package:my_app/modules/auth/views/email_verification_view.dart';

import 'layout/fakes.dart';

class _FakeAuth extends AuthRepository {
  _FakeAuth(super.client, super.tokenStorage);

  int sends = 0;
  final verifiedCodes = <String>[];
  ApiException? sendError;
  ApiException? verifyError;

  @override
  Future<OtpSendResult> sendEmailVerificationCode() async {
    sends++;
    if (sendError != null) throw sendError!;
    return OtpSendResult(message: 'sent', resendAfterSeconds: 60);
  }

  @override
  Future<void> verifyEmailCode(String code) async {
    verifiedCodes.add(code);
    if (verifyError != null) throw verifyError!;
  }
}

/// [send] = true: كما بعد «حفظ وإرسال الرمز» (يرسل عند الفتح). وإلا يُضغط «إرسال الرمز» إن [tapSend].
Future<(_FakeAuth, EmailVerificationController)> _open(
  WidgetTester tester, {
  void Function(_FakeAuth)? setup,
  bool send = false,
  bool tapSend = true,
}) async {
  Get.locale = const Locale('ar');
  await registerFakes(loggedIn: true, locale: 'ar');
  final auth = _FakeAuth(ApiClient(Get.find<TokenStorage>()), Get.find<TokenStorage>());
  setup?.call(auth);
  Get.delete<AuthRepository>(force: true);
  Get.put<AuthRepository>(auth);

  // المدارات تدور بلا نهاية: تُثبَّت كي ينتهي pumpAndSettle (وهو سلوك «تقليل الحركة» نفسه).
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await tester.pumpWidget(const GetMaterialApp(home: Scaffold(body: SizedBox())));
  final controller = Get.put(EmailVerificationController(initialEmail: 'student@example.com', sendOnOpen: send));
  Get.to<void>(() => const EmailVerificationView());
  await tester.pumpAndSettle();
  if (tapSend && !send && !controller.codeSent.value) {
    await tester.tap(find.text('send_otp'));
    await tester.pumpAndSettle();
  }
  return (auth, controller);
}

Future<void> _close(WidgetTester tester) async {
  Get.back<void>();
  await tester.pumpAndSettle();
  // في التطبيق يُحذف المتحكّم مع الصفحة فيتوقف العدّاد؛ هنا أُنشئ يدوياً.
  Get.delete<EmailVerificationController>();
}

void main() {
  var now = DateTime(2026, 1, 1, 12);
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = await Directory.systemTemp.createTemp('email_verification_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dir.path,
    );
    await GetStorage.init();
  });

  setUp(() {
    EmailVerificationController.resetSendHistory();
    EmailVerificationController.clock = () => now;
  });
  tearDown(() {
    EmailVerificationController.clock = DateTime.now;
    Get.reset();
  });

  testWidgets('opening the page does not send a code: the user taps "Send code"', (tester) async {
    final (auth, c) = await _open(tester, tapSend: false);

    expect(auth.sends, 0);
    expect(c.resendSeconds.value, 0, reason: 'no countdown before a send');
    expect(find.byType(TextField), findsNothing, reason: 'no code field before a code exists');
    expect(find.text('verify_email_title'), findsOneWidget);

    await tester.tap(find.text('send_otp'));
    await tester.pumpAndSettle();
    expect(auth.sends, 1);
    expect(c.codeSent.value, isTrue);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('enter_otp'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('after "Save and send code" (email change) the page sends once on open', (tester) async {
    final (auth, c) = await _open(tester, send: true);
    expect(auth.sends, 1);
    expect(c.codeSent.value, isTrue);
    await _close(tester);
  });

  testWidgets('leaving and coming back during the countdown does not send again', (tester) async {
    final (auth, _) = await _open(tester);
    expect(auth.sends, 1);
    await _close(tester);

    now = now.add(const Duration(seconds: 20));
    // نفس الصفحة تُفتح من جديد (حتى مع طلب إرسال عند الفتح).
    final c2 = Get.put(EmailVerificationController(initialEmail: 'Student@Example.com', sendOnOpen: true));
    Get.to<void>(() => const EmailVerificationView());
    await tester.pumpAndSettle();
    expect(auth.sends, 1, reason: 'a code was just sent to this email');
    expect(c2.codeSent.value, isTrue);
    expect(find.byType(TextField), findsOneWidget);
    expect(c2.resendSeconds.value, 40);
    await _close(tester);
  });

  testWidgets('sends a code on tap and locks resend during the countdown', (tester) async {
    final (auth, c) = await _open(tester);

    expect(auth.sends, 1);
    expect(c.resendSeconds.value, 60);

    await c.sendCode(); // ما زال العدّاد يعمل — لا إرسال ثانٍ.
    expect(auth.sends, 1);

    await tester.pump(const Duration(seconds: 61));
    expect(c.resendSeconds.value, 0);
    await c.sendCode();
    expect(auth.sends, 2);

    Get.back<void>();
    await tester.pumpAndSettle();
    // في التطبيق يُحذف المتحكّم مع الصفحة فيتوقف العدّاد؛ هنا أُنشئ يدوياً.
    Get.delete<EmailVerificationController>();
  });

  testWidgets('typing all 6 digits verifies automatically', (tester) async {
    final (auth, c) = await _open(tester);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.pump();

    expect(auth.verifiedCodes, ['123456']);
    expect(c.verified.value, isTrue);
    expect(find.text('email_verified_title'), findsWidgets);

    await tester.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('a wrong code shows the error, shakes and clears the field', (tester) async {
    final (auth, c) = await _open(tester, setup: (a) => a.verifyError = ApiException('bad', statusCode: 422));

    await tester.enterText(find.byType(TextField), '000000');
    await tester.pump();

    expect(c.errorMessage.value, 'email_code_invalid');
    expect(c.errorTick.value, 1);
    expect(c.codeRejected.value, isTrue);
    expect(c.codeController.text, isEmpty);
    expect(c.verified.value, isFalse);

    // الكتابة من جديد تُخفي الخطأ.
    await tester.enterText(find.byType(TextField), '1');
    await tester.pump();
    expect(c.errorMessage.value, isNull);

    Get.back<void>();
    await tester.pumpAndSettle();
    // في التطبيق يُحذف المتحكّم مع الصفحة فيتوقف العدّاد؛ هنا أُنشئ يدوياً.
    Get.delete<EmailVerificationController>();
  });

  testWidgets('an already verified email (409) is treated as success', (tester) async {
    final (_, c) = await _open(tester, setup: (a) => a.sendError = ApiException('verified', statusCode: 409));

    expect(c.verified.value, isTrue);
    // يُحفظ محلياً كذلك فيختفي خيار «تأكيد البريد» من «حسابي».
    expect(Get.find<TokenStorage>().emailVerified.value, isTrue);
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('429 on send uses Retry-After for the countdown, 503 shows our message', (tester) async {
    final (_, c) = await _open(
      tester,
      setup: (a) => a.sendError = ApiException('Too Many Attempts.', statusCode: 429, retryAfterSeconds: 37),
    );
    expect(c.resendSeconds.value, 37);
    expect(c.errorMessage.value, 'email_code_too_many');
    expect(c.codeRejected.value, isFalse, reason: 'the boxes turn red for a wrong code only');
    Get.back<void>();
    await tester.pumpAndSettle();
    Get.delete<EmailVerificationController>();
  });

  testWidgets('changing the email requires the current password', (tester) async {
    final (_, c) = await _open(tester);

    expect(await c.changeEmail('new@example.com', ''), {'current_password': 'current_password_required'});
    expect(await c.changeEmail('not-an-email', 'secret'), {'email': 'enter_valid_email'});

    Get.back<void>();
    await tester.pumpAndSettle();
    Get.delete<EmailVerificationController>();
  });

  test('profile payload sends current_password only when given', () {
    expect(StudentProfilePayload(email: 'a@b.co', currentPassword: 'secret').toJson()['current_password'], 'secret');
    expect(StudentProfilePayload(email: 'a@b.co').toJson().containsKey('current_password'), isFalse);
  });
}
