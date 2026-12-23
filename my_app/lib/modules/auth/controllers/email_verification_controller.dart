import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../core/data/repositories/auth_repository.dart';
import '../../../core/data/repositories/profile_repository.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/storage/verification_send_log.dart';

/// تأكيد البريد برمز من 6 أرقام. اختياري: يمكن تخطيه دائماً.
///
/// المعاملات (Get.arguments كخريطة): `email` البريد الحالي، و`fromRegister` = true بعد إنشاء الحساب
/// مباشرة (التخطي/النجاح يفتح الرئيسية بدل الرجوع)، و`sendOnOpen` = true حين طلب المستخدم الرمز قبل
/// فتح الصفحة («حفظ وإرسال الرمز» عند تغيير البريد).
///
/// التحقق الاختياري لا يُرسل رمزاً عند الفتح وحده. الإجباري ([mandatory]) يرسله عند الفتح ([sendOnOpen])، إلا إن
/// كان رمز سابق ما زال صالحاً ([VerificationSendLog]).
class EmailVerificationController extends GetxController {
  /// [initialEmail] و[openedFromRegister] و[sendOnOpen] تتقدّم على Get.arguments (للاختبار أو الاستدعاء المباشر).
  EmailVerificationController({
    this.initialEmail,
    this.openedFromRegister,
    this.sendOnOpen,
    this.mandatory = false,
    this.onLogout,
  });

  /// داخل شاشة التحقق الإجباري: لا «تخطي»، والمخرج الوحيد غير الرمز هو [onLogout].
  final bool mandatory;
  final VoidCallback? onLogout;

  final String? initialEmail;
  final bool? openedFromRegister;
  final bool? sendOnOpen;

  /// متى يُسمح بالإرسال التالي لكل بريد، في هذه الجلسة. الخروج والعودة لا يُخفيان رمزاً أُرسل للتو
  /// ولا يعيدان زر الإرسال قبل انتهاء العدّاد (كان كل فتح يرسل رمزاً جديداً).
  static final Map<String, DateTime> _resendAllowedAt = {};

  @visibleForTesting
  static void resetSendHistory() {
    _resendAllowedAt.clear();
    unawaited(VerificationSendLog.clear());
  }

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  final AuthRepository _auth = Get.find();

  static const int codeLength = 6;
  static const int defaultResendSeconds = 60;

  final codeController = TextEditingController();
  final codeFocus = FocusNode();

  final email = ''.obs;
  final isSending = false.obs;
  final isVerifying = false.obs;
  final isSavingEmail = false.obs;
  final verified = false.obs;
  final errorMessage = RxnString();

  /// الخطأ من الرمز نفسه (لا من الإرسال): الخانات حمراء حتى يبدأ بكتابة رمز آخر.
  final codeRejected = false.obs;

  /// يزيد مع كل رمز خاطئ — يهزّ حقل الرمز.
  final errorTick = 0.obs;
  final resendSeconds = 0.obs;

  /// هل أُرسل رمز واحد على الأقل بنجاح (يغيّر نص التعليمات).
  final codeSent = false.obs;
  final debugCodeHint = RxnString();

  bool fromRegister = false;
  Timer? _timer;

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments;
    var send = false;
    if (args is Map) {
      email.value = args['email']?.toString().trim() ?? '';
      fromRegister = args['fromRegister'] == true;
      send = args['sendOnOpen'] == true;
    }
    if (initialEmail != null) email.value = initialEmail!.trim();
    if (openedFromRegister != null) fromRegister = openedFromRegister!;
    if (sendOnOpen != null) send = sendOnOpen!;
    codeController.addListener(_onCodeChanged);
    unawaited(_start(send: send));
  }

  Future<void> _start({required bool send}) async {
    if (email.value.isEmpty) await _loadEmail();
    if (isClosed || _restoreRecentSend() || (mandatory && _restoreSavedSend())) return;
    if (send) await sendCode();
  }

  static const _logChannel = 'email';

  /// أُرسل رمز ما زال صالحاً قبل إغلاق التطبيق: نعرض حقله.
  bool _restoreSavedSend() {
    final wait = VerificationSendLog.resendSecondsFor(_logChannel, email.value, now: clock());
    if (wait == null) return false;
    codeSent.value = true;
    if (wait > 0) _startTimer(wait, remember: true);
    return true;
  }

  /// أُرسل رمز لهذا البريد قبل قليل: نعرض حقل الرمز مع ما تبقّى من العدّاد بدل زر الإرسال.
  bool _restoreRecentSend() {
    final allowedAt = _resendAllowedAt[_emailKey];
    if (allowedAt == null) return false;
    final remaining = allowedAt.difference(clock()).inSeconds;
    if (remaining <= 0) {
      _resendAllowedAt.remove(_emailKey);
      return false;
    }
    codeSent.value = true;
    _startTimer(remaining);
    return true;
  }

  String get _emailKey => email.value.trim().toLowerCase();

  Future<void> _loadEmail() async {
    if (!Get.isRegistered<ProfileRepository>()) return;
    try {
      final user = await Get.find<ProfileRepository>().fetchMe();
      email.value = user['email']?.toString().trim() ?? '';
    } catch (_) {}
  }

  void _onCodeChanged() {
    if (codeController.text.isNotEmpty) {
      errorMessage.value = null;
      codeRejected.value = false;
    }
    if (codeController.text.length == codeLength && !isVerifying.value && !verified.value) {
      unawaited(verify());
    }
  }

  Future<void> sendCode() async {
    if (isSending.value || resendSeconds.value > 0 || verified.value) return;
    isSending.value = true;
    errorMessage.value = null;
    codeRejected.value = false;
    try {
      final target = email.value;
      final result = await _auth.sendEmailVerificationCode();
      final wait = result.resendAfterSeconds ?? defaultResendSeconds;
      unawaited(VerificationSendLog.record(_logChannel, target, now: clock(), resendAfterSeconds: wait));
      if (isClosed) return;
      codeSent.value = true;
      _startTimer(wait, remember: true);
      // رمز التطوير يظهر في نسخة debug فقط.
      if (kDebugMode && (result.debugCode ?? '').isNotEmpty) {
        debugCodeHint.value = 'dev_otp'.trParams({'code': result.debugCode!});
      }
    } on ApiException catch (e) {
      if (isClosed) return;
      if (e.statusCode == 409) {
        // الخادم: البريد مؤكد مسبقاً.
        await _onVerified();
        return;
      }
      // نصوصنا المترجمة بدل رسالة Laravel الإنجليزية («Too Many Attempts.»).
      switch (e.statusCode) {
        case 429:
          // رمز سابق ما زال صالحاً على الأرجح: يُعرض حقله مع العدّاد.
          codeSent.value = true;
          _startTimer(e.retryAfterSeconds ?? defaultResendSeconds, remember: true);
          errorMessage.value = 'email_code_too_many'.tr;
        case 503:
          errorMessage.value = 'email_code_send_failed'.tr;
        default:
          errorMessage.value = e.message;
      }
    } catch (_) {
      errorMessage.value = 'email_code_send_failed'.tr;
    } finally {
      isSending.value = false;
    }
  }

  Future<void> verify() async {
    if (isVerifying.value || verified.value) return;
    final code = codeController.text.trim();
    if (code.length != codeLength) {
      _showCodeError('enter_full_otp'.tr);
      return;
    }
    isVerifying.value = true;
    errorMessage.value = null;
    try {
      await _auth.verifyEmailCode(code);
      await _onVerified();
    } on ApiException catch (e) {
      if (e.statusCode == 409) {
        await _onVerified();
        return;
      }
      _showCodeError(switch (e.statusCode) {
        422 => 'email_code_invalid'.tr,
        429 => 'email_code_too_many'.tr,
        _ => e.message,
      });
    } catch (_) {
      _showCodeError('connection_error'.tr);
    } finally {
      isVerifying.value = false;
    }
  }

  void _showCodeError(String message) {
    errorMessage.value = message;
    codeRejected.value = true;
    errorTick.value++;
    codeController.clear();
    codeFocus.requestFocus();
  }

  Future<void> _onVerified() async {
    verified.value = true;
    // 409 (مؤكد مسبقاً) لا يمر بـ verifyEmailCode — فيُحفظ هنا ليختفي خيار «تأكيد البريد».
    if (Get.isRegistered<TokenStorage>()) unawaited(Get.find<TokenStorage>().saveEmailVerified(true));
    _timer?.cancel();
    resendSeconds.value = 0;
    codeFocus.unfocus();
    // لحظة لرؤية علامة النجاح قبل المغادرة.
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (isClosed) return;
    // لا إشعار: الشاشة نفسها تعرض علامة النجاح قبل المغادرة.
    leave();
  }

  /// تخطٍّ أو انتهاء: بعد التسجيل → الرئيسية؛ وإلا رجوع.
  void leave() {
    if (fromRegister) {
      AppNavigation.goToRoot(tab: 2);
    } else {
      Get.back<void>();
    }
  }

  /// يغيّر البريد (بكلمة المرور الحالية) ثم يرسل رمزاً جديداً (زر الورقة: «حفظ وإرسال الرمز»).
  /// يُرجع أخطاء الحقول (`email` / `current_password`) أو null عند النجاح.
  Future<Map<String, String>?> changeEmail(String value, String currentPassword) async {
    final next = value.trim();
    final invalid = ProfileRepository.emailChangeFieldErrors(next, currentPassword);
    // البريد نفسه: لا شيء يتغيّر (ولا حاجة لكلمة المرور).
    if (next == email.value && invalid?['email'] == null) return null;
    if (invalid != null) return invalid;
    if (!Get.isRegistered<ProfileRepository>()) return {'email': 'error_unexpected'.tr};
    isSavingEmail.value = true;
    try {
      final errors = await Get.find<ProfileRepository>().changeEmail(next, currentPassword);
      if (errors != null) return errors;
      email.value = next;
      codeSent.value = false;
      codeController.clear();
      errorMessage.value = null;
      codeRejected.value = false;
      _timer?.cancel();
      resendSeconds.value = 0;
      unawaited(sendCode());
      return null;
    } finally {
      isSavingEmail.value = false;
    }
  }

  void _startTimer(int seconds, {bool remember = false}) {
    if (remember) _resendAllowedAt[_emailKey] = clock().add(Duration(seconds: seconds));
    _timer?.cancel();
    resendSeconds.value = seconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (resendSeconds.value <= 1) {
        resendSeconds.value = 0;
        t.cancel();
      } else {
        resendSeconds.value--;
      }
    });
  }

  @override
  void onClose() {
    _timer?.cancel();
    codeController.dispose();
    codeFocus.dispose();
    super.onClose();
  }
}
