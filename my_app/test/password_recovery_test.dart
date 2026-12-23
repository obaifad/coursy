import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/data/repositories/auth_repository.dart';
import 'package:my_app/core/locale/app_translations.dart';
import 'package:my_app/core/network/api_client.dart';
import 'package:my_app/core/network/json_parser.dart';
import 'package:my_app/core/storage/token_storage.dart';
import 'package:my_app/core/utils/app_toast.dart';
import 'package:my_app/core/utils/reset_identifier.dart';
import 'package:my_app/modules/auth/controllers/forgot_password_controller.dart';
import 'package:my_app/modules/auth/views/forgot_password_view.dart';
import 'package:my_app/routes/app_routes.dart';

import 'layout/fakes.dart';

/// استعادة كلمة المرور: القناة = ما كتبه المستخدم، ولا «تم الإرسال» إلا إن أُرسل فعلاً.
typedef _Reply = (int, Object, Map<String, String>?);

class _Server implements HttpClientAdapter {
  _Server(this.reply);
  _Reply Function(RequestOptions o) reply;
  final requests = <RequestOptions>[];
  Map get last => requests.last.data as Map;

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    requests.add(o);
    final r = reply(o);
    return ResponseBody.fromBytes(
      utf8.encode(jsonEncode(r.$2)),
      r.$1,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        for (final e in (r.$3 ?? const <String, String>{}).entries) e.key: [e.value],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

_Reply _sent(String channel, String destination) => (
  200,
  {
    'message': 'sent',
    'channel': channel,
    'destination': destination,
    'expires_in_seconds': 600,
    'resend_after_seconds': 60,
  },
  null,
);

/// خادم بحساب واحد لكل قناة: 0938000790 بلا بريد، و d@coursy.sy.
_Reply _accounts(RequestOptions o) {
  final login = (o.data as Map)['login'];
  if (o.path.endsWith('/reset')) return (200, {'message': 'ok'}, null);
  if (login == '0938000790' || login == '0912345678') return _sent('sms', '093***790');
  if (login == 'd@coursy.sy') return _sent('email', 'd***@coursy.sy');
  return (404, {'message': 'No account.', 'error': 'account_not_found'}, null);
}

Future<_Server> _setup([_Reply Function(RequestOptions o)? reply]) async {
  await registerFakes(loggedIn: false, locale: 'ar');
  final client = Get.find<ApiClient>();
  final server = _Server(reply ?? _accounts);
  client.dio.httpClientAdapter = server;
  Get.delete<AuthRepository>(force: true);
  Get.put(AuthRepository(client, Get.find<TokenStorage>()));
  return server;
}

Future<ForgotPasswordController> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final c = Get.put(ForgotPasswordController());
  await tester.pumpWidget(
    GetMaterialApp(
      translations: AppTranslations(),
      locale: const Locale('ar'),
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const ForgotPasswordView(),
      getPages: [
        GetPage(
          name: AppRoutes.login,
          page: () => const Scaffold(body: Text('LOGIN')),
        ),
      ],
    ),
  );
  await tester.pump();
  return c;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _send(WidgetTester tester) async {
  await tester.tap(find.text('send_reset_code'.tr));
  await _settle(tester);
}

/// يغلق الإشعار والعدّاد كي لا يبقى مؤقّت بعد الاختبار.
Future<void> _finish(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 70));
  await tester.pump(const Duration(seconds: 2));
}

Finder get _login => find.byType(TextField).first;
TextField _field(WidgetTester tester, Finder f) => tester.widget<TextField>(f);

/// الإشعارات العلوية: (العنوان، النص).
final _toasts = <(String, String)>[];

void main() {
  setUp(() {
    Get.locale = const Locale('ar');
    _toasts.clear();
    AppToast.onShow = (title, message, _) => _toasts.add((title, message));
  });
  tearDown(() {
    AppToast.onShow = null;
    Get.reset();
  });

  group('identifier', () {
    test('every spelling of a Syrian mobile is the same number', () {
      for (final text in [
        '0938000790',
        '938000790',
        '+963938000790',
        '00963938000790',
        '963938000790',
        '+963 0938 000 790',
        '0938-000-790',
        '(0938) 000 790',
        '٠٩٣٨٠٠٠٧٩٠',
        '۰۹۳۸۰۰۰۷۹۰',
        '+٩٦٣ ٩٣٨ ٠٠٠ ٧٩٠',
      ]) {
        expect(ResetIdentifier.parsePhone(text), const ResetIdentifier('0938000790', ResetChannel.sms), reason: text);
      }
      // 0963… بادئة محلية وليست رمز الدولة.
      expect(ResetIdentifier.parsePhone('0963123456')?.value, '0963123456');
      expect(ResetIdentifier.parsePhone('963123456')?.value, '0963123456');
    });

    test('oversized and random numbers are refused', () {
      for (final text in [
        '0938000790123456',
        '1234567890123456',
        '09380007901',
        '093800079',
        '0112345678',
        '1234567890',
        '+9639380007901',
        '0000000000',
        '+1999',
        '+4915123456789',
        '00491512345678',
        '+961912345678',
        '09383x0790',
        '',
      ]) {
        expect(ResetIdentifier.parsePhone(text), isNull, reason: text);
      }
    });

    test('email', () {
      expect(ResetIdentifier.parseEmail(' D@Coursy.SY ')?.value, 'd@coursy.sy');
      for (final bad in ['a@b', 'abc', 'a b@c.co', 'a@b..co', '@b.co', '0912345678']) {
        expect(ResetIdentifier.parseEmail(bad), isNull, reason: bad);
      }
    });

    test('typing stops at the longest number; a longer paste stays, to be refused', () {
      const f = PhoneLengthFormatter();
      TextEditingValue v(String t) => TextEditingValue(text: t);
      expect(f.formatEditUpdate(v('0938000790'), v('09380007901')).text, '0938000790');
      expect(f.formatEditUpdate(v('+96393800079'), v('+963938000790')).text, '+963938000790');
      expect(f.formatEditUpdate(v('+9630938000790'), v('+96309380007901')).text, '+9630938000790');
      expect(f.formatEditUpdate(v(''), v('0938000790123456')).text, '0938000790123456');
    });
  });

  group('sending', () {
    testWidgets('registered phone without an email: SMS, then the whole reset', (tester) async {
      final server = await _setup();
      final c = await _pump(tester);
      expect(find.text('forgot_phone_desc'.tr), findsOneWidget);
      await tester.enterText(_login, '٠٩٣٨٠٠٠٧٩٠');
      await _send(tester);
      expect(server.last, {'login': '0938000790', 'channel': 'sms'});
      expect(c.step.value, 1);
      expect(find.textContaining('برسالة SMS إلى'), findsOneWidget);
      expect(find.textContaining('093***790'), findsOneWidget);
      expect(_toasts.single, ('reset_code_sent_title'.tr, 'reset_code_sent_sms'.tr));

      c.codeController.text = '123456';
      c.passwordController.text = 'abcdef';
      c.confirmController.text = 'abcdef';
      await tester.tap(find.text('reset_password_button'.tr));
      await _settle(tester);
      expect(server.last, {
        'login': '0938000790',
        'channel': 'sms',
        'code': '123456',
        'password': 'abcdef',
        'password_confirmation': 'abcdef',
      });
      expect(find.text('LOGIN'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('registered email: email only', (tester) async {
      final server = await _setup();
      final c = await _pump(tester);
      await tester.tap(find.text('reset_by_email'.tr));
      await tester.pump();
      expect(find.text('forgot_email_desc'.tr), findsOneWidget);
      await tester.enterText(_login, 'D@coursy.sy');
      await _send(tester);
      expect(server.last, {'login': 'd@coursy.sy', 'channel': 'email'});
      expect(c.sentChannel.value, ResetChannel.email);
      expect(find.textContaining('d***@coursy.sy'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('16 digits never reach the server', (tester) async {
      final server = await _setup();
      final c = await _pump(tester);
      await tester.enterText(_login, '0938000790123456');
      await _send(tester);
      expect(server.requests, isEmpty);
      expect(c.step.value, 0);
      expect(find.text('reset_invalid_phone'.tr), findsOneWidget);
    });

    for (final (name, reply) in <(String, _Reply)>[
      ('404', (404, {'message': 'x', 'error': 'account_not_found'}, null)),
      ('the current server (200, no channel)', (200, {'message': 'If an account exists…'}, null)),
    ]) {
      testWidgets('unregistered number, $name: no "code sent"', (tester) async {
        await _setup((_) => reply);
        final c = await _pump(tester);
        await tester.enterText(_login, '0999999999');
        await _send(tester);
        expect(c.step.value, 0);
        expect(_toasts, isEmpty);
        expect(find.text('reset_no_account_phone'.tr), findsOneWidget);
        expect(find.text('contact_us'.tr), findsNothing);
      });
    }

    testWidgets('unregistered email: no "code sent"', (tester) async {
      await _setup();
      final c = await _pump(tester);
      await tester.enterText(_login, 'nobody@coursy.sy');
      await _send(tester);
      expect(c.step.value, 0);
      expect(find.text('reset_no_account_email'.tr), findsOneWidget);
      expect(_toasts, isEmpty);
    });

    testWidgets('no SMS for this account: full message and "Contact us"', (tester) async {
      await _setup((_) => (422, {'message': 'no email…', 'error': 'no_reset_channel'}, null));
      final c = await _pump(tester);
      expect(find.text('contact_us'.tr), findsNothing);
      await tester.enterText(_login, '0938000790');
      await _send(tester);
      expect(c.step.value, 0);
      final message = tester.widget<Text>(find.text('reset_sms_unavailable'.tr));
      expect(message.maxLines, isNull);
      expect(find.text('contact_us'.tr), findsOneWidget);
    });

    testWidgets('429 says when to try again', (tester) async {
      await _setup((_) => (429, {'message': 'Too Many Attempts.'}, {'retry-after': '540'}));
      await _pump(tester);
      await tester.enterText(_login, '0938000790');
      await _send(tester);
      expect(find.textContaining('9 دقيقة'), findsOneWidget);
    });
  });

  group('changing the identifier while the 60 s timer runs', () {
    testWidgets('a new number is sent at once, with its own timer and empty fields', (tester) async {
      final server = await _setup();
      final c = await _pump(tester);
      await tester.enterText(_login, '0938000790');
      await _send(tester);
      await tester.pump(const Duration(seconds: 20));
      expect(c.resendIn.value, inInclusiveRange(38, 41));
      c.codeController.text = '111111';

      await tester.tap(find.text('change_phone_number'.tr));
      await tester.pump();
      await tester.enterText(_login, '0912345678');
      await _send(tester);
      expect(server.requests, hasLength(2));
      expect(server.last['login'], '0912345678');
      expect(c.step.value, 1);
      expect(c.codeController.text, isEmpty);
      expect(c.resendIn.value, greaterThan(57));
      await _finish(tester);
    });

    testWidgets('the same number returns to its code with a message, not silence', (tester) async {
      final server = await _setup();
      final c = await _pump(tester);
      await tester.enterText(_login, '0938000790');
      await _send(tester);
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.text('change_phone_number'.tr));
      await tester.pump();
      await tester.enterText(_login, '+963 938 000 790');
      await _send(tester);
      expect(server.requests, hasLength(1));
      expect(c.step.value, 1);
      expect(_toasts.last.$2, contains('أرسلنا الرمز قبل قليل'));
      await _finish(tester);
    });

    testWidgets('system back leaves the code step, not the page', (tester) async {
      await _setup();
      final c = await _pump(tester);
      await tester.enterText(_login, '0938000790');
      await _send(tester);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(c.step.value, 0);
      expect(find.byType(ForgotPasswordView), findsOneWidget);
      expect(c.loginController.text, '0938000790');
      await _finish(tester);
    });
  });

  group('input', () {
    testWidgets('keyboard follows the kind; an email typed in the phone field moves over', (tester) async {
      await _setup();
      final c = await _pump(tester);
      expect(_field(tester, _login).keyboardType, TextInputType.phone);
      await tester.enterText(_login, 'd@coursy.sy');
      await tester.pump();
      expect(c.channel.value, ResetChannel.email);
      expect(_field(tester, _login).keyboardType, TextInputType.emailAddress);
      expect(c.loginController.text, 'd@coursy.sy');
      expect(tester.testTextInput.isVisible, isTrue, reason: 'the keyboard stays open');
    });

    testWidgets('each kind keeps its own text', (tester) async {
      await _setup();
      final c = await _pump(tester);
      await tester.enterText(_login, '0938000790');
      c.setChannel(ResetChannel.email);
      expect(c.loginController.text, isEmpty);
      c.setChannel(ResetChannel.sms);
      expect(c.loginController.text, '0938000790');
    });

    testWidgets('no country code: a local 09 number only', (tester) async {
      await _setup();
      await _pump(tester);
      expect(find.textContaining('+963'), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
      expect(_field(tester, _login).decoration!.hintText, '0912345678');
    });
  });

  group('code step', () {
    Future<ForgotPasswordController> codeStep(WidgetTester tester, [_Reply Function(RequestOptions)? reply]) async {
      await _setup(reply);
      final c = await _pump(tester);
      await tester.enterText(_login, '0938000790');
      await _send(tester);
      return c;
    }

    Future<void> submit(WidgetTester tester) async {
      await tester.ensureVisible(find.text('reset_password_button'.tr));
      await tester.tap(find.text('reset_password_button'.tr));
      await _settle(tester);
    }

    testWidgets('empty form shows all three errors', (tester) async {
      await codeStep(tester);
      await submit(tester);
      expect(find.text('reset_code_invalid'.tr), findsOneWidget);
      expect(find.text('reset_password_required'.tr), findsOneWidget);
      expect(find.text('confirm_password_required'.tr), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('mismatch clears once the first field is fixed; short password is refused', (tester) async {
      final c = await codeStep(tester);
      final password = find.widgetWithText(TextField, 'new_password_label'.tr);
      final confirm = find.widgetWithText(TextField, 'confirm_password'.tr);
      await tester.enterText(password, 'abc');
      await tester.enterText(confirm, 'abcdef');
      await submit(tester);
      expect(find.text('password_min_6'.tr), findsOneWidget);
      expect(find.text('passwords_do_not_match'.tr), findsOneWidget);
      await tester.enterText(password, 'abcdef');
      await tester.pump();
      expect(c.errors.containsKey('password'), isFalse);
      expect(c.errors.containsKey('password_confirmation'), isFalse);
      await _finish(tester);
    });

    testWidgets('a refused code shows under the boxes and clears on typing', (tester) async {
      final c = await codeStep(
        tester,
        (o) => o.path.endsWith('/reset')
            ? (
                422,
                {
                  'message': 'x',
                  'errors': {
                    'code': ['الرمز غير صالح أو منتهي'],
                  },
                },
                null,
              )
            : _accounts(o),
      );
      c.codeController.text = '123456';
      c.passwordController.text = c.confirmController.text = 'abcdef';
      await submit(tester);
      expect(find.text('الرمز غير صالح أو منتهي'), findsOneWidget);
      c.codeController.text = '12345';
      await tester.pump();
      expect(find.text('الرمز غير صالح أو منتهي'), findsNothing);
      await _finish(tester);
    });

    testWidgets('a server error about the number is visible here, with a way to change it', (tester) async {
      final c = await codeStep(
        tester,
        (o) => o.path.endsWith('/reset')
            ? (
                422,
                {
                  'message': 'x',
                  'errors': {
                    'login': ['هذا الرقم لم يعد صالحاً'],
                  },
                },
                null,
              )
            : _accounts(o),
      );
      c.codeController.text = '123456';
      c.passwordController.text = c.confirmController.text = 'abcdef';
      await submit(tester);
      expect(find.text('هذا الرقم لم يعد صالحاً'), findsOneWidget);
      await tester.tap(find.text('change_phone_number'.tr));
      await tester.pump();
      expect(c.step.value, 0);
      await _finish(tester);
    });
  });

  test('`error` is read as a code only when it is one', () {
    expect(errorCodeFromBody({'error': 'no_reset_channel'}), 'no_reset_channel');
    expect(errorCodeFromBody({'error': 'Unauthenticated.'}), isNull);
    expect(errorCodeFromBody({'code': 'x_y', 'error': 'no_reset_channel'}), 'x_y');
  });
}
