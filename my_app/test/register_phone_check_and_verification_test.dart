import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:get_storage/get_storage.dart';
import 'package:my_app/core/config/app_flags.dart';
import 'package:my_app/core/data/repositories/auth_repository.dart';
import 'package:my_app/core/data/repositories/profile_repository.dart';
import 'package:my_app/core/navigation/app_navigation.dart';
import 'package:my_app/core/navigation/push_navigation.dart';
import 'package:my_app/core/network/api_client.dart';
import 'package:my_app/core/network/api_exception.dart';
import 'package:my_app/core/network/json_parser.dart';
import 'package:my_app/core/storage/token_storage.dart';
import 'package:my_app/core/storage/verification_send_log.dart';
import 'package:my_app/modules/auth/controllers/account_verification_controller.dart';
import 'package:my_app/modules/auth/controllers/auth_controller.dart';
import 'package:my_app/modules/auth/controllers/email_verification_controller.dart';
import 'package:my_app/modules/auth/views/account_verification_view.dart';
import 'package:my_app/modules/auth/views/email_verification_view.dart';
import 'package:my_app/modules/auth/views/phone_verification_view.dart';
import 'package:my_app/modules/auth/views/register_view.dart';
import 'package:my_app/modules/root/views/root_view.dart';
import 'package:my_app/routes/app_pages.dart';
import 'package:my_app/routes/app_routes.dart';

import 'layout/fakes.dart';

/// 1) رقم مستخدم يظهر في الخطوة الأولى نفسها. 2) لا رئيسية لحساب جديد قبل رمز التحقق، حتى بعد إعادة الفتح.
const _taken = 'This phone number is already used by another account.';

/// يتصرف كخادم coursy.sy: تسجيل ناقص = 422 لكل الحقول الناقصة، والمستخدم الجديد غير مؤكد.
class _Server implements HttpClientAdapter {
  String? email;
  String? emailVerifiedAt;
  String? phoneVerifiedAt;
  String phone = '0933123456';
  String createdAt = '2026-12-22T10:00:00.000000Z';
  bool sms = false;
  bool phoneTaken = false;
  int? checkStatus;
  int? sendStatus;
  bool offline = false;
  Completer<void>? gate;
  final requests = <RequestOptions>[];

  int sends(String channel) => requests.where((r) => r.path == '/student/$channel-verification/send').length;

  Map<String, dynamic> get user => {
    'id': 7,
    'first_name': 'أحمد',
    'last_name': 'علي',
    'phone': phone,
    'phone_verified_at': phoneVerifiedAt,
    'email': email,
    'email_verified_at': emailVerifiedAt,
    'created_at': createdAt,
  };

  (int, Object) _reply(RequestOptions o) {
    final data = o.data is Map ? o.data as Map : const {};
    switch (o.path) {
      case '/student/register':
        if (data.containsKey('password')) return (201, {'access_token': 'new-token', 'user': user});
        if (checkStatus != null) return (checkStatus!, {'message': 'Too Many Attempts.'});
        return (
          422,
          {
            'message': 'The first name field is required.',
            'errors': {
              'first_name': ['The first name field is required.'],
              'password': ['The password field is required.'],
              if (phoneTaken) 'phone': [_taken],
            },
          },
        );
      case '/student/login':
        return (200, {'access_token': 'login-token', 'user': user});
      case '/student/me':
        return (200, {'user': user, 'phone_verification_available': sms});
      case '/student/profile':
        if (data['current_password'] != 'abcdef') {
          return (
            422,
            {
              'message': 'x',
              'errors': {
                'current_password': ['The password is incorrect.'],
              },
            },
          );
        }
        if (data['phone'] != null && phoneTaken) {
          return (
            422,
            {
              'message': _taken,
              'errors': {
                'phone': [_taken],
              },
            },
          );
        }
        phone = data['phone'] as String? ?? phone;
        email = data['email'] as String? ?? email;
        return (200, {'user': user});
      case '/student/email-verification/verify':
        emailVerifiedAt = '2026-12-22T10:05:00.000000Z';
        return (200, {'message': 'ok', 'data': user});
      default:
        if (sendStatus != null && o.path.endsWith('-verification/send')) return (sendStatus!, {'message': 'x'});
        return (200, {'message': 'ok', 'resend_after_seconds': 60});
    }
  }

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    requests.add(o);
    if (offline) throw const SocketException('offline');
    if (gate != null) await gate!.future;
    final (status, body) = _reply(o);
    return ResponseBody.fromBytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<(_Server, TokenStorage)> _setup() async {
  final tokens = await registerFakes(loggedIn: false, locale: 'ar');
  final client = Get.find<ApiClient>();
  final server = _Server();
  client.dio.httpClientAdapter = server;
  replaceFake<AuthRepository>(AuthRepository(client, tokens));
  replaceFake<ProfileRepository>(ProfileRepository(client, tokens));
  return (server, tokens);
}

AuthController _fillStepOne() {
  final c = Get.put(AuthController());
  c.firstNameController.text = 'أحمد';
  c.lastNameController.text = 'علي';
  c.phoneController.text = '0933123456';
  return c;
}

void main() {
  late Directory dir;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    dir = await Directory.systemTemp.createTemp('register_verification_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dir.path,
    );
    await GetStorage.init();
  });
  setUp(() {
    Get.locale = const Locale('ar');
    EmailVerificationController.resetSendHistory();
  });
  tearDown(Get.reset);

  group('phone already used', () {
    test('is reported on the phone step and blocks "Next"', () async {
      final (server, _) = await _setup();
      server.phoneTaken = true;
      final c = _fillStepOne();

      await c.nextRegisterStep();

      expect(c.registerStep.value, 0);
      expect(c.registerFieldErrors['phone'], _taken);
      expect(c.registerFieldErrors.keys, ['phone'], reason: 'fields left out on purpose are not the user\'s errors');
    });

    test('the check can never create an account: no name and no password are sent', () async {
      final (server, _) = await _setup();
      await _fillStepOne().nextRegisterStep();
      expect(server.requests.single.data, {'phone': '0933123456'});
    });

    test('a free number moves on, and correcting a taken one works', () async {
      final (server, _) = await _setup();
      server.phoneTaken = true;
      final c = _fillStepOne();
      await c.nextRegisterStep();
      server.phoneTaken = false;
      c.phoneController.text = '0933123457';
      expect(c.registerFieldErrors.containsKey('phone'), isFalse);
      await c.nextRegisterStep();
      expect(c.registerStep.value, 1);
    });

    test('rate limit does not block sign-up; no connection does', () async {
      final (server, _) = await _setup();
      final repo = Get.find<AuthRepository>();
      server.checkStatus = 429;
      expect(await repo.checkRegisterIdentity(phone: '0933123456'), isEmpty);
      server.offline = true;
      await expectLater(
        repo.checkRegisterIdentity(phone: '0933123456'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', isNull)),
      );
    });

    test('a number edited during the check does not move on, and double taps send once', () async {
      final (server, _) = await _setup();
      server.gate = Completer<void>();
      final c = _fillStepOne();
      final next = c.nextRegisterStep();
      unawaited(c.nextRegisterStep());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      c.phoneController.text = '0999999999';
      server.gate!.complete();
      await next;
      expect(server.requests.length, 1);
      expect(c.registerStep.value, 0);
    });

    testWidgets('the message is shown on the register screen', (tester) async {
      _phoneScreen(tester);
      late _Server server;
      await tester.runAsync(() async => server = (await _setup()).$1);
      server.phoneTaken = true;
      final c = _fillStepOne();
      await tester.pumpWidget(const GetMaterialApp(home: RegisterView()));
      await tester.runAsync(c.nextRegisterStep);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.byWidgetPredicate((w) => w is InputDecorator && w.decoration.errorText == _taken),
        findsOneWidget,
        reason: 'inline, under the phone field',
      );
    });
  });

  group('who has to verify', () {
    final since = AppFlags.verificationRequiredSince;
    Map<String, dynamic> user(String created, {String? phone, String? email}) => {
      'email': 'a@b.co',
      'created_at': created,
      'phone_verified_at': phone,
      'email_verified_at': email,
    };

    test('new unverified accounts only', () {
      expect(requiresVerification(user('2026-12-22T00:00:00.000000Z'), since: since), isTrue);
      expect(requiresVerification(user('2026-12-21T23:59:59.000000Z'), since: since), isFalse, reason: 'existing user');
      expect(requiresVerification(user('2027-01-01T00:00:00Z', phone: '2027-01-01'), since: since), isFalse);
      expect(requiresVerification(user('2027-01-01T00:00:00Z', email: '2027-01-01'), since: since), isFalse);
      expect(requiresVerification({'id': 1}, since: since), isFalse);
      expect(requiresVerification({'id': 1}, since: since, justRegistered: true), isTrue);
    });

    test('login: a new unverified account is held, an existing one is not', () async {
      final (server, tokens) = await _setup();
      await Get.find<AuthRepository>().login(login: '0933123456', password: 'abcdef');
      expect(tokens.verificationPending.value, isTrue, reason: 'reinstall, logout or another phone is no way around');

      await tokens.clearSession();
      expect(tokens.verificationPending.value, isFalse);
      server.createdAt = '2026-11-01T10:00:00.000000Z';
      await Get.find<AuthRepository>().login(login: '0933123456', password: 'abcdef');
      expect(tokens.verificationPending.value, isFalse);
    });

    test('closing and reopening the app keeps the hold until a code succeeds', () async {
      final (_, tokens) = await _setup();
      await tokens.saveSession(token: 't', studentId: 7, verificationRequired: true);

      final reopened = TokenStorage();
      await reopened.init();
      expect(reopened.isLoggedIn, isTrue);
      expect(reopened.verificationPending.value, isTrue);

      await reopened.saveEmailVerified(true);
      final again = TokenStorage();
      await again.init();
      expect(again.verificationPending.value, isFalse);
    });
  });

  group('Home stays closed until the code is accepted', () {
    /// يسجّل حساباً عبر المتحكم نفسه (كضغطة «إنشاء الحساب») فوق مسارات التطبيق الحقيقية.
    Future<(_Server, TokenStorage)> register(WidgetTester tester, {String? email, bool sms = false}) async {
      _phoneScreen(tester);
      late _Server server;
      late TokenStorage tokens;
      await tester.runAsync(() async => (server, tokens) = await _setup());
      server
        ..email = email
        ..sms = sms;
      await tester.pumpWidget(GetMaterialApp(getPages: AppPages.pages, initialRoute: AppRoutes.register));
      await tester.pump();
      final c = Get.find<AuthController>();
      c.firstNameController.text = 'أحمد';
      c.lastNameController.text = 'علي';
      c.phoneController.text = '0933123456';
      c.emailController.text = email ?? '';
      c.registerPasswordController.text = 'abcdef';
      c.confirmPasswordController.text = 'abcdef';
      c.acceptedTerms.value = true;
      c.cities.clear();
      await tester.runAsync(c.submitRegister);
      await _settle(tester);
      return (server, tokens);
    }

    testWidgets('sign-up with an email: code screen without "skip", then Home', (tester) async {
      final (server, tokens) = await register(tester, email: 'a@b.co');
      expect(server.sends('email'), 1, reason: 'sent on opening, without a tap');
      expect(find.text('enter_otp'), findsOneWidget);
      expect(find.text('send_otp'), findsNothing);

      expect(tokens.isLoggedIn, isTrue);
      expect(Get.currentRoute, AppRoutes.accountVerification);
      expect(find.byType(EmailVerificationView), findsOneWidget);
      expect(find.byType(RootView), findsNothing);
      expect(find.text('skip_for_now'), findsNothing);
      expect(find.text('logout'), findsOneWidget);

      // أي طريق آخر إلى الرئيسية أو صفحة إشعار يبقى مغلقاً.
      AppNavigation.goToRoot(tab: 3);
      PushNavigation.openFromMessageData({'course_id': 5});
      await _settle(tester);
      expect(Get.currentRoute, AppRoutes.accountVerification);

      final otp = Get.find<EmailVerificationController>();
      otp.codeController.text = '123456';
      await _settle(tester);
      await tester.pump(const Duration(seconds: 2));
      await _settle(tester);
      expect(tokens.verificationPending.value, isFalse);
      expect(Get.currentRoute, AppRoutes.root);
      await _unmount(tester);
    });

    testWidgets('sign-up without an email while SMS is off: asks for an email, then sends the code', (tester) async {
      final (server, _) = await register(tester);
      expect(find.byType(AccountVerificationView), findsOneWidget);
      expect(find.text('verify_account_add_email'), findsOneWidget);
      expect(find.byType(RootView), findsNothing);

      final gate = Get.find<AccountVerificationController>();
      await tester.runAsync(() => gate.addEmail('new@b.co', 'abcdef'));
      await _settle(tester);
      expect(gate.channel.value, VerificationChannel.email);
      expect(server.requests.any((r) => r.path == '/student/email-verification/send'), isTrue);
      expect(find.byType(RootView), findsNothing);
      await _unmount(tester);
    });

    testWidgets('SMS on: the phone is verified, with email as the other way', (tester) async {
      final (server, _) = await register(tester, email: 'a@b.co', sms: true);
      expect(find.byType(PhoneVerificationView), findsOneWidget);
      expect(server.sends('mobile'), 1, reason: 'sent on opening, without a tap');
      expect(server.sends('email'), 0);
      expect(find.text('enter_otp'), findsOneWidget);
      expect(find.text('skip_for_now'), findsNothing);
      await tester.tap(find.text('verify_by_email_instead'));
      await _settle(tester);
      expect(server.sends('email'), 1);
      expect(find.byType(EmailVerificationView), findsOneWidget);
      await _unmount(tester);
    });

    testWidgets('SMS on: a mistyped number is corrected here and the code goes to the new one', (tester) async {
      final (server, tokens) = await register(tester, email: 'a@b.co', sms: true);
      int sends() => server.sends('mobile') - 1; // الأول أُرسل عند الفتح للرقم الخاطئ.

      Future<void> submit(String number, String password) async {
        // خلف الورقة حقل الرمز (الشاشة أرسلته عند الفتح): حقلا الورقة هما الأخيران.
        final fields = find.byType(TextField);
        final count = fields.evaluate().length;
        await tester.enterText(fields.at(count - 2), number);
        await tester.enterText(fields.at(count - 1), password);
        await tester.tap(find.text('save_and_send_code'));
        await _settle(tester);
      }

      Finder error(String text) => find.byWidgetPredicate((w) => w is InputDecorator && w.decoration.errorText == text);

      await tester.tap(find.text('change_number'));
      await _settle(tester);
      await submit('123', 'abcdef');
      expect(error('enter_valid_phone'), findsOneWidget);
      await submit('0944555666', 'wrong');
      expect(error('The password is incorrect.'), findsOneWidget);
      server.phoneTaken = true;
      await submit('0944555666', 'abcdef');
      expect(error(_taken), findsOneWidget);
      expect(tokens.userPhone.value, '0933123456');
      expect(sends(), 0);

      server.phoneTaken = false;
      await submit('0944555666', 'abcdef');
      await _settle(tester);
      expect(tokens.userPhone.value, '0944555666');
      expect(sends(), 1);
      expect(find.byType(RootView), findsNothing);
      expect(tokens.verificationPending.value, isTrue, reason: 'a new number is still unverified');
      expect(find.text('change_number'), findsOneWidget, reason: 'also offered on the code step');
      await _unmount(tester);
    });

    testWidgets('app reopened before the code: splash leads to the code screen', (tester) async {
      _phoneScreen(tester);
      await tester.runAsync(() async {
        final (server, tokens) = await _setup();
        server.email = 'a@b.co';
        await tokens.saveSession(token: 't', studentId: 7, verificationRequired: true);
      });
      await tester.pumpWidget(GetMaterialApp(getPages: AppPages.pages, initialRoute: AppRoutes.splash));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 200));
      await _settle(tester);
      expect(Get.currentRoute, AppRoutes.accountVerification);
      expect(find.byType(EmailVerificationView), findsOneWidget);
      expect(find.byType(RootView), findsNothing);
      await _unmount(tester);
    });

    for (final sms in [true, false]) {
      final channel = sms ? 'mobile' : 'email';
      testWidgets('$channel: reopened while the code is valid shows its field, no second code', (tester) async {
        _phoneScreen(tester);
        Future<_Server> reopen() async {
          late _Server server;
          await tester.runAsync(() async {
            final (s, tokens) = await _setup();
            server = s
              ..email = 'a@b.co'
              ..sms = sms;
            await tokens.saveSession(token: 't', phone: '0933123456', studentId: 7, verificationRequired: true);
          });
          await tester.pumpWidget(
            GetMaterialApp(key: UniqueKey(), getPages: AppPages.pages, initialRoute: AppRoutes.accountVerification),
          );
          await _settle(tester);
          return server;
        }

        Future<void> sentAgo(Duration age) async {
          await tester.runAsync(
            () => VerificationSendLog.record(
              sms ? 'phone' : 'email',
              sms ? '0933123456' : 'a@b.co',
              now: DateTime.now().subtract(age),
              resendAfterSeconds: 60,
            ),
          );
        }

        await sentAgo(const Duration(minutes: 3));
        final recent = await reopen();
        expect(recent.sends(channel), 0);
        expect(find.text('enter_otp'), findsOneWidget);
        await _unmount(tester);

        await sentAgo(const Duration(minutes: 11));
        final expired = await reopen();
        expect(expired.sends(channel), 1);
        await _unmount(tester);
      });
    }

    testWidgets('a code that could not be sent: the reason and a button to try again', (tester) async {
      _phoneScreen(tester);
      late _Server server;
      await tester.runAsync(() async {
        final (s, tokens) = await _setup();
        server = s
          ..email = 'a@b.co'
          ..sendStatus = 503;
        await tokens.saveSession(token: 't', studentId: 7, verificationRequired: true);
      });
      await tester.pumpWidget(GetMaterialApp(getPages: AppPages.pages, initialRoute: AppRoutes.accountVerification));
      await _settle(tester);
      expect(find.text('email_code_send_failed'), findsOneWidget);
      server.sendStatus = null;
      await tester.tap(find.text('send_otp'));
      await _settle(tester);
      expect(server.sends('email'), 2);
      expect(find.text('enter_otp'), findsOneWidget);
      await _unmount(tester);
    });

    testWidgets('reopened offline: retry, not Home', (tester) async {
      _phoneScreen(tester);
      late _Server server;
      await tester.runAsync(() async {
        final (s, tokens) = await _setup();
        server = s..offline = true;
        await tokens.saveSession(token: 't', studentId: 7, verificationRequired: true);
      });
      await tester.pumpWidget(GetMaterialApp(getPages: AppPages.pages, initialRoute: AppRoutes.accountVerification));
      await _settle(tester);
      expect(find.text('retry'), findsOneWidget);
      expect(find.byType(RootView), findsNothing);

      // تأكد الحساب من جهاز آخر: إعادة المحاولة تفتح الرئيسية.
      server
        ..offline = false
        ..phoneVerifiedAt = '2026-12-22T11:00:00.000000Z';
      await tester.tap(find.text('retry'));
      await _settle(tester);
      expect(Get.currentRoute, AppRoutes.root);
      await _unmount(tester);
    });
  });
}

void _phoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

/// الطلبات الوهمية تكتمل خارج ساعة الاختبار، ثم تُرسم النتيجة (لا pumpAndSettle: مؤشرات تدور بلا نهاية).
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 150));
  }
}

/// يُنهي العدّادات والتنبيهات قبل فحص المؤقتات المعلّقة.
Future<void> _unmount(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  // حركة إغلاق الإشعار تبدأ بعد انتهاء مدته.
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 500));
  }
  await tester.pumpWidget(const SizedBox());
  Get.reset();
  await tester.pump(const Duration(seconds: 6));
}
