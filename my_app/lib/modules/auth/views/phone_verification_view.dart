import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../widgets/otp_code_field.dart';
import '../controllers/phone_verification_controller.dart';
import '../widgets/change_email_sheet.dart';
import '../widgets/verification_orbit.dart';
import '../widgets/verification_page.dart';

/// تأكيد رقم الهاتف برمز SMS، بقالب [VerificationPage]. الخطوة 1 (قبل إرسال أي رمز) مع زر الإرسال.
class PhoneVerificationView extends GetView<PhoneVerificationController> {
  const PhoneVerificationView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final c = controller;
      final codeStep = c.step.value == 1;
      final sending = c.isSending.value;
      final verifying = c.isLoading.value;
      return VerificationPage(
        glyph: VerificationGlyph.message,
        step: c.step.value,
        onLeave: c.mandatory ? () => c.onLogout?.call() : Get.back<void>,
        confirmLogout: c.mandatory,
        title: (codeStep ? 'enter_otp' : 'confirm_phone').tr,
        message: (codeStep ? 'otp_sent_to' : 'otp_will_send').tr,
        placeholder: '@phone',
        value: '\u2066${formatPhoneForDisplay(c.phone)}\u2069',
        // «تغيير الرقم» في الخطوتين: من كتب رقمه خطأ لا يصله رمز أصلاً.
        change: VerificationLink(
          'change_number'.tr,
          sending || verifying
              ? null
              : () => showChangePhoneSheet(context, initialPhone: c.phone, onSubmit: c.changeNumber),
        ),
        code: !codeStep
            ? null
            : Column(
                children: [
                  OtpCodeField(
                    controller: c.otpController,
                    focusNode: c.codeFocus,
                    length: PhoneVerificationController.codeLength,
                    grouped: true,
                    // بلا فتح لوحة المفاتيح تلقائياً: الشاشة تظهر كاملة، والرسالة تحتاج لحظات لتصل.
                    autofocus: false,
                    hasError: c.codeRejected.value,
                    shakeTrigger: c.errorTick.value,
                    enabled: !verifying,
                    semanticsLabel: 'verify_email_code_label'.tr,
                  ),
                  VerificationDebugHint(c.debugOtpHint.value),
                ],
              ),
        error: c.errorMessage.value,
        resend: codeStep
            ? VerificationResend(seconds: c.resendSeconds.value, sending: sending, onPressed: c.sendCode)
            : null,
        button: codeStep
            ? VerificationButton('confirm_code'.tr, c.verifyCode, loading: verifying)
            : VerificationButton('send_otp'.tr, c.sendCode, loading: sending),
        secondary: c.mandatory
            ? VerificationLink('verify_by_email_instead'.tr, c.onUseEmail)
            : (codeStep ? null : VerificationLink('skip_for_now'.tr, Get.back<void>)),
      );
    });
  }
}

/// 0912345678 ← 0912 345 678. أي صيغة أخرى تبقى كما هي.
@visibleForTesting
String formatPhoneForDisplay(String phone) {
  final match = RegExp(r'^(09\d{2})(\d{3})(\d{3})$').firstMatch(phone.trim());
  return match == null ? phone : '${match[1]} ${match[2]} ${match[3]}';
}
