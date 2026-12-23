import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/data/repositories/auth_repository.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/services/push_notification_service.dart';
import '../../../core/utils/password_strength.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../auth/controllers/forgot_password_controller.dart';

/// تغيير كلمة المرور من داخل الحساب. الخادم يتحقق من الحالية، ويُخرج الأجهزة الأخرى ويُبقي هذا الجهاز.
class ChangePasswordController extends GetxController {
  final AuthRepository _auth = Get.find();

  final currentController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmController = TextEditingController();
  final hideCurrent = true.obs;
  final hidePassword = true.obs;
  final hideConfirm = true.obs;

  /// `current_password` و`password` و`password_confirmation`: كأسماء حقول الخادم.
  final errors = <String, String>{}.obs;

  /// خطأ لا يخص حقلاً (انقطاع، محاولات كثيرة).
  final generalError = RxnString();
  final isSaving = false.obs;
  final done = false.obs;
  final strength = PasswordStrength.tooShort.obs;
  final confirmed = false.obs;

  void onCurrentChanged(String _) => _clear('current_password');

  void onPasswordChanged(String value) {
    strength.value = passwordStrength(value, minLength: AuthController.minPasswordLength);
    _clear('password');
    _checkConfirmation();
  }

  void onConfirmChanged(String _) {
    _clear('password_confirmation');
    _checkConfirmation();
  }

  void _clear(String field) {
    errors.remove(field);
    generalError.value = null;
  }

  void _checkConfirmation() {
    confirmed.value = strength.value != PasswordStrength.tooShort && confirmController.text == passwordController.text;
    if (confirmed.value) errors.remove('password_confirmation');
  }

  Map<String, String> _validate() {
    final current = currentController.text;
    final password = passwordController.text;
    final confirm = confirmController.text;
    final passwordError =
        ForgotPasswordController.passwordRuleError(password) ??
        (password == current ? 'password_same_as_current'.tr : null);
    return {
      if (current.isEmpty) 'current_password': 'enter_current_password'.tr,
      'password': ?passwordError,
      if (confirm.isEmpty)
        'password_confirmation': 'confirm_password_required'.tr
      else if (confirm != password)
        'password_confirmation': 'passwords_do_not_match'.tr,
    };
  }

  Future<void> save() async {
    if (isSaving.value || done.value) return;
    generalError.value = null;
    errors.assignAll(_validate());
    if (errors.isNotEmpty) return;

    FocusManager.instance.primaryFocus?.unfocus();
    isSaving.value = true;
    try {
      await _auth.changePassword(
        currentPassword: currentController.text,
        password: passwordController.text,
        passwordConfirmation: confirmController.text,
      );
      // الخادم حذف تسجيل الإشعارات لكل الأجهزة: هذا الجهاز يسجّل نفسه من جديد.
      if (Get.isRegistered<PushNotificationService>()) {
        unawaited(Get.find<PushNotificationService>().syncDeviceTokenIfLoggedIn(force: true));
      }
      if (!isClosed) done.value = true;
    } on ApiException catch (e) {
      if (!isClosed) _showError(e);
    } catch (_) {
      if (!isClosed) generalError.value = 'error_unexpected'.tr;
    } finally {
      if (!isClosed) isSaving.value = false;
    }
  }

  void _showError(ApiException e) {
    if (e.statusCode == 429) {
      generalError.value = ForgotPasswordController.retryMessage(e.retryAfterSeconds);
      return;
    }
    const fields = {'current_password', 'password', 'password_confirmation'};
    final known = {
      for (final f in (e.fieldErrors ?? const <String, String>{}).entries)
        if (fields.contains(f.key)) f.key: f.value,
    };
    known.isEmpty ? generalError.value = e.message : errors.assignAll(known);
  }

  @override
  void onClose() {
    currentController.dispose();
    passwordController.dispose();
    confirmController.dispose();
    super.onClose();
  }
}
