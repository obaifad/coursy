import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/config/api_config.dart';
import '../../../core/locale/locale_rebuild.dart';
import '../../../core/responsive/responsive.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../core/utils/reset_identifier.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/otp_code_field.dart';
import '../controllers/forgot_password_controller.dart';
import '../widgets/password_field.dart';
import '../widgets/register_form_widgets.dart';
import '../../../widgets/clipped_text.dart';

/// رقم أو بريد داخل جملة عربية: يبقى من اليسار لليمين («093***790» لا تنقلب).
String _ltr(String value) => '\u2066$value\u2069';

class ForgotPasswordView extends GetView<ForgotPasswordController> {
  const ForgotPasswordView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = localeRebuildToken;
      final codeStep = controller.step.value == 1;
      return PopScope(
        // الرجوع من خطوة الرمز يعيد إلى الرقم/البريد بدل إغلاق الصفحة.
        canPop: !codeStep,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) controller.editLogin();
        },
        child: Scaffold(
          resizeToAvoidBottomInset: true,
          appBar: AppBar(title: ClippedText('forgot_title'.tr)),
          body: Container(
            decoration: const BoxDecoration(gradient: AppGradients.screenBg),
            child: AppMaxWidth(
              maxWidth: ResponsiveModals.dialogMaxWidth(context),
              child: ListView(
                key: ValueKey(codeStep),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + context.keyboardInset),
                children: [
                  const Icon(Icons.lock_reset_rounded, size: 56, color: AppColors.primary),
                  const SizedBox(height: 12),
                  _Intro(controller: controller),
                  const SizedBox(height: 20),
                  SoftCard(
                    child: codeStep ? _ResetStep(controller: controller) : _IdentifierStep(controller: controller),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.controller});
  final ForgotPasswordController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final codeStep = controller.step.value == 1;
      final sms = controller.channel.value == ResetChannel.sms;
      final sentBySms = controller.sentChannel.value == ResetChannel.sms;
      final to = controller.destination.value;
      return Column(
        children: [
          Text(
            (codeStep ? 'reset_code_heading' : (sms ? 'forgot_phone_heading' : 'forgot_email_heading')).tr,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppTextSize.xl, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            codeStep
                ? (sentBySms ? 'reset_code_desc_sms' : 'reset_code_desc_email').trParams({
                    'to': to == null ? '' : _ltr(to),
                  })
                : (sms ? 'forgot_phone_desc' : 'forgot_email_desc').tr,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, height: 1.5),
          ),
        ],
      );
    });
  }
}

/// كل خطوة داخل Obx خاص بها: قراءات `.value` هنا لا يتتبّعها Obx الأب (يُبنى هذا الويدجت لاحقاً).
class _IdentifierStep extends StatelessWidget {
  const _IdentifierStep({required this.controller});
  final ForgotPasswordController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final sms = controller.channel.value == ResetChannel.sms;
      final error = controller.errors['login'];
      final label = (sms ? 'reset_by_phone' : 'reset_by_email').tr;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ChannelSwitch(controller: controller),
          const SizedBox(height: 18),
          Text(
            label,
            style: AppFonts.tajawal(
              fontWeight: FontWeight.w700,
              fontSize: AppTextSize.sm,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          // الرقم والبريد يُكتبان من اليسار: الأيقونة والمثال في نفس الجهة.
          Directionality(
            textDirection: TextDirection.ltr,
            child: Semantics(
              label: label,
              child: TextField(
                controller: controller.loginController,
                readOnly: controller.isSending.value,
                keyboardType: sms ? TextInputType.phone : TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                autofillHints: [sms ? AutofillHints.telephoneNumber : AutofillHints.email],
                inputFormatters: [const AsciiDigitsFormatter(), if (sms) const PhoneLengthFormatter()],
                onChanged: controller.onLoginChanged,
                onSubmitted: (_) => controller.sendCode(),
                decoration: InputDecoration(
                  hintText: sms ? '0912345678' : 'name@example.com',
                  hintStyle: const TextStyle(color: AppColors.textSecondary, overflow: TextOverflow.clip),
                  filled: true,
                  fillColor: Colors.white,
                  prefixIcon: Icon(
                    sms ? Icons.phone_iphone_rounded : Icons.mail_outline_rounded,
                    color: AppColors.primary,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                  enabledBorder: _border(error == null ? AppColors.borderNeutral : AppColors.danger, 1),
                  focusedBorder: _border(error == null ? AppColors.primary : AppColors.danger, 2),
                ),
              ),
            ),
          ),
          if (error != null) _ErrorLine(error),
          const SizedBox(height: 16),
          RegisterGradientButton(
            label: 'send_reset_code'.tr,
            loading: controller.isSending.value,
            onPressed: controller.isSending.value ? null : controller.sendCode,
          ),
          if (controller.needsSupport.value) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => ExternalLauncher.openWebPage(ApiConfig.contactUrl),
              icon: const Icon(Icons.support_agent_rounded),
              label: Text('contact_us'.tr),
            ),
          ],
        ],
      );
    });
  }

  static OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.sm),
    borderSide: BorderSide(color: color, width: width),
  );
}

/// رسالة خطأ كاملة مهما طالت، باتجاه لغة التطبيق.
class _ErrorLine extends StatelessWidget {
  const _ErrorLine(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: AppFonts.tajawal(
          color: AppColors.dangerText,
          fontWeight: FontWeight.w700,
          fontSize: AppTextSize.sm,
          height: 1.45,
        ),
      ),
    ),
  );
}

class _ChannelSwitch extends StatelessWidget {
  const _ChannelSwitch({required this.controller});
  final ForgotPasswordController controller;

  @override
  Widget build(BuildContext context) {
    final current = controller.channel.value;
    Widget option(ResetChannel value, String label, IconData icon) {
      final selected = value == current;
      final color = selected ? AppColors.primaryInk : AppColors.textMuted;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: Material(
            color: selected ? AppColors.card : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              onTap: () => controller.setChannel(value),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 18, color: color),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: AppFonts.tajawal(fontWeight: FontWeight.w700, fontSize: AppTextSize.sm, color: color),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.indicatorFill, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(
        children: [
          option(ResetChannel.sms, 'reset_by_phone'.tr, Icons.sms_outlined),
          option(ResetChannel.email, 'reset_by_email'.tr, Icons.mail_outline_rounded),
        ],
      ),
    );
  }
}

class _ResetStep extends StatelessWidget {
  const _ResetStep({required this.controller});
  final ForgotPasswordController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final waiting = controller.resendIn.value;
    final busy = controller.isResetting.value || controller.isSending.value;
    final loginError = controller.errors['login'];
    final codeError = controller.errors['code'];
    final changeLabel = (controller.channel.value == ResetChannel.sms ? 'change_phone_number' : 'change_email').tr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (loginError != null) ...[
          Container(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ErrorLine(loginError),
                TextButton(
                  onPressed: busy ? null : controller.editLogin,
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(48, 48)),
                  child: Text(changeLabel),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Text(
          'reset_code_label'.tr,
          style: AppFonts.tajawal(fontWeight: FontWeight.w700, fontSize: AppTextSize.sm, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 10),
        _CodeBoxes(controller: controller, hasError: codeError != null, enabled: !busy),
        if (codeError != null) _ErrorLine(codeError),
        const SizedBox(height: 18),
        PasswordField(
          controller: controller.passwordController,
          label: 'new_password_label'.tr,
          hint: 'password_hint_min_6'.tr,
          error: controller.errors['password'],
          hidden: controller.hidePassword,
          action: TextInputAction.next,
          onChanged: controller.onPasswordChanged,
        ),
        const SizedBox(height: 14),
        PasswordField(
          controller: controller.confirmController,
          label: 'confirm_password'.tr,
          error: controller.errors['password_confirmation'],
          hidden: controller.hideConfirm,
          action: TextInputAction.done,
          onChanged: controller.onConfirmChanged,
          onSubmitted: controller.resetPassword,
        ),
        const SizedBox(height: 16),
        RegisterGradientButton(
          label: 'reset_password_button'.tr,
          loading: controller.isResetting.value,
          onPressed: busy ? null : controller.resetPassword,
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (loginError == null) TextButton(onPressed: busy ? null : controller.editLogin, child: Text(changeLabel)),
            TextButton(
              onPressed: waiting > 0 || busy ? null : controller.resendCode,
              // الافتراضي للزر المعطّل باهت جداً، والعدّاد معلومة تُقرأ.
              style: TextButton.styleFrom(disabledForegroundColor: AppColors.textMuted),
              child: Text(waiting > 0 ? 'resend_after'.trParams({'sec': '$waiting'}) : 'resend_otp'.tr),
            ),
          ],
        ),
      ],
    );
  }
}

/// الخانات تكتب في الحقل مباشرة، فيُمسح خطؤها بالاستماع إلى النص.
class _CodeBoxes extends StatefulWidget {
  const _CodeBoxes({required this.controller, required this.hasError, required this.enabled});
  final ForgotPasswordController controller;
  final bool hasError;
  final bool enabled;

  @override
  State<_CodeBoxes> createState() => _CodeBoxesState();
}

class _CodeBoxesState extends State<_CodeBoxes> {
  late String _last = widget.controller.codeController.text;

  @override
  void initState() {
    super.initState();
    widget.controller.codeController.addListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.codeController.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final text = widget.controller.codeController.text;
    if (text == _last) return; // المؤشر وحده تحرّك
    _last = text;
    widget.controller.onCodeChanged();
  }

  @override
  Widget build(BuildContext context) => OtpCodeField(
    controller: widget.controller.codeController,
    focusNode: widget.controller.codeFocus,
    length: ForgotPasswordController.codeLength,
    grouped: true,
    autofocus: false,
    hasError: widget.hasError,
    shakeTrigger: widget.controller.codeErrorTick.value,
    enabled: widget.enabled,
    semanticsLabel: 'reset_code_label'.tr,
  );
}
