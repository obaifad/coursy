import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/responsive/responsive.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../theme/app_system_ui.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/otp_code_field.dart';
import '../controllers/email_verification_controller.dart';
import '../widgets/change_email_sheet.dart';
import '../widgets/register_form_widgets.dart';

/// شاشة تأكيد البريد: أيقونة، البريد مع «تعديل»، ثم زر «إرسال الرمز» (لا إرسال عند الفتح)، وبعده
/// 6 خانات للرمز (تأكيد تلقائي عند اكتمالها)، عدّاد إعادة الإرسال، زر التأكيد، و«تخطي الآن».
class EmailVerificationView extends GetView<EmailVerificationController> {
  const EmailVerificationView({super.key});

  @override
  Widget build(BuildContext context) {
    // الرأس البنفسجي يمتد تحت شريط الحالة: أيقونات فاتحة (كانت داكنة فوق البنفسجي).
    return AppStatusBar(lightIcons: true, child: _page(context));
  }

  Widget _page(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      resizeToAvoidBottomInset: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppHeroHeader(
            title: 'verify_email_title'.tr,
            subtitle: 'verify_email_header_subtitle'.tr,
            badge: controller.mandatory ? null : 'optional_step_badge'.tr,
            // بعد التسجيل لا صفحة للرجوع إليها — «تخطي الآن» هو المخرج.
            onBack: controller.fromRegister ? null : Get.back,
          ),
          Expanded(
            child: AppMaxWidth(
              maxWidth: ResponsiveModals.dialogMaxWidth(context),
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, 20, 16, 24 + context.keyboardInset),
                children: [
                  SoftCard(
                    padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
                    child: Obx(
                      () => AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: controller.verified.value
                            ? const _VerifiedState(key: ValueKey('done'))
                            : _CodeForm(key: const ValueKey('form'), controller: controller),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Obx(
                    () => controller.verified.value
                        ? const SizedBox.shrink()
                        : Center(
                            child: TextButton(
                              onPressed: controller.mandatory ? controller.onLogout : controller.leave,
                              child: Text(
                                (controller.mandatory ? 'logout' : 'skip_for_now').tr,
                                style: AppFonts.tajawal(
                                  fontSize: AppTextSize.md,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeForm extends StatelessWidget {
  const _CodeForm({super.key, required this.controller});

  final EmailVerificationController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final sent = controller.codeSent.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: _MailIllustration()),
          const SizedBox(height: 18),
          Text(
            (sent ? 'verify_email_instruction' : 'verify_email_send_instruction').tr,
            textAlign: TextAlign.center,
            style: AppFonts.tajawal(fontSize: AppTextSize.md, color: AppColors.textSecondary, height: 1.5),
          ),
          const SizedBox(height: 4),
          _EmailRow(controller: controller),
          const SizedBox(height: 18),
          if (sent) ..._codeStep() else ..._sendStep(),
        ],
      );
    });
  }

  /// قبل أول رمز: الإرسال بقرار المستخدم.
  List<Widget> _sendStep() => [
    _Message(controller: controller),
    const SizedBox(height: 4),
    Obx(
      () => RegisterGradientButton(
        label: 'send_code_button'.tr,
        loading: controller.isSending.value,
        onPressed: controller.isSending.value ? null : controller.sendCode,
      ),
    ),
  ];

  List<Widget> _codeStep() => [
    Obx(
      () => OtpCodeField(
        controller: controller.codeController,
        focusNode: controller.codeFocus,
        length: EmailVerificationController.codeLength,
        hasError: controller.errorMessage.value != null,
        shakeTrigger: controller.errorTick.value,
        enabled: !controller.isVerifying.value,
        semanticsLabel: 'verify_email_code_label'.tr,
      ),
    ),
    _Message(controller: controller),
    const SizedBox(height: 20),
    Obx(
      () => RegisterGradientButton(
        label: 'verify_email_button'.tr,
        loading: controller.isVerifying.value,
        onPressed: controller.isVerifying.value ? null : controller.verify,
      ),
    ),
    const SizedBox(height: 14),
    _ResendRow(controller: controller),
  ];
}

class _EmailRow extends StatelessWidget {
  const _EmailRow({required this.controller});

  final EmailVerificationController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            controller.email.value.isEmpty ? '—' : controller.email.value,
            textDirection: TextDirection.ltr,
            style: AppFonts.tajawal(
              fontSize: AppTextSize.lg,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          TextButton.icon(
            onPressed: () => _showEditEmailSheet(context, controller),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.edit_rounded, size: 15),
            label: Text(
              'edit_email'.tr,
              style: AppFonts.tajawal(fontSize: AppTextSize.sm, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// خطأ الإرسال/التأكيد، أو رمز التطوير في نسخة debug.
class _Message extends StatelessWidget {
  const _Message({required this.controller});

  final EmailVerificationController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final error = controller.errorMessage.value;
      final hint = controller.debugCodeHint.value;
      return AnimatedSize(
        duration: const Duration(milliseconds: 180),
        child: error == null && hint == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 6),
                child: Text(
                  error ?? hint!,
                  textAlign: TextAlign.center,
                  style: AppFonts.tajawal(
                    fontSize: AppTextSize.sm,
                    fontWeight: FontWeight.w700,
                    color: error != null ? AppColors.dangerText : AppColors.successText,
                  ),
                ),
              ),
      );
    });
  }
}

class _ResendRow extends StatelessWidget {
  const _ResendRow({required this.controller});

  final EmailVerificationController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _buildRow());

  Widget _buildRow() {
    final muted = AppFonts.tajawal(fontSize: AppTextSize.sm, color: AppColors.textSecondary);
    if (controller.isSending.value) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 8),
          Text('email_code_sending'.tr, style: muted),
        ],
      );
    }
    if (controller.resendSeconds.value > 0) {
      return Text(
        'resend_code_in'.trParams({'time': controller.resendCountdown}),
        textAlign: TextAlign.center,
        style: muted,
      );
    }
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('didnt_get_code'.tr, style: muted),
        TextButton(
          onPressed: controller.sendCode,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            minimumSize: const Size(0, 36),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            'resend_code'.tr,
            style: AppFonts.tajawal(fontSize: AppTextSize.sm, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

/// مربع متدرّج بنفسجي ناعم بأيقونة بريد، وشارة درع صغيرة في الزاوية.
class _MailIllustration extends StatelessWidget {
  const _MailIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              gradient: AppGradients.primary,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              boxShadow: const [BoxShadow(color: AppColors.shadowPrimaryStrong, blurRadius: 18, offset: Offset(0, 8))],
            ),
            child: const Icon(Icons.mark_email_unread_rounded, color: Colors.white, size: 42),
          ),
          PositionedDirectional(
            bottom: 0,
            end: 0,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.card,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.surface, width: 3),
              ),
              child: const Icon(Icons.verified_user_rounded, color: AppColors.success, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

class _VerifiedState extends StatelessWidget {
  const _VerifiedState({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: const BoxDecoration(color: AppColors.successSoft, shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded, color: AppColors.success, size: 46),
          ),
          const SizedBox(height: 16),
          Text(
            'email_verified_title'.tr,
            style: AppFonts.tajawal(
              fontSize: AppTextSize.xl,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'email_verified_msg'.tr,
            textAlign: TextAlign.center,
            style: AppFonts.tajawal(fontSize: AppTextSize.sm, color: AppColors.textSecondary, height: 1.5),
          ),
        ],
      ),
    );
  }
}

/// تعديل البريد ثم إرسال رمز جديد إليه.
Future<void> _showEditEmailSheet(BuildContext context, EmailVerificationController controller) =>
    showChangeEmailSheet(context, initialEmail: controller.email.value, onSubmit: controller.changeEmail);
