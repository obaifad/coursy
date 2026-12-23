import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:my_app/core/data/repositories/auth_repository.dart';
import 'package:my_app/core/locale/app_translations.dart';
import 'package:my_app/core/network/api_client.dart';
import 'package:my_app/core/storage/token_storage.dart';
import 'package:my_app/core/utils/app_toast.dart';
import 'package:my_app/core/utils/password_strength.dart';
import 'package:my_app/core/utils/reset_identifier.dart';
import 'package:my_app/modules/auth/controllers/forgot_password_controller.dart';
import 'package:my_app/modules/auth/widgets/verification_page.dart';
import 'package:my_app/modules/profile/controllers/change_password_controller.dart';
import 'package:my_app/modules/profile/views/change_password_view.dart';
import 'package:my_app/modules/profile/views/profile_views.dart';
import 'package:my_app/routes/app_routes.dart';

import 'layout/fakes.dart';
import 'layout/layout_harness.dart';

typedef _Reply = (int, Object, Map<String, String>);

class _Server implements HttpClientAdapter {
  _Reply reply = (200, {'message': 'ok'}, const {});
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    requests.add(o);
    return ResponseBody.fromBytes(
      utf8.encode(jsonEncode(reply.$2)),
      reply.$1,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        for (final e in reply.$3.entries) e.key: [e.value],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  final boundary = GlobalKey();
  late _Server server;
  late TokenStorage tokens;

  setUpAll(loadAuditFonts);
  setUp(() => AppToast.onShow = (_, _, _) {});
  tearDown(() {
    AppToast.onShow = null;
    ApiClient.onUnauthorized = null;
    Get.reset();
  });

  Future<ChangePasswordController> open(WidgetTester tester) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(780, 1640);
    addTearDown(tester.view.reset);
    server = _Server();
    await tester.runAsync(() async {
      tokens = await registerFakes(loggedIn: true, locale: 'ar');
      final client = Get.find<ApiClient>();
      client.dio.httpClientAdapter = server;
      Get.delete<AuthRepository>(force: true);
      Get.put(AuthRepository(client, tokens));
    });
    final c = Get.put(ChangePasswordController());
    await tester.pumpWidget(auditApp(child: const SizedBox(), locale: 'ar', scale: 1, boundaryKey: boundary));
    Get.to<void>(() => const ChangePasswordView(), transition: Transition.noTransition);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return c;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> fill(WidgetTester tester, String current, String password, String confirm) async {
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), current);
    await tester.enterText(fields.at(1), password);
    await tester.enterText(fields.at(2), confirm);
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('حفظ كلمة المرور'));
    await settle(tester);
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (layoutDumpDir.isEmpty) return;
    await tester.runAsync(() async {
      final image = await (boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(
        pixelRatio: 2,
      );
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$layoutDumpDir/pw-$name.png').writeAsBytes(png!.buffer.asUint8List());
    });
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('saves, stays signed in and says so', (tester) async {
    final c = await open(tester);
    await shot(tester, 'empty');
    await fill(tester, 'old-pass', 'Damas2027!', 'Damas2027!');
    expect(c.strength.value, PasswordStrength.strong);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    await shot(tester, 'typed');
    await save(tester);

    expect(server.requests.single.path, '/student/password/change');
    expect(server.requests.single.data, {
      'current_password': 'old-pass',
      'password': 'Damas2027!',
      'password_confirmation': 'Damas2027!',
    });
    expect(find.text('تم تغيير كلمة المرور'), findsOneWidget);
    expect(tokens.isLoggedIn, isTrue);
    await tester.pump(const Duration(milliseconds: 400));
    await shot(tester, 'done');
    await tester.tap(find.text('تم'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.byType(VerificationPage), findsNothing);
    await close(tester);
  });

  testWidgets('a wrong current password shows under its field and keeps the rest', (tester) async {
    final c = await open(tester);
    server.reply = (
      422,
      {
        'message': 'x',
        'errors': {
          'current_password': ['كلمة المرور غير صحيحة.'],
        },
      },
      const {},
    );
    await fill(tester, 'guess', 'Damas2027!', 'Damas2027!');
    await save(tester);
    expect(find.text('كلمة المرور غير صحيحة.'), findsOneWidget);
    expect(c.passwordController.text, 'Damas2027!');
    await tester.pump(const Duration(milliseconds: 400));
    await shot(tester, 'wrong');
    await tester.enterText(find.byType(TextField).first, 'old-pass');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('كلمة المرور غير صحيحة.'), findsNothing);
    await close(tester);
  });

  testWidgets('mistakes are caught before asking the server', (tester) async {
    final c = await open(tester);
    await save(tester);
    expect(c.errors.keys, {'current_password', 'password', 'password_confirmation'});
    await fill(tester, 'same-pass', 'same-pass', 'same-pass');
    await save(tester);
    expect(c.errors.keys, ['password']);
    await fill(tester, 'old-pass', '12345', '12346');
    await save(tester);
    expect(c.errors.keys, {'password', 'password_confirmation'});
    expect(server.requests, isEmpty);
    await close(tester);
  });

  testWidgets('too many attempts and a lost session', (tester) async {
    final c = await open(tester);
    var expired = 0;
    ApiClient.onUnauthorized = () => expired++;
    await fill(tester, 'old-pass', 'Damas2027!', 'Damas2027!');
    server.reply = (429, {'message': 'Too Many Attempts.'}, const {'retry-after': '40'});
    await save(tester);
    expect(c.generalError.value, contains('40'));
    expect(expired, 0);
    server.reply = (401, {'message': 'Unauthenticated.'}, const {});
    await save(tester);
    expect(expired, 1, reason: 'signed out elsewhere: the usual expired-session flow');
    expect(c.done.value, isFalse);
    await close(tester);
  });

  testWidgets('Settings offers it to a signed-in student only', (tester) async {
    for (final loggedIn in [true, false]) {
      await tester.runAsync(() => registerFakes(loggedIn: loggedIn, locale: 'ar'));
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(780, 1900);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(auditApp(child: const SettingsView(), locale: 'ar', scale: 1, boundaryKey: boundary));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('تغيير كلمة المرور'), loggedIn ? findsOneWidget : findsNothing);
      await close(tester);
    }
  });

  testWidgets('forgot the current one: after the reset the old session is gone and login opens', (tester) async {
    await open(tester);
    await close(tester);
    final forgot = Get.put(ForgotPasswordController());
    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('ar'),
        initialRoute: AppRoutes.forgotPassword,
        getPages: [
          for (final r in [AppRoutes.root, AppRoutes.login, AppRoutes.forgotPassword])
            GetPage<void>(
              name: r,
              page: () => Scaffold(body: Text(r)),
            ),
        ],
      ),
    );
    server.reply = (200, {'channel': 'sms', 'destination': '09*****790'}, const {});
    forgot.loginController.text = '0938000790';
    expect(ResetIdentifier.parsePhone('0938000790'), isNotNull);
    await tester.runAsync(forgot.sendCode);
    await settle(tester);
    forgot.codeController.text = '123456';
    forgot.passwordController.text = 'Damas2027!';
    forgot.confirmController.text = 'Damas2027!';
    await tester.runAsync(forgot.resetPassword);
    await settle(tester);
    expect(server.requests.last.path, '/student/password/reset');
    expect(tokens.isLoggedIn, isFalse);
    expect(Get.currentRoute, AppRoutes.login);
    await close(tester);
  });

  test('strength is only advice, and long but simple is weak', () {
    expect(passwordStrength('12345'), PasswordStrength.tooShort);
    expect(passwordStrength('aaaaaaaaaaaa'), PasswordStrength.weak);
    expect(passwordStrength('123456'), PasswordStrength.weak);
    expect(passwordStrength('damascus27'), PasswordStrength.medium);
    expect(passwordStrength('Damas2027!'), PasswordStrength.strong);
    expect(passwordStrength('كلمة سر طويلة 27'), PasswordStrength.strong);
  });
}
