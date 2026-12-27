import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../auth/widgets/auth_phone_page.dart';
import '../../auth/widgets/login_hero_header.dart';
import '../../auth/widgets/login_page_metrics.dart';
import '../../auth/widgets/register_form_widgets.dart';

/// «دوراتي» للزائر: رأس شاشة الدخول نفسه، وتحته ما سيجده هنا ودعوة لإنشاء حساب أو الدخول.
class MyCoursesGuestView extends StatelessWidget {
  const MyCoursesGuestView({super.key});

  @override
  Widget build(BuildContext context) {
    final metrics = LoginPageMetrics.of(context);
    return ColoredBox(
      color: AppColors.surface,
      child: AuthPhonePage(
        metrics: metrics,
        header: LoginHeroHeader(
          metrics: metrics,
          title: 'my_courses'.tr,
          subtitle: 'guest_courses_subtitle'.tr,
          short: true,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            boxShadow: RegisterDecor.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatusRow(icon: Icons.schedule_rounded, title: 'tab_pending'.tr, text: 'guest_pending_text'.tr),
              _StatusRow(
                icon: Icons.check_circle_outline_rounded,
                title: 'tab_confirmed'.tr,
                text: 'guest_confirmed_text'.tr,
              ),
              _StatusRow(icon: Icons.flag_outlined, title: 'tab_done'.tr, text: 'guest_done_text'.tr),
              const SizedBox(height: 12),
              RegisterGradientButton(label: 'register_free'.tr, onPressed: () => Get.toNamed<void>(AppRoutes.register)),
              const SizedBox(height: 12),
              RegisterGhostButton(
                label: 'have_account_login'.tr,
                primaryText: true,
                onPressed: () => Get.toNamed<void>(AppRoutes.login),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(icon, color: AppColors.primaryInk, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppFonts.tajawal(
                      fontSize: AppTextSize.lg,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      height: 1.3,
                    ),
                  ),
                  Text(
                    text,
                    style: AppFonts.tajawal(fontSize: AppTextSize.sm, color: AppColors.textSecondary, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
