import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/utils/password_strength.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../theme/app_motion.dart';
import 'register_form_widgets.dart';

/// حقل كلمة مرور بزر إظهار/إخفاء. [matched] يضيف علامة خضراء (التأكيد مطابق).
class PasswordField extends StatelessWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    required this.hidden,
    required this.action,
    required this.onChanged,
    this.hint,
    this.error,
    this.onSubmitted,
    this.autofillHint = AutofillHints.newPassword,
    this.enabled = true,
    this.matched = false,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? error;
  final RxBool hidden;
  final TextInputAction action;
  final ValueChanged<String> onChanged;
  final VoidCallback? onSubmitted;
  final String autofillHint;
  final bool enabled;
  final bool matched;

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => TextField(
        controller: controller,
        readOnly: !enabled,
        obscureText: hidden.value,
        // «Damas2027!» الظاهرة لا تنقلب في العربية، وتبقى جهة الكتابة كباقي الحقول.
        textDirection: TextDirection.ltr,
        textAlign: Directionality.of(context) == TextDirection.rtl ? TextAlign.right : TextAlign.left,
        textInputAction: action,
        autofillHints: [autofillHint],
        onChanged: onChanged,
        onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
        decoration: RegisterDecor.fieldDecoration(
          label: label,
          hint: hint,
          errorText: error,
          prefixIcon: matched
              ? const Icon(Icons.check_circle_rounded, color: AppColors.success)
              : const Icon(Icons.lock_outline_rounded, color: AppColors.primary),
          suffixIcon: IconButton(
            tooltip: 'toggle_password_visibility'.tr,
            onPressed: hidden.toggle,
            icon: Icon(
              hidden.value ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// شريط قوة كلمة المرور: نصيحة فقط، والشرط الوحيد يبقى الطول الأدنى.
class PasswordStrengthBar extends StatelessWidget {
  const PasswordStrengthBar(this.strength, {super.key});
  final PasswordStrength strength;

  @override
  Widget build(BuildContext context) {
    final (color, textColor, label) = switch (strength) {
      PasswordStrength.tooShort => (AppColors.indicatorFill, AppColors.textSecondary, 'password_min_short'),
      PasswordStrength.weak => (AppColors.danger, AppColors.dangerText, 'password_weak'),
      PasswordStrength.medium => (AppColors.ratingStar, AppColors.textPrimary, 'password_medium'),
      PasswordStrength.strong => (AppColors.success, AppColors.successText, 'password_strong'),
    };
    return Row(
      children: [
        for (var i = 1; i <= 3; i++)
          Expanded(
            child: AnimatedContainer(
              duration: AppMotion.normal,
              height: 5,
              margin: const EdgeInsetsDirectional.only(end: 5),
              decoration: BoxDecoration(
                color: i <= strength.index ? color : AppColors.indicatorFill,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
            ),
          ),
        const SizedBox(width: 6),
        Flexible(
          flex: 2,
          child: Text(
            label.tr,
            style: AppFonts.tajawal(fontSize: AppTextSize.sm, fontWeight: FontWeight.w700, color: textColor),
          ),
        ),
      ],
    );
  }
}
