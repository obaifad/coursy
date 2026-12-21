import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/data/repositories/auth_repository.dart';
import 'package:my_app/core/network/api_client.dart';
import 'package:my_app/core/network/json_parser.dart';
import 'package:my_app/core/storage/token_storage.dart';
import 'package:my_app/modules/auth/controllers/forgot_password_controller.dart';

import 'layout/fakes.dart';

/// «نسيت كلمة المرور» بالرقم أو البريد: `login` للخادم، البريد مخفياً في الرد، و422 `no_reset_channel`.
class _Server implements HttpClientAdapter {
  _Server(this.status, this.body);
  final int status;
  final Object body;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    requests.add(o);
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

Future<(_Server, AuthRepository)> _setup(int status, Object body) async {
  final tokens = await registerFakes(loggedIn: false, locale: 'ar');
  final client = Get.find<ApiClient>();
  final server = _Server(status, body);
  client.dio.httpClientAdapter = server;
  final repo = AuthRepository(client, Get.find<TokenStorage>());
  expect(tokens.isLoggedIn, isFalse);
  return (server, repo);
}

void main() {
  setUp(() => Get.locale = const Locale('ar'));
  tearDown(Get.reset);

  test('phone or email is accepted, anything else is not', () {
    expect(ForgotPasswordController.isValidLogin('0912345678'), isTrue);
    expect(ForgotPasswordController.isValidLogin('+963 912 345 678'), isTrue);
    expect(ForgotPasswordController.isValidLogin('00963912345678'), isTrue);
    expect(ForgotPasswordController.isValidLogin('a@b.co'), isTrue);
    expect(ForgotPasswordController.isValidLogin('a@b'), isFalse);
    expect(ForgotPasswordController.isValidLogin('abc'), isFalse);
    expect(ForgotPasswordController.isValidLogin('123'), isFalse);
  });

  test('forgot sends `login` and reads the masked email', () async {
    final (server, repo) = await _setup(200, {
      'message': 'Verification code sent to your email.',
      'expires_in_seconds': 600,
      'channel': 'email',
      'destination': 'd***@coursy.sy',
    });
    final sent = await repo.requestPasswordReset(' 0912345678 ');
    expect(server.requests.single.data, {'login': '0912345678'});
    expect(sent.destination, 'd***@coursy.sy');
    expect(sent.message, 'Verification code sent to your email.');
  });

  test('unknown login: no destination, generic text', () async {
    final (_, repo) = await _setup(200, {
      'message': 'If an account exists, we sent it a verification code.',
      'expires_in_seconds': 600,
    });
    final sent = await repo.requestPasswordReset('0999999999');
    expect(sent.destination, isNull);
  });

  test('reset sends `login`', () async {
    final (server, repo) = await _setup(200, {'message': 'ok'});
    await repo.resetPassword(login: '0912345678', code: '123456', password: 'abcdef', passwordConfirmation: 'abcdef');
    final data = server.requests.single.data as Map;
    expect(data['login'], '0912345678');
    expect(data.containsKey('email'), isFalse);
  });

  test('account without an email: message under the field and "Contact us"', () async {
    await _setup(422, {
      'message': 'This account has no email to send a code to. Please contact us to reset your password.',
      'error': 'no_reset_channel',
    });
    final c = Get.put(ForgotPasswordController());
    c.loginController.text = '+963933444555';
    await c.sendCode();
    expect(c.noResetChannel.value, isTrue);
    expect(c.errors['login'], contains('contact us'));
    expect(c.step.value, 0);
  });

  test('`error` is read as a code only when it is one', () {
    expect(errorCodeFromBody({'error': 'no_reset_channel'}), 'no_reset_channel');
    expect(errorCodeFromBody({'error': 'Unauthenticated.'}), isNull);
    expect(errorCodeFromBody({'code': 'x_y', 'error': 'no_reset_channel'}), 'x_y');
  });
}
