import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/locale/plural.dart';
import '../../../core/models/app_models.dart';
import '../../../core/models/json_helpers.dart';
import '../../../core/responsive/responsive.dart';
import '../../../core/utils/session_length.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../theme/app_system_ui.dart';
import '../../../widgets/app_widgets.dart';
import '../../../widgets/course_thumb.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/numbered_step.dart';
import '../../auth/widgets/register_form_widgets.dart';
import '../../profile/widgets/profile_page_parts.dart';
import '../controllers/booking_controller.dart';

/// تأكيد الحجز: الدورة، ثم ماذا يحدث بعده، والسعر والزر ثابتان في الأسفل.
class CourseBookingView extends GetView<BookingController> {
  const CourseBookingView({super.key});

  static const double _cardOverlap = 48;

  @override
  Widget build(BuildContext context) {
    final course = controller.course;
    return AppStatusBar(
      lightIcons: true,
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: Column(
          children: [
            ProfileTopBar(title: 'confirm_booking'.tr),
            Expanded(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: CustomPaint(
                  painter: const ProfileBackdropPainter(_cardOverlap),
                  child: AppMaxWidth(
                    maxWidth: ResponsiveModals.dialogMaxWidth(context),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _CourseCard(course: course),
                          const SizedBox(height: 14),
                          const _NextStepsCard(),
                          const SizedBox(height: 14),
                          _PaymentNote(course: course),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _ConfirmBar(course: course),
          ],
        ),
      ),
    );
  }
}

typedef _Fact = ({IconData icon, String value, String label});

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course});

  final CourseModel course;

  /// ما نعرفه فقط، وثلاثة على الأكثر؛ المستوى يظهر حين ينقص الموعد أو الجلسات.
  List<_Fact> get _facts {
    final start = JsonHelpers.tryParseDateOnly(course.startDate);
    final now = DateTime.now();
    final sessions = course.sessionsCount ?? 0;
    final length = courseSessionLength(hours: course.durationHours ?? 0, sessions: sessions);
    final mode = course.studyType?.trim() ?? '';
    final (modeIcon, modeLabel) = switch (course.studyTypeCode?.trim().toLowerCase()) {
      'online' => (Icons.wifi_rounded, 'booking_mode_online'),
      'hybrid' => (Icons.sync_alt_rounded, 'booking_mode_hybrid'),
      _ => (Icons.storefront_rounded, 'booking_mode_offline'),
    };
    return [
      if (start != null)
        (
          icon: Icons.event_rounded,
          value: JsonHelpers.formatShortDate(course.startDate)!,
          label:
              (start.isBefore(DateTime(now.year, now.month, now.day)) ? 'booking_fact_started' : 'course_starts_short')
                  .tr,
        ),
      if (sessions > 0)
        (
          icon: Icons.menu_book_rounded,
          value: pluralTr('sessions_unit', sessions),
          label: length == null ? 'course_sessions_label'.tr : 'booking_per_session'.trParams({'length': length}),
        ),
      if (mode.isNotEmpty) (icon: modeIcon, value: mode, label: modeLabel.tr),
      if ((course.levelCode ?? '').trim().isNotEmpty)
        (icon: Icons.bar_chart_rounded, value: course.level.trim(), label: 'booking_fact_level'.tr),
    ].take(3).toList();
  }

  @override
  Widget build(BuildContext context) {
    final facts = _facts;
    return SoftCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CourseThumb(course: course, size: 64),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BidiText(
                        course.title,
                        style: AppFonts.tajawal(
                          fontSize: AppTextSize.lg,
                          fontWeight: FontWeight.w800,
                          height: 1.4,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (course.institute.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        CourseInstituteLine(course: course),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (facts.isNotEmpty) ...[
            const Divider(height: 1, thickness: 1, color: AppColors.surface),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, fact) in facts.indexed) ...[
                    if (i > 0) const VerticalDivider(width: 1, thickness: 1, color: AppColors.surface),
                    Expanded(child: _FactCell(fact: fact)),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FactCell extends StatelessWidget {
  const _FactCell({required this.fact});

  final _Fact fact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
      child: Column(
        children: [
          Icon(fact.icon, size: 20, color: AppColors.primary),
          const SizedBox(height: 5),
          Text(
            fact.value,
            textAlign: TextAlign.center,
            style: AppFonts.tajawal(
              fontSize: AppTextSize.sm,
              fontWeight: FontWeight.w800,
              height: 1.35,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            fact.label,
            textAlign: TextAlign.center,
            style: AppFonts.tajawal(fontSize: AppTextSize.xs, height: 1.35, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _NextStepsCard extends StatelessWidget {
  const _NextStepsCard();

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text('after_booking_title'.tr, style: AppTypography.sectionTitle())),
          const SizedBox(height: 14),
          for (final n in [1, 2, 3])
            NumberedStep(
              number: n,
              title: 'after_booking_$n'.tr,
              subtitle: 'after_booking_${n}_hint'.tr,
              active: n == 1,
              last: n == 3,
            ),
        ],
      ),
    );
  }
}

/// «لن تدفع شيئاً الآن» بالأخضر، أو تنبيه الدفعة المقدّمة إن كانت الدورة تتطلبها.
class _PaymentNote extends StatelessWidget {
  const _PaymentNote({required this.course});

  final CourseModel course;

  @override
  Widget build(BuildContext context) {
    final advance = course.requiresAdvancePayment;
    final ink = advance ? AppColors.warningText : AppColors.successText;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: advance ? AppColors.warningSoft : AppColors.successSoft,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        children: [
          Icon(advance ? Icons.info_outline_rounded : Icons.verified_user_rounded, size: 22, color: ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              (!advance
                      ? 'booking_no_payment_now'
                      : course.isOnline
                      ? 'after_booking_advance_online'
                      : 'after_booking_advance')
                  .tr,
              style: AppFonts.tajawal(fontSize: AppTextSize.sm, fontWeight: FontWeight.w700, height: 1.55, color: ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfirmBar extends GetView<BookingController> {
  const _ConfirmBar({required this.course});

  final CourseModel course;

  @override
  Widget build(BuildContext context) {
    final original = course.originalPriceLabel;
    return PageBottomBar(
      child: Row(
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.36),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    original ?? 'payment_amount_due'.tr,
                    style: AppFonts.tajawal(
                      fontSize: AppTextSize.xs,
                      height: 1.3,
                      color: AppColors.textSecondary,
                    ).copyWith(decoration: original == null ? null : TextDecoration.lineThrough),
                  ),
                  CoursePriceText(price: course.price, amountSize: AppTextSize.xxl, currencySize: AppTextSize.xs),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Obx(
              () => RegisterGradientButton(
                label: 'confirm_booking'.tr,
                loading: controller.isSubmitting.value,
                onPressed: controller.isSubmitting.value ? null : controller.confirmBooking,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
