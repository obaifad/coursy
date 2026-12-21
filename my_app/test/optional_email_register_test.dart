import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/models/register_payload.dart';
import 'package:my_app/core/network/json_parser.dart';
import 'package:my_app/modules/auth/controllers/auth_controller.dart';

import 'layout/fakes.dart';

/// الهاتف إجباري والبريد اختياري عند التسجيل (الخادم: `phone` required، `email` nullable).
Future<AuthController> _step0({required String email, required String phone}) async {
  await registerFakes(loggedIn: false, locale: 'ar');
  final controller = Get.put(AuthController());
  controller.firstNameController.text = 'أحمد';
  controller.lastNameController.text = 'علي';
  controller.emailController.text = email;
  controller.phoneController.text = phone;
  return controller;
}

void main() {
  setUp(() => Get.locale = const Locale('ar'));
  tearDown(Get.reset);

  test('empty email passes the first step', () async {
    final controller = await _step0(email: '', phone: '0933123456');
    await controller.nextRegisterStep();
    expect(controller.registerFieldErrors.containsKey('email'), isFalse);
    expect(controller.registerStep.value, 1);
  });

  test('a typed email must still be valid', () async {
    final controller = await _step0(email: 'not-an-email', phone: '0933123456');
    await controller.nextRegisterStep();
    expect(controller.registerFieldErrors['email'], isNotNull);
    expect(controller.registerStep.value, 0);
  });

  test('phone stays required', () async {
    final controller = await _step0(email: 'ahmad@example.com', phone: '');
    await controller.nextRegisterStep();
    expect(controller.registerFieldErrors['phone'], isNotNull);
    expect(controller.registerStep.value, 0);
  });

  RegisterPayload payload(String email) => RegisterPayload(
    firstName: 'أحمد',
    lastName: 'علي',
    email: email,
    phone: '0933123456',
    password: 'abcdef',
    passwordConfirmation: 'abcdef',
  );

  test('payload omits email when empty and keeps phone', () {
    final json = payload('  ').toJson();
    expect(json.containsKey('email'), isFalse);
    expect(json['phone'], '0933123456');
  });

  test('payload sends a given email trimmed', () {
    expect(payload(' a@b.co ').toJson()['email'], 'a@b.co');
  });

  test('no email means no verification state (no "verify your email" prompt)', () {
    expect(emailVerificationStatus({'email': null, 'email_verified_at': null}), isNull);
    expect(emailVerificationStatus({'email': '', 'email_verified_at': null}), isNull);
    expect(emailVerificationStatus({'email': 'a@b.co', 'email_verified_at': null}), isFalse);
    expect(emailVerificationStatus({'email': 'a@b.co', 'email_verified_at': '2026-01-01'}), isTrue);
  });
}
