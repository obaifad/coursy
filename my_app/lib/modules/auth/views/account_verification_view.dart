import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/responsive/responsive.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../theme/app_system_ui.dart';
import '../../../widgets/design_system.dart';
import '../controllers/account_verification_controller.dart';
import '../widgets/change_email_sheet.dart';
import '../widgets/register_form_widgets.dart';
import 'email_verification_view.dart';
import 'phone_verification_view.dart';

/// التحقق الإجباري قبل الرئيسية: نفس شاشتي الهاتف والبريد بلا «تخطي»، أو إضافة بريد لحساب بلا بريد.
class AccountVerificationView extends GetView<AccountVerificationController> {
  const AccountVerificationView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => switch (controller.channel.value) {
        VerificationChannel.phone => const PhoneVerificationView(),
        VerificationChannel.email => const EmailVerificationView(),
        final other => _page(context, other),
      },
    );
  }

  Widget _page(BuildContext context, VerificationChannel channel) {
    return AppStatusBar(
      lightIcons: true,
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppHeroHeader(title: 'verify_account_title'.tr, subtitle: 'verify_account_subtitle'.tr),
            Expanded(
              child: AppMaxWidth(
                maxWidth: ResponsiveModals.dialogMaxWidth(context),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                  children: [
                    switch (channel) {
                      VerificationChannel.failed => AppLoadErrorState(
                        message: 'connection_error'.tr,
                        onRetry: controller.load,
                      ),
                      VerificationChannel.addEmail => _addEmail(context),
                      _ => const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: AppInlineLoader()),
                      ),
                    },
                    const SizedBox(height: 12),
                    TextButton(onPressed: controller.logout, child: Text('logout'.tr)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _addEmail(BuildContext context) => SoftCard(
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.mark_email_unread_outlined, size: 56, color: AppColors.primary),
        const SizedBox(height: 16),
        Text(
          'verify_account_add_email'.tr,
          textAlign: TextAlign.center,
          style: AppFonts.tajawal(fontSize: AppTextSize.md, color: AppColors.textSecondary, height: 1.5),
        ),
        const SizedBox(height: 18),
        RegisterGradientButton(
          label: 'add_email'.tr,
          onPressed: () =>
              showChangeEmailSheet(context, initialEmail: '', title: 'add_email'.tr, onSubmit: controller.addEmail),
        ),
      ],
    ),
  );
}
