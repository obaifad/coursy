import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/data/repositories/auth_repository.dart';
import '../../../core/data/repositories/profile_repository.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/storage/verification_send_log.dart';
import '../../../core/utils/app_toast.dart';
import '../../profile/controllers/profile_controller.dart';

class PhoneVerificationController extends GetxController {
  PhoneVerificationController({this.mandatory = false, this.onLogout, this.onUseEmail});

  /// داخل شاشة التحقق الإجباري: لا «تخطي»؛ المخارج هي البريد ([onUseEmail]) أو الخروج ([onLogout]).
  final bool mandatory;
  final VoidCallback? onLogout;
  final VoidCallback? onUseEmail;

  final AuthRepository _authRepository = Get.find();
  final TokenStorage _tokenStorage = Get.find();

  final otpController = TextEditingController();
  final codeFocus = FocusNode();
  final isLoading = false.obs;
  final isSending = false.obs;
  final errorMessage = RxnString();

  /// الخطأ من الرمز نفسه (لا من الإرسال): الخانات حمراء حتى يبدأ بكتابة رمز آخر.
  final codeRejected = false.obs;

  /// يزيد مع كل رمز خاطئ — يهزّ خانات الرمز.
  final errorTick = 0.obs;
  final step = 0.obs;
  final resendSeconds = 0.obs;
  final debugOtpHint = RxnString();

  /// الرمز دائماً 6 أرقام.
  static const codeLength = 6;

  Timer? _timer;

  String get phone => _tokenStorage.userPhone.value ?? '';

  @override
  void onInit() {
    super.onInit();
    final argPhone = Get.arguments?.toString();
    if (argPhone != null && argPhone.isNotEmpty) {
      _tokenStorage.userPhone.value = argPhone;
    }
    otpController.addListener(_clearCodeError);
    // العودة إلى الخانات بعد رمز خاطئ: تبدأ فارغة بدل حذف الأرقام واحداً واحداً.
    codeFocus.addListener(() {
      if (codeFocus.hasFocus && codeRejected.value) otpController.clear();
    });
    if (mandatory) unawaited(_sendOnOpen());
  }

  String _rejectedCode = '';

  void _clearCodeError() {
    // تحريك المؤشر يُبلّغ أيضاً: الخطأ يبقى ما دام الرمز نفسه لم يتغيّر.
    if (!codeRejected.value || otpController.text == _rejectedCode) return;
    codeRejected.value = false;
    errorMessage.value = null;
  }

  void _rejectCode(String message) {
    _rejectedCode = otpController.text;
    codeRejected.value = true;
    errorMessage.value = message;
    errorTick.value++;
  }

  static const _logChannel = 'phone';

  /// التحقق الإجباري: الرمز يُرسل عند الفتح، إلا إن كان رمز سابق لهذا الرقم ما زال صالحاً فيُعرض حقله.
  Future<void> _sendOnOpen() async {
    if (phone.isEmpty) return;
    final wait = VerificationSendLog.resendSecondsFor(_logChannel, phone, now: DateTime.now());
    if (wait == null) return sendCode(automatic: true);
    step.value = 1;
    if (wait > 0) _startResendTimer(wait);
  }

  /// [automatic]: بلا إشعار نجاح — الشاشة نفسها تنتقل إلى حقل الرمز.
  Future<void> sendCode({bool automatic = false}) async {
    if (isSending.value) return;
    if (phone.isEmpty) {
      AppToast.show('alert'.tr, 'no_phone_on_account'.tr);
      return;
    }

    isSending.value = true;
    errorMessage.value = null;
    codeRejected.value = false;
    try {
      final target = phone;
      final result = await _authRepository.sendMobileVerificationCode();
      // مهلة «إعادة الإرسال» لا مدة صلاحية الرمز (10 دقائق).
      final wait = result.resendAfterSeconds ?? 60;
      unawaited(VerificationSendLog.record(_logChannel, target, now: DateTime.now(), resendAfterSeconds: wait));
      if (isClosed) return;
      step.value = 1;
      _startResendTimer(wait);
      // رمز التطوير يُعرض في نسخة debug فقط — لا يظهر للمستخدم حتى لو أرجعه الخادم.
      if (kDebugMode && result.debugCode != null && result.debugCode!.isNotEmpty) {
        debugOtpHint.value = 'dev_otp'.trParams({'code': result.debugCode!});
      }
      if (!automatic) AppToast.show('verified_success'.tr, result.message, kind: ToastKind.success);
    } on ApiException catch (e) {
      if (isClosed) return;
      if (e.statusCode == 409) {
        // الرقم مؤكد أصلاً.
        await _tokenStorage.markPhoneVerified();
        AppToast.show('verified_success'.tr, e.message, kind: ToastKind.success);
        mandatory ? AppNavigation.goToRoot(tab: 2) : Get.back();
        return;
      }
      // نصّنا المترجم بدل «Too Many Attempts.».
      final message = e.statusCode == 429 ? 'email_code_too_many'.tr : e.message;
      errorMessage.value = message;
      if (!automatic) AppToast.show('error'.tr, message);
    } catch (_) {
      if (isClosed) return;
      errorMessage.value = 'otp_send_failed'.tr;
      if (!automatic) AppToast.show('error'.tr, 'otp_send_failed'.tr);
    } finally {
      isSending.value = false;
    }
  }

  Future<void> verifyCode() async {
    final code = otpController.text.trim();
    if (code.length != codeLength) {
      _rejectCode('enter_full_otp'.tr);
      return;
    }

    codeFocus.unfocus();
    isLoading.value = true;
    errorMessage.value = null;
    codeRejected.value = false;
    try {
      await _authRepository.verifyMobileCode(code);
      await _tokenStorage.markPhoneVerified();
      AppNavigation.goToRoot(tab: mandatory ? 2 : null);
      AppToast.show('verified_success'.tr, 'phone_verified_msg'.tr, kind: ToastKind.success);
    } on ApiException catch (e) {
      if (isClosed) return;
      _rejectCode(e.message);
      // 429: نفدت المحاولات الخمس — نتيح طلب رمز جديد فوراً.
      if (e.statusCode == 429) {
        _timer?.cancel();
        resendSeconds.value = 0;
      }
    } catch (_) {
      if (isClosed) return;
      // انقطاع أو خطأ عام: الرمز نفسه قد يكون صحيحاً، فلا تُلوَّن الخانات.
      errorMessage.value = 'otp_verify_failed'.tr;
    } finally {
      isLoading.value = false;
    }
  }

  /// رقم مكتوب خطأ أو لا تصله الرسائل: يُحفظ الجديد ثم يُرسل الرمز إليه. يُرجع أخطاء الحقول أو null.
  Future<Map<String, String>?> changeNumber(String value, String currentPassword) async {
    final errors = await Get.find<ProfileRepository>().changePhone(value, currentPassword);
    if (errors != null || isClosed) return errors;
    // «تعديل الملف الشخصي» يعيد إرسال الرقم مع كل حفظ، فلا يبقى فيه الرقم القديم.
    if (Get.isRegistered<ProfileController>()) Get.find<ProfileController>().phoneController.text = phone;
    // الرمز السابق كان للرقم القديم.
    _timer?.cancel();
    resendSeconds.value = 0;
    otpController.clear();
    debugOtpHint.value = null;
    step.value = 0;
    unawaited(sendCode());
    return null;
  }

  void _startResendTimer(int seconds) {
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
    otpController.dispose();
    codeFocus.dispose();
    super.onClose();
  }
}
