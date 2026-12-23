import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../widgets/otp_code_field.dart';
import '../controllers/email_verification_controller.dart';
import '../widgets/change_email_sheet.dart';
import '../widgets/verification_orbit.dart';
import '../widgets/verification_page.dart';

/// تأكيد البريد، بنفس قالب تأكيد الرقم ([VerificationPage]). اختيارياً: لا إرسال عند الفتح، بل زر «إرسال رمز
/// التحقق»؛ وبعده 6 خانات تُؤكَّد تلقائياً عند اكتمالها.
class EmailVerificationView extends GetView<EmailVerificationController> {
  const EmailVerificationView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final c = controller;
      if (c.verified.value) {
        return VerificationPage(
          glyph: VerificationGlyph.done,
          title: 'email_verified_title'.tr,
          message: 'email_verified_msg'.tr,
        );
      }
      final codeStep = c.codeSent.value;
      final sending = c.isSending.value;
      final verifying = c.isVerifying.value;
      final email = c.email.value;
      return VerificationPage(
        glyph: VerificationGlyph.mail,
        step: codeStep ? 1 : 0,
        onLeave: c.mandatory ? () => c.onLogout?.call() : c.leave,
        confirmLogout: c.mandatory,
        title: (codeStep ? 'enter_otp' : 'verify_email_title').tr,
        message: (codeStep ? 'otp_sent_to' : 'otp_will_send').tr,
        placeholder: '@phone',
        value: email.isEmpty ? '—' : '\u2066$email\u2069',
        change: VerificationLink(
          'change_email'.tr,
          sending || verifying
              ? null
              : () => showChangeEmailSheet(context, initialEmail: c.email.value, onSubmit: c.changeEmail),
        ),
        code: !codeStep
            ? null
            : Column(
                children: [
                  OtpCodeField(
                    controller: c.codeController,
                    focusNode: c.codeFocus,
                    length: EmailVerificationController.codeLength,
                    grouped: true,
                    autofocus: false,
                    hasError: c.codeRejected.value,
                    shakeTrigger: c.errorTick.value,
                    enabled: !verifying,
                    semanticsLabel: 'verify_email_code_label'.tr,
                  ),
                  VerificationDebugHint(c.debugCodeHint.value),
                ],
              ),
        error: c.errorMessage.value,
        resend: codeStep
            ? VerificationResend(seconds: c.resendSeconds.value, sending: sending, onPressed: c.sendCode)
            : null,
        button: codeStep
            ? VerificationButton('confirm_code'.tr, c.verify, loading: verifying)
            : VerificationButton('send_otp'.tr, c.sendCode, loading: sending),
        secondary: c.mandatory
            ? VerificationLink('logout'.tr, () => confirmVerificationLogout(context, c.onLogout))
            : VerificationLink('skip_for_now'.tr, c.leave),
      );
    });
  }
}
