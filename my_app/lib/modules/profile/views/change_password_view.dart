import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../auth/widgets/password_field.dart';
import '../../auth/widgets/verification_orbit.dart';
import '../../auth/widgets/verification_page.dart';
import '../controllers/change_password_controller.dart';

/// تغيير كلمة المرور، بقالب شاشات التأكيد ([VerificationPage]) مع قفل في الرسمة.
class ChangePasswordView extends GetView<ChangePasswordController> {
  const ChangePasswordView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final c = controller;
      if (c.done.value) {
        return VerificationPage(
          glyph: VerificationGlyph.done,
          title: 'password_changed_title'.tr,
          message: 'password_changed_msg'.tr,
          button: VerificationButton('done'.tr, Get.back<void>),
        );
      }
      final saving = c.isSaving.value;
      return VerificationPage(
        glyph: VerificationGlyph.lock,
        title: 'change_password'.tr,
        message: 'change_password_hint'.tr,
        onLeave: Get.back<void>,
        body: Padding(
          padding: const EdgeInsets.only(top: 14),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PasswordField(
                  controller: c.currentController,
                  label: 'current_password'.tr,
                  error: c.errors['current_password'],
                  hidden: c.hideCurrent,
                  action: TextInputAction.next,
                  autofillHint: AutofillHints.password,
                  enabled: !saving,
                  onChanged: c.onCurrentChanged,
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: saving ? null : () => Get.toNamed<void>(AppRoutes.forgotPassword),
                    child: Text(
                      'forgot_current_password'.tr,
                      style: AppFonts.tajawal(
                        fontSize: AppTextSize.sm,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryInk,
                      ),
                    ),
                  ),
                ),
                PasswordField(
                  controller: c.passwordController,
                  label: 'new_password_label'.tr,
                  error: c.errors['password'],
                  hidden: c.hidePassword,
                  action: TextInputAction.next,
                  enabled: !saving,
                  onChanged: c.onPasswordChanged,
                ),
                const SizedBox(height: 8),
                PasswordStrengthBar(c.strength.value),
                const SizedBox(height: 14),
                PasswordField(
                  controller: c.confirmController,
                  label: 'confirm_new_password'.tr,
                  error: c.errors['password_confirmation'],
                  hidden: c.hideConfirm,
                  action: TextInputAction.done,
                  enabled: !saving,
                  matched: c.confirmed.value,
                  onChanged: c.onConfirmChanged,
                  onSubmitted: c.save,
                ),
                if (c.generalError.value != null) VerificationError(c.generalError.value!),
              ],
            ),
          ),
        ),
        button: VerificationButton('save_password'.tr, c.save, loading: saving),
      );
    });
  }
}
