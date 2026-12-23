import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/config/app_debug_log.dart';
import '../../../core/data/repositories/auth_repository.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/session/session_refresh.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/utils/app_toast.dart';
import '../../../core/utils/reset_identifier.dart';
import '../../../routes/app_routes.dart';
import 'auth_controller.dart';

/// استعادة كلمة المرور: رمز من 6 أرقام يصل إلى ما كتبه المستخدم نفسه (SMS للرقم، بريد للبريد)، ثم كلمة
/// مرور جديدة.
class ForgotPasswordController extends GetxController {
  final AuthRepository _authRepository = Get.find();

  static const _resendSeconds = 60;
  static const codeLength = 6;
  static final _codePattern = RegExp(r'^[0-9]{6}$');

  /// حقل واحد للرقم والبريد: يبقى مركّزاً ولوحة المفاتيح مفتوحة عند التبديل بينهما.
  final loginController = TextEditingController();
  final codeController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmController = TextEditingController();
  final codeFocus = FocusNode();

  /// 0 = إدخال الرقم أو البريد، 1 = الرمز وكلمة المرور الجديدة.
  final step = 0.obs;
  final channel = ResetChannel.sms.obs;
  final isSending = false.obs;
  final isResetting = false.obs;
  final hidePassword = true.obs;
  final hideConfirm = true.obs;
  final resendIn = 0.obs;
  final errors = <String, String>{}.obs;

  /// يزيد مع كل رمز مرفوض: الخانات تهتز.
  final codeErrorTick = 0.obs;

  /// القناة التي أرسل إليها الخادم فعلاً، والعنوان مخفياً — يصفان ما حدث لا ما طُلب.
  final sentChannel = Rxn<ResetChannel>();
  final destination = RxnString();

  /// تعذّر الإرسال على هذه القناة لهذا الحساب: يظهر زر «تواصل معنا».
  final needsSupport = false.obs;

  /// صاحب الرمز الحالي والعدّاد. كلمة المرور تُغيّر له، لا لنص الحقل الذي قد يكون تغيّر.
  ResetIdentifier? _sentTo;
  Timer? _timer;

  /// ما كُتب في الوضع الآخر، ليعود عند الرجوع إليه.
  final _drafts = <ResetChannel, String>{};

  @override
  void onClose() {
    _timer?.cancel();
    loginController.dispose();
    codeController.dispose();
    passwordController.dispose();
    confirmController.dispose();
    codeFocus.dispose();
    super.onClose();
  }

  // ————— الخطوة الأولى —————

  void setChannel(ResetChannel value) {
    if (channel.value == value || isSending.value) return;
    _drafts[channel.value] = loginController.text;
    channel.value = value;
    loginController.text = _drafts[value] ?? '';
    _clearLoginError();
  }

  void onLoginChanged(String text) {
    _clearLoginError();
    // بريد كُتب أو لُصق في حقل الرقم: ينتقل الحقل إلى البريد بنصه.
    if (channel.value == ResetChannel.sms && ResetIdentifier.looksLikeEmail(text)) channel.value = ResetChannel.email;
  }

  void _clearLoginError() {
    errors.remove('login');
    needsSupport.value = false;
  }

  ResetIdentifier? _parseLogin() {
    final text = loginController.text;
    if (channel.value == ResetChannel.sms) return ResetIdentifier.parsePhone(text);
    final email = ResetIdentifier.parseEmail(text);
    if (email != null) return email;
    // رقم كُتب في وضع البريد: نُظهره كرقم كي يعرف أن الرمز سيصل برسالة SMS.
    final phone = ResetIdentifier.parsePhone(text);
    if (phone != null) channel.value = ResetChannel.sms;
    return phone;
  }

  Future<void> sendCode() async {
    if (isSending.value) return;
    final identifier = _parseLogin();
    if (identifier == null) {
      errors['login'] = switch (channel.value) {
        ResetChannel.email => 'enter_valid_email'.tr,
        ResetChannel.sms => 'reset_invalid_phone'.tr,
      };
      return;
    }
    if (identifier == _sentTo && resendIn.value > 0) {
      // نفس الرقم أو البريد قبل انتهاء العدّاد: رمزه ما زال صالحاً، فنعود إليه بدل زر لا يفعل شيئاً.
      _clearLoginError();
      step.value = 1;
      AppToast.show('reset_code_sent_title'.tr, 'reset_code_still_valid'.trParams({'sec': '${resendIn.value}'}));
      return;
    }
    await _send(identifier);
  }

  /// «إعادة إرسال الرمز» من الخطوة الثانية.
  Future<void> resendCode() async {
    final identifier = _sentTo;
    if (identifier == null || isSending.value || resendIn.value > 0) return;
    await _send(identifier);
  }

  Future<void> _send(ResetIdentifier identifier) async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (identifier != _sentTo) _forgetSentCode();
    errors.clear();
    needsSupport.value = false;
    isSending.value = true;
    try {
      final sent = await _authRepository.requestPasswordReset(identifier);
      if (isClosed) return;
      final via = sent.channel;
      if (via == null) {
        _loginError(_noAccount(identifier));
        return;
      }
      _sentTo = identifier;
      sentChannel.value = via;
      destination.value = sent.destination ?? (via == identifier.channel ? identifier.value : null);
      codeController.clear();
      step.value = 1;
      _startCountdown(sent.resendAfterSeconds ?? _resendSeconds);
      AppToast.show(
        'reset_code_sent_title'.tr,
        (via == ResetChannel.sms ? 'reset_code_sent_sms' : 'reset_code_sent_email').tr,
        kind: ToastKind.success,
      );
    } on ApiCancelledException {
      return;
    } on ApiException catch (e) {
      if (!isClosed) _showError(e, identifier);
    } catch (_) {
      if (!isClosed) AppToast.show('error'.tr, 'error_unexpected'.tr);
    } finally {
      if (!isClosed) isSending.value = false;
    }
  }

  /// رقم أو بريد جديد: رمز القديم وعدّاده لا يخصّانه.
  void _forgetSentCode() {
    _timer?.cancel();
    resendIn.value = 0;
    _sentTo = null;
    sentChannel.value = null;
    destination.value = null;
    codeController.clear();
    passwordController.clear();
    confirmController.clear();
  }

  // ————— الخطوة الثانية —————

  void onCodeChanged() => errors.remove('code');

  void onPasswordChanged(String _) {
    errors.remove('password');
    if (_confirmError() == null) errors.remove('password_confirmation');
  }

  void onConfirmChanged(String _) {
    if (!errors.containsKey('password_confirmation')) return;
    final error = _confirmError();
    error == null ? errors.remove('password_confirmation') : errors['password_confirmation'] = error;
  }

  String? _confirmError() {
    if (confirmController.text.isEmpty) return 'confirm_password_required'.tr;
    return confirmController.text == passwordController.text ? null : 'passwords_do_not_match'.tr;
  }

  Future<void> resetPassword() async {
    final identifier = _sentTo;
    if (isResetting.value || isSending.value) return;
    final code = codeController.text.trim();
    final passwordError = passwordRuleError(passwordController.text);
    final confirmError = _confirmError();
    errors.assignAll({
      if (!_codePattern.hasMatch(code)) 'code': 'reset_code_invalid'.tr,
      if (passwordError != null) 'password': passwordError,
      if (confirmError != null) 'password_confirmation': confirmError,
    });
    if (errors.isNotEmpty) {
      if (errors.containsKey('code')) codeErrorTick.value++;
      return;
    }
    if (identifier == null) return editLogin();

    FocusManager.instance.primaryFocus?.unfocus();
    isResetting.value = true;
    try {
      await _authRepository.resetPassword(
        identifier: identifier,
        code: code,
        password: passwordController.text,
        passwordConfirmation: confirmController.text,
      );
      if (isClosed) return;
      await _openLogin();
      AppToast.show('password_reset_done_title'.tr, 'password_reset_done_msg'.tr, kind: ToastKind.success);
    } on ApiException catch (e) {
      if (!isClosed) _showError(e, identifier);
    } catch (_) {
      if (!isClosed) AppToast.show('error'.tr, 'error_unexpected'.tr);
    } finally {
      if (!isClosed) isResetting.value = false;
    }
  }

  /// من فتحها وهو داخل حسابه («نسيت كلمة المرور الحالية؟»): الخادم أنهى جلسته أيضاً، فتُمسح هنا أولاً
  /// (شاشة الدخول تعيد المسجّل إلى الرئيسية).
  Future<void> _openLogin() async {
    if (!Get.find<TokenStorage>().isLoggedIn) {
      unawaited(Get.offNamed<void>(AppRoutes.login));
      return;
    }
    await _authRepository.clearLocalSession();
    try {
      await SessionRefresh.onLogout();
      SessionRefresh.reloadAsGuest();
    } catch (e) {
      AppDebugLog.repo('ForgotPassword', 'cleanup after reset failed: $e');
    }
    AppNavigation.goToRoot(tab: 2);
    unawaited(Get.toNamed<void>(AppRoutes.login));
  }

  /// نفس شرط التسجيل: 6 خانات على الأقل ([AuthController.minPasswordLength]).
  static String? passwordRuleError(String password) {
    if (password.isEmpty) return 'reset_password_required'.tr;
    if (password.length < AuthController.minPasswordLength) return 'password_min_6'.tr;
    return null;
  }

  /// يعود لتعديل الرقم أو البريد. العدّاد يخص الرقم السابق وحده: رقم جديد يُرسل فوراً ([sendCode]).
  void editLogin() {
    if (isSending.value || isResetting.value) return;
    step.value = 0;
    errors.clear();
    needsSupport.value = false;
  }

  // ————— الأخطاء —————

  void _loginError(String message, {bool support = false}) {
    errors['login'] = message;
    needsSupport.value = support;
  }

  String _noAccount(ResetIdentifier id) =>
      (id.channel == ResetChannel.sms ? 'reset_no_account_phone' : 'reset_no_account_email').tr;

  void _showError(ApiException e, ResetIdentifier id) {
    final sms = id.channel == ResetChannel.sms;
    switch (e.code) {
      case 'account_not_found':
        return _loginError(_noAccount(id));
      case 'invalid_identifier':
        return _loginError((sms ? 'reset_invalid_phone' : 'enter_valid_email').tr);
      // `no_reset_channel`: الخادم الأقدم، لحساب بلا بريد.
      case 'channel_unavailable' || 'no_reset_channel':
        return _loginError((sms ? 'reset_sms_unavailable' : 'reset_email_unavailable').tr, support: true);
    }
    if (e.statusCode == 429) return _loginError(retryMessage(e.retryAfterSeconds));

    final fields = e.fieldErrors;
    if (fields != null && fields.isNotEmpty) {
      // أخطاء الرقم/البريد تظهر في الخطوتين: تحت الحقل، أو فوق الرمز مع زر التغيير.
      const identifierKeys = {'email', 'phone', 'channel'};
      errors.addAll({for (final f in fields.entries) identifierKeys.contains(f.key) ? 'login' : f.key: f.value});
      if (fields.containsKey('code')) codeErrorTick.value++;
      return;
    }
    _loginError(e.message);
  }

  static String retryMessage(int? seconds) {
    if (seconds == null) return 'payment_error_rate_limit'.tr;
    final time = seconds < 60
        ? 'duration_seconds'.trParams({'n': '$seconds'})
        : 'duration_minutes'.trParams({'n': '${(seconds / 60).ceil()}'});
    return 'reset_retry_in'.trParams({'time': time});
  }

  void _startCountdown(int seconds) {
    resendIn.value = seconds;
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
