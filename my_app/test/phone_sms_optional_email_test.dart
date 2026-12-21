import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/data/repositories/auth_repository.dart';
import 'package:my_app/core/data/repositories/profile_repository.dart';
import 'package:my_app/core/models/student_profile_payload.dart';
import 'package:my_app/core/network/api_client.dart';
import 'package:my_app/core/network/json_parser.dart';
import 'package:my_app/core/storage/token_storage.dart';

import 'layout/fakes.dart';

/// خادم وهمي: يرد بالـ JSON المحدد لكل مسار.
class _JsonServer implements HttpClientAdapter {
  _JsonServer(this.routes);
  final Map<String, Object> routes;

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    return ResponseBody.fromBytes(
      utf8.encode(jsonEncode(routes[o.path] ?? const {})),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _user({String? email, String? emailVerifiedAt, String? phoneVerifiedAt}) => {
  'id': 1,
  'first_name': 'أحمد',
  'last_name': 'علي',
  'phone': '0912345678',
  'phone_verified_at': phoneVerifiedAt,
  'email': email,
  'email_verified_at': emailVerifiedAt,
};

Future<(TokenStorage, ApiClient)> _setup(Map<String, Object> routes) async {
  final tokens = await registerFakes(loggedIn: true, locale: 'ar');
  final client = Get.find<ApiClient>();
  client.dio.httpClientAdapter = _JsonServer(routes);
  return (tokens, client);
}

void main() {
  setUp(() => Get.locale = const Locale('ar'));
  tearDown(Get.reset);

  group('parsing', () {
    test('phone_verification_available: next to user, inside data, missing = false', () {
      expect(phoneVerificationAvailableIn({'user': {}, 'phone_verification_available': true}), isTrue);
      expect(
        phoneVerificationAvailableIn({
          'data': {'phone_verification_available': true},
        }),
        isTrue,
      );
      expect(phoneVerificationAvailableIn({'phone_verification_available': false}), isFalse);
      expect(phoneVerificationAvailableIn({'user': {}}), isFalse);
      expect(phoneVerificationAvailableIn(null), isFalse);
    });

    test('userHasEmail', () {
      expect(userHasEmail({'email': null}), isFalse);
      expect(userHasEmail({'email': ''}), isFalse);
      expect(userHasEmail({'email': 'a@b.co'}), isTrue);
      expect(userHasEmail({'phone': '09'}), isNull);
    });
  });

  group('/student/me', () {
    test('no email: "Add email" state, and a stale "unverified" is cleared', () async {
      final (tokens, client) = await _setup({
        '/student/me': {'user': _user(), 'phone_verification_available': true},
      });
      await tokens.saveEmailVerified(false); // من حساب/إصدار سابق
      await ProfileRepository(client, tokens).fetchFullStudentUser();
      expect(tokens.hasEmail.value, isFalse);
      expect(tokens.emailVerified.value, isNull);
      expect(tokens.phoneVerificationAvailable.value, isTrue);
      expect(tokens.phoneVerified.value, isFalse);
    });

    test('email set and unverified; SMS flag missing means off', () async {
      final (tokens, client) = await _setup({
        '/student/me': {'user': _user(email: 'a@b.co')},
      });
      tokens.phoneVerificationAvailable.value = true;
      await ProfileRepository(client, tokens).fetchFullStudentUser();
      expect(tokens.hasEmail.value, isTrue);
      expect(tokens.emailVerified.value, isFalse);
      expect(tokens.phoneVerificationAvailable.value, isFalse);
    });

    test('logout clears the server flags', () async {
      final (tokens, _) = await _setup({});
      tokens.phoneVerificationAvailable.value = true;
      tokens.hasEmail.value = false;
      await tokens.clearSession();
      expect(tokens.phoneVerificationAvailable.value, isFalse);
      expect(tokens.hasEmail.value, isNull);
    });
  });

  test('changing the phone number makes it unverified again', () async {
    final (tokens, client) = await _setup({
      '/student/profile': {'data': _user()},
    });
    await tokens.savePhoneVerified(true);
    await ProfileRepository(client, tokens).updateProfile(StudentProfilePayload(phone: '0933000000'));
    expect(tokens.phoneVerified.value, isFalse);
  });

  test('adding an email: has email, unverified', () async {
    final (tokens, client) = await _setup({
      '/student/profile': {'data': _user(email: 'new@b.co')},
    });
    await tokens.saveNoEmail();
    final errors = await ProfileRepository(client, tokens).changeEmail('new@b.co', 'secret1');
    expect(errors, isNull);
    expect(tokens.hasEmail.value, isTrue);
    expect(tokens.emailVerified.value, isFalse);
  });

  test('SMS send reads resend_after_seconds (not the 10-minute expiry)', () async {
    final (tokens, client) = await _setup({
      '/student/mobile-verification/send': {
        'message': 'تم الإرسال',
        'expires_in_seconds': 600,
        'resend_after_seconds': 60,
      },
    });
    final result = await AuthRepository(client, tokens).sendMobileVerificationCode();
    expect(result.resendAfterSeconds, 60);
    expect(result.expiresInSeconds, 600);
  });
}
