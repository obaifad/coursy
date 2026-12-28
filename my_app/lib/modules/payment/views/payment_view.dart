import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/locale/locale_rebuild.dart';
import '../../../core/models/app_models.dart';
import '../../../core/models/json_helpers.dart';
import '../../../core/responsive/responsive.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../core/utils/reset_identifier.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../theme/app_system_ui.dart';
import '../../../widgets/app_dialog.dart';
import '../../../widgets/app_skeletons.dart';
import '../../../widgets/app_widgets.dart';
import '../../../widgets/course_thumb.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/numbered_step.dart';
import '../../auth/widgets/register_form_widgets.dart';
import '../../profile/widgets/profile_page_parts.dart';
import '../controllers/payment_controller.dart';
import '../../../widgets/clipped_text.dart';
import '../../../widgets/contact_icons.dart';

String _money(double value, String currency) {
  final unit = currency.toUpperCase() == 'SYP' ? 'currency_syp'.tr : currency;
  return '${JsonHelpers.groupThousands(value.round())} $unit';
}

/// الدفع: المبلغ وحالته في الرأس، ثم لأي دورة، ثم كيف يُدفع (في المعهد أو عبر شام كاش بثلاث خطوات).
class PaymentView extends GetView<PaymentController> {
  const PaymentView({super.key});

  /// ما تنزله الخلفية البنفسجية خلف أول بطاقة.
  static const double _cardOverlap = 40;

  @override
  Widget build(BuildContext context) {
    return AppStatusBar(
      lightIcons: true,
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: Obx(() {
          final _ = localeRebuildToken;
          final data = controller.details.value;
          return Column(
            children: [
              ProfileTopBar(title: 'payment_title'.tr),
              Expanded(
                child: data != null
                    ? _content(context, data)
                    : controller.isLoading.value
                    ? const AppListSkeleton(itemCount: 3)
                    : _PaymentError(message: controller.errorMessage.value ?? 'error_unexpected'.tr),
              ),
              if (data != null && !data.isPaid && data.shamcash.canPay) const _SubmitBar(),
            ],
          );
        }),
      ),
    );
  }

  Widget _content(BuildContext context, PaymentDetailsModel data) {
    final course = controller.course;
    return RefreshIndicator(
      onRefresh: controller.load,
      color: AppColors.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.only(bottom: AppLayout.scrollBottomInset(context)),
        children: [
          CustomPaint(
            painter: const ProfileHeaderPainter(_cardOverlap),
            child: _constrained(context, _AmountHeader(data: data)),
          ),
          _constrained(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (course != null) ...[_CourseCard(course: course), const SizedBox(height: 14)],
                if (!data.isPaid && data.advanceAmount > 0) ...[_AdvanceCard(data: data), const SizedBox(height: 14)],
                if (data.isPaid)
                  const _PaidCard()
                else if (data.shamcash.canPay)
                  _ShamCashCard(data: data)
                else
                  _PayDirectCard(
                    advanceRequired: data.advanceRequiredButUnavailable,
                    onlineCourse: data.shamcash.isOnlineCourse || (course?.isOnline ?? false),
                  ),
                if (data.payments.isNotEmpty) ...[const SizedBox(height: 14), _HistoryCard(data: data)],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _constrained(BuildContext context, Widget child) => AppMaxWidth(
    maxWidth: ResponsiveModals.dialogMaxWidth(context),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: child),
  );
}

class _PaymentError extends GetView<PaymentController> {
  const _PaymentError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      message: message,
      icon: Icons.error_outline_rounded,
      action: SizedBox(
        width: 200,
        child: RegisterGradientButton(label: 'retry'.tr, onPressed: controller.load),
      ),
    );
  }
}

/// المبلغ المطلوب كبيراً وحالته، وتحته شريط بما دُفع من سعر الدورة.
class _AmountHeader extends StatelessWidget {
  const _AmountHeader({required this.data});

  final PaymentDetailsModel data;

  @override
  Widget build(BuildContext context) {
    final (status, bg, fg) = switch (data.paymentStatus) {
      'paid' => ('payment_status_paid', AppColors.successSoft, AppColors.successText),
      'partial' => ('payment_status_partial', AppColors.warningFill, AppColors.warningText),
      _ => ('payment_status_unpaid', AppColors.dangerSoft, AppColors.dangerText),
    };
    // دورة لم يحدد المعهد سعرها بعد: «السعر قريباً» بدل «المتبقي 0».
    final priced = data.amountDue > 0;
    final amount = data.isPaid ? data.amountPaid : data.amountToSendNow;
    final small = AppFonts.tajawal(
      fontSize: AppTextSize.sm,
      fontWeight: FontWeight.w500,
      height: 1.4,
      color: Colors.white,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            (data.isPaid
                    ? 'payment_paid'
                    : !priced
                    ? 'payment_amount_due'
                    : data.hasPendingAdvance
                    ? 'payment_required_now'
                    : 'payment_remaining')
                .tr,
            textAlign: TextAlign.center,
            style: small,
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              priced || data.isPaid ? _money(amount, data.currency) : 'price_on_request'.tr,
              style: AppFonts.tajawal(
                fontSize: AppTextSize.display,
                fontWeight: FontWeight.w800,
                height: 1.35,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.full)),
              child: Text(
                status.tr,
                style: AppFonts.tajawal(color: fg, fontWeight: FontWeight.w700, fontSize: AppTextSize.xs, height: 1.4),
              ),
            ),
          ),
          if (priced) ...[
            const SizedBox(height: 14),
            ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.full),
                child: LinearProgressIndicator(
                  value: (data.amountPaid / data.amountDue).clamp(0, 1).toDouble(),
                  minHeight: 8,
                  color: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: 0.28),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              children: [
                Text('${'payment_paid'.tr}: ${_money(data.amountPaid, data.currency)}', style: small),
                Text('${'payment_amount_due'.tr}: ${_money(data.amountDue, data.currency)}', style: small),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// لأي دورة هذا الدفع؛ والضغط يفتح صفحتها.
class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course});

  final CourseModel course;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: SoftCard.radius,
        onTap: course.id > 0 ? () => Get.toNamed(AppRoutes.courseDetails, arguments: course.id) : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              CourseThumb(course: course),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClippedText(
                      course.title,
                      maxLines: 2,
                      style: AppFonts.tajawal(
                        fontSize: AppTextSize.md,
                        fontWeight: FontWeight.w800,
                        height: 1.4,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (course.institute.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      CourseInstituteLine(course: course),
                    ],
                  ],
                ),
              ),
              if (course.id > 0) const Icon(Icons.chevron_right_rounded, size: 22, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

/// الدفعة المقدّمة وما يبقى بعدها للمعهد.
class _AdvanceCard extends StatelessWidget {
  const _AdvanceCard({required this.data});

  final PaymentDetailsModel data;

  @override
  Widget build(BuildContext context) {
    return _PayCard(
      child: Column(
        children: [
          _AmountRow(label: 'payment_advance'.tr, value: _money(data.advanceAmount, data.currency)),
          if (data.hasPendingAdvance)
            _AmountRow(
              label: 'payment_remaining_at_institute'.tr,
              value: _money(data.remainingAtInstitute, data.currency),
            ),
        ],
      ),
    );
  }
}

/// بطاقة موحّدة لصفحة الدفع: خلفية بيضاء، حد خفيف، ظل ناعم، زوايا 20.
class _PayCard extends StatelessWidget {
  const _PayCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.07)),
        boxShadow: const [
          BoxShadow(color: AppColors.shadowPrimary, blurRadius: 20, offset: Offset(0, 8)),
          BoxShadow(color: AppColors.shadowNeutralSoft, blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: child,
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppFonts.tajawal(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
                fontSize: AppTextSize.md,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // بلا Flexible: كان يقتسم السطر مع التسمية فيقف المبلغ في منتصفه.
          Text(
            value,
            style: AppFonts.tajawal(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: AppTextSize.md,
            ),
          ),
        ],
      ),
    );
  }
}

/// الدفع عبر شام كاش: انسخ العنوان، أرسل المبلغ، اكتب رقم العملية (والزر ثابت أسفل الصفحة).
class _ShamCashCard extends GetView<PaymentController> {
  const _ShamCashCard({required this.data});

  final PaymentDetailsModel data;

  void _showQr(String qr) {
    Get.dialog<void>(
      AppDialog(
        icon: Icons.qr_code_2_rounded,
        title: 'payment_qr_title'.tr,
        message: 'payment_scan_qr'.tr,
        detail: Center(
          child: QrImageView(data: qr, size: 200, backgroundColor: Colors.white),
        ),
        confirmLabel: 'dialog_close'.tr,
        onConfirm: () => Get.back<void>(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shamcash = data.shamcash;
    final qr = shamcash.qrPayload;
    final soft = TextButton.styleFrom(
      backgroundColor: AppColors.surfaceVariant,
      foregroundColor: AppColors.primaryInk,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
      textStyle: AppFonts.tajawal(fontSize: AppTextSize.md, fontWeight: FontWeight.w700),
    );
    return _PayCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text('payment_shamcash_title'.tr, style: AppTypography.sectionTitle())),
          const SizedBox(height: 14),
          NumberedStep(
            number: 1,
            active: true,
            title: 'payment_step_copy'.tr,
            subtitle: shamcash.accountName == null ? null : '${'payment_account_name'.tr}: ${shamcash.accountName}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSoft,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: SelectableText(
                      shamcash.address!,
                      style: AppFonts.tajawal(fontWeight: FontWeight.w800, fontSize: AppTextSize.md, height: 1.4),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextButton.icon(
                        onPressed: controller.copyAddress,
                        style: soft,
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: Text('payment_copy_address'.tr),
                      ),
                    ),
                    if (qr != null) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () => _showQr(qr),
                        tooltip: 'payment_qr_title'.tr,
                        style: soft,
                        icon: const Icon(Icons.qr_code_2_rounded, size: 22),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          NumberedStep(
            number: 2,
            title: 'payment_step_send'.tr,
            subtitle: 'payment_step_amount'.trParams({'amount': _money(data.amountToSendNow, data.currency)}),
          ),
          NumberedStep(
            number: 3,
            last: true,
            title: 'payment_step_txn'.tr,
            subtitle: 'payment_txn_help'.tr,
            child: Obx(
              () => TextField(
                controller: controller.transactionController,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                textDirection: TextDirection.ltr,
                inputFormatters: [
                  const AsciiDigitsFormatter(),
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(20),
                ],
                onChanged: (_) => controller.fieldError.value = null,
                onSubmitted: (_) => controller.submit(),
                decoration: RegisterDecor.fieldDecoration(
                  label: 'payment_txn_label'.tr,
                  hint: 'payment_txn_hint'.tr,
                  errorText: controller.fieldError.value,
                  prefixIcon: const Icon(Icons.tag_rounded, color: AppColors.primary),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubmitBar extends GetView<PaymentController> {
  const _SubmitBar();

  @override
  Widget build(BuildContext context) {
    return PageBottomBar(
      child: Obx(() {
        final waiting = controller.cooldown.value;
        return RegisterGradientButton(
          label: waiting > 0 ? 'payment_wait'.trParams({'seconds': '$waiting'}) : 'payment_submit'.tr,
          loading: controller.isSubmitting.value,
          onPressed: waiting > 0 || controller.isSubmitting.value ? null : controller.submit,
        );
      }),
    );
  }
}

class _PaidCard extends StatelessWidget {
  const _PaidCard();

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      compact: true,
      message: 'payment_fully_paid'.tr,
      subtitle: 'payment_fully_paid_hint'.tr,
      icon: Icons.check_circle_rounded,
      iconColor: AppColors.success,
      iconBackgroundColor: AppColors.successSoft,
    );
  }
}

/// الدفع للمعهد مباشرة: كيف، وأين، وأزرار التواصل معه.
class _PayDirectCard extends GetView<PaymentController> {
  const _PayDirectCard({required this.advanceRequired, required this.onlineCourse});

  /// الدورة تتطلب دفعة مقدّمة لكن حساب شام كاش غير مفعّل لدى المعهد.
  final bool advanceRequired;

  /// دورة أونلاين: تُدفع للمعهد مباشرة، لا داخل التطبيق.
  final bool onlineCourse;

  static String? _first(String? a, String? b) {
    for (final value in [a, b]) {
      final text = value?.trim() ?? '';
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final course = controller.course;
    final institute = controller.institute;
    final address = onlineCourse ? null : _first(course?.instituteAddress, institute?.address);
    final whatsapp = _first(course?.instituteWhatsapp, institute?.whatsapp);
    final phone = _first(course?.institutePhone, institute?.phone);
    final (icon, title, body) = onlineCourse
        ? (Icons.wifi_rounded, 'payment_online_direct', 'payment_online_direct_hint')
        : advanceRequired
        ? (Icons.link_off_rounded, 'payment_shamcash_not_connected', 'payment_shamcash_not_connected_hint')
        : (Icons.storefront_rounded, 'payment_unavailable', 'payment_unavailable_hint');
    final actions = <({Widget icon, String label, VoidCallback onTap})>[
      if (whatsapp != null)
        (
          icon: const WhatsAppIcon(),
          label: 'contact_whatsapp'.tr,
          onTap: () => ExternalLauncher.openWhatsApp(whatsapp),
        ),
      if (phone != null)
        (icon: const CallIcon(), label: 'contact_call'.tr, onTap: () => ExternalLauncher.callOrCopy(phone)),
      if (address != null)
        (
          icon: const Icon(Icons.map_outlined),
          label: 'contact_map'.tr,
          onTap: () => ExternalLauncher.openMapsQuery(
            [address, course?.instituteCity ?? ''].where((p) => p.trim().isNotEmpty).join(', '),
          ),
        ),
    ];
    return _PayCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(icon, size: 24, color: AppColors.primaryInk),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.tr,
                      style: AppFonts.tajawal(
                        fontWeight: FontWeight.w800,
                        fontSize: AppTextSize.lg,
                        height: 1.35,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      body.tr,
                      style: AppFonts.tajawal(fontSize: AppTextSize.sm, color: AppColors.textSecondary, height: 1.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (address != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceSoft,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 20, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: BidiText(
                      address,
                      style: AppFonts.tajawal(fontSize: AppTextSize.sm, height: 1.55, color: AppColors.textBody),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                for (final (i, a) in actions.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _ContactButton(icon: a.icon, label: a.label, onTap: a.onTap, primary: i == 0),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ContactButton extends StatelessWidget {
  const _ContactButton({required this.icon, required this.label, required this.onTap, required this.primary});

  final Widget icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        backgroundColor: primary ? AppColors.primaryStrong : AppColors.surfaceVariant,
        foregroundColor: primary ? Colors.white : AppColors.primaryInk,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
        textStyle: AppFonts.tajawal(fontSize: AppTextSize.sm, fontWeight: FontWeight.w700),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [IconTheme.merge(data: const IconThemeData(size: 18), child: icon), const SizedBox(width: 6), Text(label)],
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.data});

  final PaymentDetailsModel data;

  @override
  Widget build(BuildContext context) {
    return _PayCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('payment_history'.tr, style: AppTypography.sectionTitle()),
          const SizedBox(height: 8),
          for (final p in data.payments)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, size: 20, color: AppColors.success),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _money(p.amount, p.currency),
                          style: AppFonts.tajawal(fontWeight: FontWeight.w700, fontSize: AppTextSize.md),
                        ),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            '#${p.transactionId}',
                            style: AppFonts.tajawal(color: AppColors.textSecondary, fontSize: AppTextSize.xs),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (p.occurredAt != null)
                    Text(
                      JsonHelpers.formatDisplayDate(p.occurredAt!.toIso8601String()),
                      style: AppFonts.tajawal(color: AppColors.textSecondary, fontSize: AppTextSize.xs),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
