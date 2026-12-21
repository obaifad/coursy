import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/data/repositories/auth_repository.dart';
import '../../../core/network/api_exception.dart';
import '../../../routes/app_routes.dart';
import 'auth_controller.dart';
import '../../../core/utils/app_toast.dart';

/// استعادة كلمة المرور برقم الهاتف أو البريد: رمز من 6 أرقام يصل إلى بريد الحساب، ثم كلمة مرور جديدة.
class ForgotPasswordController extends GetxController {
  final AuthRepository _authRepository = Get.find();

  static const _resendSeconds = 60;
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _codePattern = RegExp(r'^\d{6}$');

  /// رقم الهاتف أو البريد.
  final loginController = TextEditingController();
  final codeController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmController = TextEditingController();

  /// 0 = إدخال الرقم أو البريد، 1 = الرمز وكلمة المرور الجديدة.
  final step = 0.obs;
  final isSending = false.obs;
  final isResetting = false.obs;
  final hidePassword = true.obs;
  final resendIn = 0.obs;
  final errors = <String, String>{}.obs;

  /// البريد الذي أُرسل إليه الرمز مخفياً (من الخادم)، أو null.
  final destination = RxnString();

  /// الحساب بلا بريد: لا يمكن إرسال رمز، فنعرض «تواصل معنا».
  final noResetChannel = false.obs;

  Timer? _timer;

  @override
  void onClose() {
    _timer?.cancel();
    loginController.dispose();
    codeController.dispose();
    passwordController.dispose();
    confirmController.dispose();
    super.onClose();
  }

  void clearError(String field) => errors.remove(field);

  Future<void> sendCode() async {
    if (isSending.value || resendIn.value > 0) return;
    final login = loginController.text.trim();
    if (!isValidLogin(login)) {
      errors['login'] = 'enter_valid_login'.tr;
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    errors.clear();
    noResetChannel.value = false;
    isSending.value = true;
    try {
      final sent = await _authRepository.requestPasswordReset(login);
      destination.value = sent.destination;
      step.value = 1;
      _startCountdown();
      AppToast.show('reset_code_sent_title'.tr, sent.message ?? 'reset_code_sent_msg'.tr, kind: ToastKind.success);
    } on ApiException catch (e) {
      if (e.code == 'no_reset_channel') {
        noResetChannel.value = true;
        errors['login'] = e.message;
        return;
      }
      _showError(e);
    } catch (_) {
      AppToast.show('error'.tr, 'error_unexpected'.tr);
    } finally {
      isSending.value = false;
    }
  }

  /// بريد صحيح، أو رقم هاتف بأي صيغة يقبلها الدخول (09… · +963… · 00963…).
  static bool isValidLogin(String value) =>
      value.contains('@') ? _emailPattern.hasMatch(value) : AuthController.looksLikePhone(value);

  Future<void> resetPassword() async {
    if (isResetting.value) return;
    final code = codeController.text.trim();
    final password = passwordController.text;
    errors.clear();
    if (!_codePattern.hasMatch(code)) errors['code'] = 'reset_code_invalid'.tr;
    final passwordError = passwordRuleError(password);
    if (passwordError != null) errors['password'] = passwordError;
    if (password.isNotEmpty && password != confirmController.text) {
      errors['password_confirmation'] = 'passwords_do_not_match'.tr;
    }
    if (errors.isNotEmpty) return;

    FocusManager.instance.primaryFocus?.unfocus();
    isResetting.value = true;
    try {
      await _authRepository.resetPassword(
        login: loginController.text.trim(),
        code: code,
        password: password,
        passwordConfirmation: confirmController.text,
      );
      Get.offNamed(AppRoutes.login);
      AppToast.show('password_reset_done_title'.tr, 'password_reset_done_msg'.tr, kind: ToastKind.success);
    } on ApiException catch (e) {
      _showError(e);
    } catch (_) {
      AppToast.show('error'.tr, 'error_unexpected'.tr);
    } finally {
      isResetting.value = false;
    }
  }

  /// نفس شرط التسجيل: 6 خانات على الأقل ([AuthController.minPasswordLength]).
  static String? passwordRuleError(String password) {
    if (password.isEmpty) return 'reset_password_required'.tr;
    if (password.length < AuthController.minPasswordLength) return 'password_min_6'.tr;
    return null;
  }

  /// يعود لتعديل الرقم أو البريد (إن كُتب خطأً).
  void editLogin() {
    step.value = 0;
    errors.clear();
    noResetChannel.value = false;
  }

  void _showError(ApiException e) {
    if (e.statusCode == 429) {
      AppToast.show('error'.tr, 'payment_error_rate_limit'.tr);
      return;
    }
    final fields = e.fieldErrors;
    if (fields != null && fields.isNotEmpty) {
      // خطأ `email` من الخادم يخص حقل الرقم/البريد نفسه.
      errors.addAll({for (final f in fields.entries) f.key == 'email' ? 'login' : f.key: f.value});
      return;
    }
    AppToast.show('error'.tr, e.message);
  }

  void _startCountdown() {
    resendIn.value = _resendSeconds;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (resendIn.value <= 1) {
        resendIn.value = 0;
        t.cancel();
      } else {
        resendIn.value--;
      }
    });
  }
}
