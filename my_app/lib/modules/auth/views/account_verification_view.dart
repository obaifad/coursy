import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../widgets/design_system.dart';
import '../controllers/account_verification_controller.dart';
import '../widgets/change_email_sheet.dart';
import '../widgets/verification_orbit.dart';
import '../widgets/verification_page.dart';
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
    final addEmail = channel == VerificationChannel.addEmail;
    return VerificationPage(
      glyph: addEmail ? VerificationGlyph.mail : VerificationGlyph.message,
      onLeave: controller.logout,
      confirmLogout: true,
      title: 'verify_account_title'.tr,
      message: (addEmail ? 'verify_account_add_email' : 'verify_account_subtitle').tr,
      body: switch (channel) {
        VerificationChannel.failed => AppLoadErrorState(
          message: 'connection_error'.tr,
          onRetry: controller.load,
          compact: true,
        ),
        VerificationChannel.loading => const Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Center(child: AppInlineLoader()),
        ),
        _ => null,
      },
      button: addEmail
          ? VerificationButton(
              'add_email'.tr,
              () =>
                  showChangeEmailSheet(context, initialEmail: '', title: 'add_email'.tr, onSubmit: controller.addEmail),
            )
          : null,
      secondary: VerificationLink('logout'.tr, () => confirmVerificationLogout(context, controller.logout)),
    );
  }
}
