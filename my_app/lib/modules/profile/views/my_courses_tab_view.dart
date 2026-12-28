import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/locale/plural.dart';

import '../../../theme/app_fonts.dart';
import '../../../core/locale/locale_rebuild.dart';
import '../../../core/models/app_models.dart';
import '../../../core/models/json_helpers.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/utils/course_subject.dart';
import '../../../modules/auth/widgets/register_form_widgets.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/app_dialog.dart';
import '../../../widgets/course_thumb.dart';
import '../../../widgets/skeleton_switch.dart';
import '../../../widgets/app_skeletons.dart';
import '../../../widgets/app_widgets.dart';
import '../../../widgets/design_system.dart';
import '../../../core/bindings/root_binding.dart';
import '../controllers/my_courses_controller.dart';
import 'my_courses_guest_view.dart';

class MyCoursesTabView extends GetView<MyCoursesController> {
  const MyCoursesTabView({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<MyCoursesController>()) {
      RootBinding().dependencies();
    }
    return Obx(() {
      final _ = localeRebuildToken;
      if (!Get.find<TokenStorage>().isLoggedIn) {
        return const MyCoursesGuestView();
      }
      return _MyCoursesShell(controller: controller);
    });
  }
}

class _MyCoursesShell extends StatefulWidget {
  const _MyCoursesShell({required this.controller});

  final MyCoursesController controller;

  @override
  State<_MyCoursesShell> createState() => _MyCoursesShellState();
}

class _MyCoursesShellState extends State<_MyCoursesShell> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final Worker _resetWorker;

  /// يزداد مع كل تصفير: TabBarView جديد يبدأ عند التبويب الأول مباشرة. ضبط الفهرس وحده كان يجعل TabBarView
  /// يُزلق صفحاته من التبويب السابق إلى الأول (~300ms) بعد ظهور «دوراتي»، فيُرى التبويب القديم ثم القفزة.
  int _pagesGeneration = 0;

  MyCoursesController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _resetWorker = ever(controller.subTabResetToken, (_) {
      if (_tabController.index == 0) return;
      _tabController.index = 0;
      if (mounted) setState(() => _pagesGeneration++);
    });
  }

  @override
  void dispose() {
    _resetWorker.dispose();
    _tabController.dispose();
    super.dispose();
  }

  /// رأس العلامة ينطوي مع التمرير وتبويبات الحالة تبقى مثبّتة تحته؛ الرأس يمتد تحت شريط الحالة بنفسه.
  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.surface,
      child: AppHeaderSnap(
        child: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            // الجزء المثبّت (الشريط وتبويبات الحالة) يُحسب في كل تبويب ([AppNestedTabScrollView]) فلا تختفي
            // أول بطاقة تحته.
            SliverOverlapAbsorber(
              handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
              sliver: Obx(
                () => AppBrandSliverAppBar(
                  title: 'my_courses'.tr,
                  badge: controller.enrollments.isEmpty
                      ? null
                      : pluralTr('bookings_count', controller.enrollments.length),
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(AppTabBarSection.sectionHeight + 6),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: AppTabBarSection(
                        controller: _tabController,
                        tabs: [
                          Tab(text: 'tab_pending'.tr),
                          Tab(text: 'tab_confirmed'.tr),
                          Tab(text: 'tab_done'.tr),
                          Tab(text: 'tab_cancelled'.tr),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
          body: Obx(
            () => AppSkeletonSwitch(
              loading: controller.isLoading.value,
              skeleton: AppNestedTabScrollView(
                slivers: [
                  AppSliverCourseListSkeleton(
                    itemCount: 3,
                    padding: AppLayout.scrollPadding(context, rootTab: true, top: 8),
                  ),
                ],
              ),
              contentBuilder: (_) => TabBarView(
                key: ValueKey(_pagesGeneration),
                controller: _tabController,
                physics: const ClampingScrollPhysics(),
                children: const [
                  _EnrollmentList(status: _EnrollmentListStatus.pending),
                  _EnrollmentList(status: _EnrollmentListStatus.confirmed),
                  _EnrollmentList(status: _EnrollmentListStatus.completed),
                  _EnrollmentList(status: _EnrollmentListStatus.cancelled),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _EnrollmentListStatus { pending, confirmed, completed, cancelled }

class _EnrollmentList extends GetView<MyCoursesController> {
  const _EnrollmentList({required this.status});

  final _EnrollmentListStatus status;

  List<EnrollmentModel> _itemsForStatus() {
    switch (status) {
      case _EnrollmentListStatus.pending:
        return controller.pending;
      case _EnrollmentListStatus.confirmed:
        return controller.confirmed;
      case _EnrollmentListStatus.completed:
        return controller.completed;
      case _EnrollmentListStatus.cancelled:
        return controller.cancelled;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final items = _itemsForStatus();
      final error = controller.errorMessage.value;
      // بلا اتصال: رسالة الخطأ مع «إعادة المحاولة» بدل «لا حجوزات».
      if (items.isEmpty && controller.enrollments.isEmpty && error != null) {
        return RefreshIndicator(
          onRefresh: controller.load,
          color: AppColors.primary,
          child: AppNestedTabScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              AppEmptyState.sliver(
                message: error,
                icon: Icons.cloud_off_outlined,
                action: FilledButton(onPressed: controller.load, child: Text('retry'.tr)),
              ),
            ],
          ),
        );
      }
      final padding = AppLayout.scrollPadding(context, rootTab: true, top: 8);
      if (items.isEmpty) {
        return RefreshIndicator(
          onRefresh: controller.load,
          color: AppColors.primary,
          child: AppNestedTabScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: padding,
                sliver: SliverToBoxAdapter(child: _MyCoursesEmptyState(status: status)),
              ),
            ],
          ),
        );
      }

      return RefreshIndicator(
        onRefresh: controller.load,
        color: AppColors.primary,
        child: AppNestedTabScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: padding,
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) => _EnrollmentCard(enrollment: items[i], controller: controller),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _EnrollmentCard extends StatelessWidget {
  const _EnrollmentCard({required this.enrollment, required this.controller});

  final EnrollmentModel enrollment;
  final MyCoursesController controller;

  @override
  Widget build(BuildContext context) {
    final course = enrollment.course;
    final theme = _EnrollmentStatusTheme.fromStatus(enrollment.status);
    final title = enrollment.courseTitle ?? course?.title ?? 'course_details'.tr;
    final waiting = enrollment.status.toLowerCase() == 'pending';
    final start = _startLabel(enrollment);
    final payment = _paymentLabel(enrollment);

    // نفس بطاقة الدورة: لوحة المادة، والحالة فوق العنوان (كانت بجانبه فتقصّه)، ثم المعهد والموعد والدفع.
    // الضغط على البطاقة يفتح التفاصيل، فلا زر «عرض التفاصيل» منفصل. Obx: توفّر الدفع يتغيّر بعد الجلب.
    return Obx(() {
      controller.paymentAvailable.length;
      final canPay = controller.showPayButton(enrollment);
      final canCancel = enrollment.canCancel;
      return CourseTileFrame(
        minHeight: 0,
        onTap: () => _openCourseDetails(enrollment),
        tile: CourseSubjectTile(
          subject: course == null ? courseSubjectOf(titleAr: title) : courseSubject(course),
          category: course?.categoryName,
        ),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _StatusBadge(theme: theme, label: waiting ? 'booking_waiting_institute'.tr : enrollment.statusLabel),
            const SizedBox(height: 6),
            BidiText(
              title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.tajawal(
                fontSize: AppTextSize.md,
                fontWeight: FontWeight.w800,
                height: 1.35,
                color: CourseListCard.ink,
              ),
            ),
            if (course != null && course.institute.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              CourseInstituteLine(course: course),
            ],
            if (start != null || payment != null) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Divider(height: 1, thickness: 1, color: CourseListCard.divider),
              ),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  if (start != null) CourseCardMeta(icon: start.icon, text: start.text),
                  if (payment != null)
                    CourseCardMeta(
                      icon: Icons.payments_outlined,
                      text: payment.text,
                      iconColor: payment.color,
                      textColor: payment.color,
                    ),
                ],
              ),
            ],
          ],
        ),
        below: (canPay || canCancel)
            ? _BookingActions(
                enrollment: enrollment,
                controller: controller,
                canPay: canPay,
                canCancel: canCancel,
                onCancel: () => _confirmCancel(enrollment),
              )
            : null,
      );
    });
  }

  /// موعد البدء يظهر دائماً (كان يختفي حين يُعرض الدفع)، وبلا موعد أول وقت في الجدول.
  /// «يبدأ بعد 5 أيام» لما يقترب من الحجوزات الفاعلة (حتى 30 يوماً)، وإلا التاريخ كاملاً.
  static ({IconData icon, String text})? _startLabel(EnrollmentModel enrollment) {
    final course = enrollment.course;
    final start = JsonHelpers.tryParseDateOnly(course?.startDate);
    if (start == null) {
      final schedule = course?.schedules.firstOrNull;
      if (schedule == null) return null;
      return (
        icon: Icons.schedule_rounded,
        text: '${JsonHelpers.weekdayLabel(schedule.dayOfWeek)} · ${schedule.startTime}',
      );
    }
    final date = JsonHelpers.formatFullDate(course!.startDate);
    final now = DateTime.now();
    // بتوقيت UTC: يوم تغيير الساعة (23 أو 25 ساعة) كان ينقص العدد يوماً.
    final days = DateTime.utc(
      start.year,
      start.month,
      start.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
    final over = const {'completed', 'cancelled', 'rejected'}.contains(enrollment.status.toLowerCase());
    final text = over
        ? date
        : switch (days) {
            < 0 => 'card_started'.trParams({'date': date}),
            0 => 'card_starts_today'.tr,
            1 => 'card_starts_tomorrow'.tr,
            <= 30 => pluralTr('card_starts_in', days),
            _ => 'booking_starts'.trParams({'date': date}),
          };
    return (icon: Icons.calendar_today_rounded, text: text);
  }

  /// الدورات التي تُدفع حضورياً في المعهد: «غير مدفوع» تقلق الطالب بلا داعٍ، فلا تظهر إلا إن وُجد دفع.
  static ({String text, Color color})? _paymentLabel(EnrollmentModel e) {
    final status = e.paymentStatus.toLowerCase();
    if (status.isEmpty) return null;
    if (e.course?.requiresAdvancePayment != true && status != 'paid' && status != 'partial') return null;
    return (
      text: JsonHelpers.paymentStatusLabel(status),
      color: status == 'paid' ? AppColors.successText : AppColors.warningText,
    );
  }

  void _openCourseDetails(EnrollmentModel enrollment) {
    final course = enrollment.course;
    if (course != null) {
      Get.toNamed(AppRoutes.courseDetails, arguments: course);
    } else if (enrollment.courseId != null) {
      Get.toNamed(AppRoutes.courseDetails, arguments: enrollment.courseId);
    }
  }

  Future<void> _confirmCancel(EnrollmentModel enrollment) async {
    final course = enrollment.course;
    final confirmed = await AppDialog.confirm(
      icon: Icons.event_busy_rounded,
      tone: AppDialogTone.danger,
      title: 'cancel_booking_title'.tr,
      message: 'cancel_booking_confirm'.tr,
      detail: course == null ? null : CourseDialogDetail(course: course),
      confirmLabel: 'cancel_booking'.tr,
      cancelLabel: 'dialog_back'.tr,
    );
    if (confirmed) {
      await controller.cancelEnrollment(enrollment);
    }
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.theme, required this.label});

  final _EnrollmentStatusTheme theme;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: theme.backgroundColor, borderRadius: BorderRadius.circular(AppRadius.xs)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(theme.icon, size: 14, color: theme.foregroundColor),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: AppFonts.tajawal(
                fontSize: AppTextSize.xs,
                fontWeight: FontWeight.w800,
                height: 1.3,
                color: theme.foregroundColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// أزرار بطاقة الحجز: فقط ما يمكن فعله فعلاً. «ادفع الآن» (إن توفّر الدفع) ممتلئ بالبنفسجي، و«إلغاء الحجز»
/// (للمعلّق فقط): مع الدفع يصغر إلى أيقونة بجانبه، وبمفرده سطر أحمر بعرض البطاقة.
class _BookingActions extends StatelessWidget {
  const _BookingActions({
    required this.enrollment,
    required this.controller,
    required this.canPay,
    required this.canCancel,
    required this.onCancel,
  });

  final EnrollmentModel enrollment;
  final MyCoursesController controller;
  final bool canPay;
  final bool canCancel;
  final VoidCallback onCancel;

  /// ارتفاع الأزرار المرئي؛ مساحة اللمس 48 (tapTargetSize.padded). كان SizedBox(44) يحصر اللمس في 44.
  static const double _height = 44;

  @override
  Widget build(BuildContext context) {
    final label = AppFonts.tajawal(fontWeight: FontWeight.w700, fontSize: AppTextSize.sm);
    // يصغر النص بدل قصّه على الهواتف الضيقة.
    Widget fitted(String text) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, style: label, maxLines: 1),
    );

    if (!canPay) {
      return Obx(() {
        controller.cancellingIds.length;
        final cancelling = controller.cancellingIds.contains(enrollment.id);
        return SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: cancelling ? null : onCancel,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.danger,
              minimumSize: const Size.fromHeight(48),
              shape: const RoundedRectangleBorder(),
            ),
            child: cancelling ? const AppInlineLoader() : fitted('cancel_booking'.tr),
          ),
        );
      });
    }

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () => Get.toNamed(AppRoutes.payment, arguments: enrollment),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryStrong,
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size(0, _height),
                tapTargetSize: MaterialTapTargetSize.padded,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
              ),
              icon: const Icon(Icons.account_balance_wallet_rounded, size: 18),
              label: fitted('payment_pay_now'.tr),
            ),
          ),
          if (canCancel) ...[
            const SizedBox(width: 8),
            Obx(() {
              controller.cancellingIds.length;
              final cancelling = controller.cancellingIds.contains(enrollment.id);
              return Tooltip(
                message: 'cancel_booking'.tr,
                child: OutlinedButton(
                  onPressed: cancelling ? null : onCancel,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: BorderSide(color: AppColors.danger.withValues(alpha: 0.4)),
                    minimumSize: const Size(_height, _height),
                    tapTargetSize: MaterialTapTargetSize.padded,
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
                  ),
                  child: cancelling ? const AppInlineLoader() : const Icon(Icons.close_rounded, size: 20),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _EnrollmentStatusTheme {
  const _EnrollmentStatusTheme({required this.backgroundColor, required this.foregroundColor, required this.icon});

  final Color backgroundColor;
  final Color foregroundColor;
  final IconData icon;

  static const pending = _EnrollmentStatusTheme(
    backgroundColor: AppColors.warningFill,
    foregroundColor: AppColors.warningText,
    icon: Icons.hourglass_top_rounded,
  );

  static const confirmed = _EnrollmentStatusTheme(
    backgroundColor: AppColors.successFill,
    foregroundColor: AppColors.successText,
    icon: Icons.check_circle_outline_rounded,
  );

  static const completed = _EnrollmentStatusTheme(
    backgroundColor: AppColors.infoSoft,
    foregroundColor: AppColors.infoText,
    icon: Icons.school_outlined,
  );

  static const cancelled = _EnrollmentStatusTheme(
    backgroundColor: AppColors.dangerSoft,
    foregroundColor: AppColors.dangerText,
    icon: Icons.cancel_outlined,
  );

  static _EnrollmentStatusTheme fromStatus(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
      case 'confirmed':
        return confirmed;
      case 'completed':
        return completed;
      case 'cancelled':
      case 'rejected':
        return cancelled;
      case 'pending':
      default:
        return pending;
    }
  }
}

class _MyCoursesEmptyState extends StatelessWidget {
  const _MyCoursesEmptyState({required this.status});

  final _EnrollmentListStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = switch (status) {
      _EnrollmentListStatus.pending => _EnrollmentStatusTheme.pending,
      _EnrollmentListStatus.confirmed => _EnrollmentStatusTheme.confirmed,
      _EnrollmentListStatus.completed => _EnrollmentStatusTheme.completed,
      _EnrollmentListStatus.cancelled => _EnrollmentStatusTheme.cancelled,
    };
    final title = switch (status) {
      _EnrollmentListStatus.pending => 'my_courses_empty_title_pending'.tr,
      _EnrollmentListStatus.confirmed => 'my_courses_empty_title_confirmed'.tr,
      _EnrollmentListStatus.completed => 'my_courses_empty_title_completed'.tr,
      _EnrollmentListStatus.cancelled => 'my_courses_empty_title_cancelled'.tr,
    };
    final message = switch (status) {
      _EnrollmentListStatus.pending => 'my_courses_empty_pending'.tr,
      _EnrollmentListStatus.confirmed => 'my_courses_empty_confirmed'.tr,
      _EnrollmentListStatus.completed => 'my_courses_empty_completed'.tr,
      _EnrollmentListStatus.cancelled => 'my_courses_empty_cancelled'.tr,
    };
    // كل التبويبات الفارغة تقود إلى خطوة تالية — لا شاشة بلا مخرج.
    return AppEmptyState(
      message: title,
      subtitle: message,
      icon: theme.icon,
      iconColor: AppColors.primary,
      iconBackgroundColor: AppColors.primary.withValues(alpha: 0.1),
      action: SizedBox(
        width: 220,
        child: RegisterGradientButton(label: 'browse_courses'.tr, onPressed: () => AppNavigation.switchToTab(0)),
      ),
    );
  }
}
