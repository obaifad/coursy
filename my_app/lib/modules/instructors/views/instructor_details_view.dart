import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/locale/locale_rebuild.dart';
import '../../../core/locale/plural.dart';
import '../../../core/models/app_models.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../core/utils/instructor_subject.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../theme/app_motion.dart';
import '../../../theme/app_system_ui.dart';
import '../../../widgets/app_skeletons.dart';
import '../../../widgets/app_widgets.dart';
import '../../../widgets/clipped_text.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/filter_chips.dart';
import '../../../widgets/review_card.dart';
import '../../../widgets/review_report.dart';
import '../controllers/instructor_details_controller.dart';
import '../widgets/instructor_hero.dart';
import '../widgets/instructor_institutes_card.dart';
import '../../../widgets/contact_icons.dart';

/// صفحة الأستاذ: رأس بلون مادته، ثم كل ما نعرفه عنه في صفحة واحدة بلا تبويبات.
/// المعلومة الناقصة لا تظهر أصلاً (لا «لا يوجد وصف» ولا أصفار).
class InstructorDetailsView extends GetView<InstructorDetailsController> {
  const InstructorDetailsView({super.key, required this.controllerTag});

  /// وسم متحكّم هذه الصفحة (انظر RouteScopedTag).
  final String controllerTag;

  @override
  String? get tag => controllerTag;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = localeRebuildToken;
      final item = controller.instructor.value;
      if (item == null) {
        // فتح بالمعرّف فقط (إشعار) وفشل الجلب: خطأ مع «إعادة المحاولة» بدل صفحة فارغة.
        final detailsError = controller.detailsError.value;
        if (controller.isLoading.value || detailsError == null) return const Scaffold(body: AppDetailSkeleton());
        return Scaffold(
          appBar: AppBar(title: ClippedText('instructor_details'.tr)),
          body: AppLoadErrorState(message: detailsError, onRetry: controller.loadDetails),
        );
      }
      final mobile = item.mobile?.trim() ?? '';
      return Scaffold(
        body: CollapsingHeroScope(
          collapseOffset: () => InstructorHero.nameOffset,
          builder: (context, collapsed) => RefreshIndicator(
            color: AppColors.primary,
            edgeOffset: MediaQuery.paddingOf(context).top + kToolbarHeight,
            onRefresh: controller.loadDetails,
            child: CustomScrollView(
              // بلا ارتداد: كان السحب يُظهر فراغاً بين الشريط والرأس.
              physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
              slivers: [
                _TopBar(instructor: item, collapsed: collapsed),
                SliverToBoxAdapter(
                  child: _HeaderAndCards(instructor: item, controller: controller),
                ),
                _CoursesSection(instructor: item, controller: controller),
                _ReviewsSection(controller: controller),
                SliverToBoxAdapter(child: SizedBox(height: AppLayout.scrollBottomInset(context))),
              ],
            ),
          ),
        ),
        bottomNavigationBar: mobile.isEmpty ? null : _ContactBar(mobile: mobile),
      );
    });
  }
}

/// زر الرجوع بلون الرأس، ويظهر الاسم فيه بعد مروره تحته.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.instructor, required this.collapsed});

  final InstructorModel instructor;
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final color = InstructorHero.topColor(instructor.subject);
    // مفضلة المدرّسين غير مدعومة في الخادم (POST /student/favorites يقبل الدورات فقط) — مخفية حتى تُضاف.
    return SliverAppBar(
      pinned: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: color,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: AppSystemUi.lightIcons,
      automaticallyImplyLeading: false,
      leading: (ModalRoute.of(context)?.canPop ?? false) ? const Center(child: AppBackButton()) : null,
      title: ExcludeSemantics(
        excluding: !collapsed,
        child: AnimatedOpacity(
          opacity: collapsed ? 1 : 0,
          duration: AppMotion.fast,
          child: ClippedText(
            instructor.name,
            maxLines: 1,
            style: AppFonts.tajawal(fontSize: AppTextSize.xl, fontWeight: FontWeight.w800, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

/// الرأس وما تحته في عنصر واحد: خلفية الرأس تنزل خلف أول بطاقة.
class _HeaderAndCards extends StatelessWidget {
  const _HeaderAndCards({required this.instructor, required this.controller});

  final InstructorModel instructor;
  final InstructorDetailsController controller;

  static const double _overlap = 32;

  @override
  Widget build(BuildContext context) {
    final inset = AppLayout.readableInset(context);
    final bio = instructor.bio?.trim() ?? '';
    final address = instructor.address?.trim() ?? '';
    final prices = [
      if (instructor.hourlyPrice != null) (label: 'hourly_price'.tr, value: instructor.hourlyPrice!),
      if (instructor.sessionPrice != null) (label: 'session_price'.tr, value: instructor.sessionPrice!),
    ];
    final hasInstitutes = instructor.institutes.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Obx هنا لا في الصفحة: CollapsingHeroScope يبني محتواه خارج Obx الصفحة.
        Obx(() {
          final reviews = controller.reviews;
          return InstructorHero(
            instructor: instructor,
            coursesCount: controller.totalCourses.value,
            coursesLoading: controller.isLoadingCourses.value,
            rating: reviews.isEmpty ? null : controller.averageRating,
            overlap: prices.isNotEmpty || hasInstitutes ? _overlap : 0,
          );
        }),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (prices.isNotEmpty)
                Row(
                  spacing: 10,
                  children: [
                    for (final price in prices)
                      Expanded(
                        child: _PriceTile(
                          label: price.label,
                          value: price.value,
                          color: InstructorHero.topColor(instructor.subject),
                        ),
                      ),
                  ],
                ),
              if (hasInstitutes) ...[
                if (prices.isNotEmpty) const SizedBox(height: 12),
                InstructorInstitutesCard(instructor: instructor, coursesIn: controller.coursesInInstitute),
              ],
              if (bio.isNotEmpty) ...[
                _SectionTitle('about_instructor'.tr),
                InstructorLinesCard(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Text(
                        bio,
                        style: AppFonts.tajawal(fontSize: AppTextSize.md, height: 1.6, color: AppColors.textBody),
                      ),
                    ),
                  ],
                ),
              ],
              if (address.isNotEmpty) ...[
                const SizedBox(height: 14),
                InstructorLinesCard(
                  children: [
                    InstructorLine(
                      leading: const InstructorLineIcon(Icons.location_on_outlined),
                      label: 'address'.tr,
                      value: address,
                      onTap: () => ExternalLauncher.openMapsQuery(address),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.badge});

  final String text;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 20, 4, 10),
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Semantics(header: true, child: Text(text, style: AppTypography.sectionTitle())),
          ?badge,
        ],
      ),
    );
  }
}

class _PriceTile extends StatelessWidget {
  const _PriceTile({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InstructorLinesCard(
      children: [
        MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppFonts.tajawal(fontSize: AppTextSize.sm, height: 1.35, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 2),
                // ارتفاع ثابت: سعر طويل يصغر خطه، وتبقى البطاقتان متساويتين.
                SizedBox(
                  height: MediaQuery.textScalerOf(context).scale(AppTextSize.xl) * 1.35,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      value,
                      style: AppFonts.tajawal(
                        fontSize: AppTextSize.xl,
                        fontWeight: FontWeight.w800,
                        height: 1.35,
                        color: color,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// الدورات: أول [InstructorDetailsController.previewCourses] ثم «عرض كل الدورات»، وفوقها المعاهد إن كانت
/// في أكثر من معهد.
class _CoursesSection extends StatelessWidget {
  const _CoursesSection({required this.instructor, required this.controller});

  final InstructorModel instructor;
  final InstructorDetailsController controller;

  @override
  Widget build(BuildContext context) {
    final inset = AppLayout.readableInset(context);
    final side = EdgeInsets.symmetric(horizontal: inset);
    return Obx(() {
      final courses = controller.courses;
      final title = SliverPadding(
        padding: side,
        sliver: SliverToBoxAdapter(
          child: _SectionTitle(
            'tab_courses'.tr,
            badge: controller.totalCourses.value > 0 ? _CountBadge(controller.totalCourses.value) : null,
          ),
        ),
      );

      if (courses.isEmpty) {
        if (controller.isLoadingCourses.value) {
          return SliverMainAxisGroup(
            slivers: [
              title,
              AppSliverCourseListSkeleton(itemCount: 3, padding: side),
            ],
          );
        }
        final error = controller.coursesError.value;
        if (error != null) {
          return SliverMainAxisGroup(
            slivers: [
              title,
              SliverToBoxAdapter(
                child: AppLoadErrorState(message: error, onRetry: controller.retryCourses, compact: true),
              ),
            ],
          );
        }
        // لا دورات: القسم لا يظهر، إلا إن كانت الصفحة ستبقى فارغة تماماً تحت الرأس.
        if (_hasOtherContent) return const SliverToBoxAdapter(child: SizedBox.shrink());
        return SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 32),
            child: AppEmptyState(
              message: 'no_courses_for_instructor'.tr,
              icon: Icons.menu_book_outlined,
              compact: true,
            ),
          ),
        );
      }

      final institutes = controller.courseInstitutes;
      final filter = controller.courseInstituteId.value;
      final visible = controller.visibleCourses;
      return SliverMainAxisGroup(
        slivers: [
          title,
          if (institutes.length > 1)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppLabelChipsRow<int?>(
                  edgeInset: inset,
                  selected: filter,
                  onSelected: controller.selectCourseInstitute,
                  options: [
                    (value: null, label: 'filter_all'.tr),
                    for (final MapEntry(key: id, value: name) in institutes.entries)
                      (value: id, label: _chipLabel(id, name)),
                  ],
                ),
              ),
            ),
          SliverPadding(
            padding: side,
            sliver: SliverList.separated(
              itemCount: visible.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) => CourseListCard(
                course: visible[i],
                onTap: () => Get.toNamed(AppRoutes.courseDetails, arguments: visible[i]),
              ),
            ),
          ),
          if (controller.canShowAllCourses)
            SliverPadding(
              padding: side.copyWith(top: 12),
              sliver: SliverToBoxAdapter(
                child: _ShowAllButton(
                  label: 'show_all_courses'.trParams({'count': '${controller.filteredCoursesCount}'}),
                  onPressed: () => controller.coursesExpanded.value = true,
                ),
              ),
            )
          else if (controller.hasMoreCourses.value)
            SliverToBoxAdapter(
              child: AppLoadMoreFooter(
                hasMore: true,
                isLoading: controller.isLoadingMoreCourses.value,
                failed: controller.loadMoreCoursesFailed.value,
                onLoadMore: controller.loadMoreCourses,
              ),
            ),
        ],
      );
    });
  }

  bool get _hasOtherContent =>
      instructor.institutes.isNotEmpty ||
      (instructor.bio?.trim().isNotEmpty ?? false) ||
      (instructor.address?.trim().isNotEmpty ?? false) ||
      instructor.hourlyPrice != null ||
      instructor.sessionPrice != null ||
      controller.reviews.isNotEmpty;

  String _chipLabel(int id, String name) {
    final short = InstructorInstitutesCard.shortName(name);
    final count = controller.coursesInInstitute(id);
    return count == null ? short : '$short $count';
  }
}

/// تقييمات دورات الأستاذ من `GET /instructors/{id}/reviews` (الأحدث أولاً، مع اسم الدورة). بلا تقييمات لا يظهر.
class _ReviewsSection extends StatelessWidget {
  const _ReviewsSection({required this.controller});

  final InstructorDetailsController controller;

  @override
  Widget build(BuildContext context) {
    final side = EdgeInsets.symmetric(horizontal: AppLayout.readableInset(context));
    return Obx(() {
      final reviews = controller.reviews;
      final error = controller.reviewsError.value;
      if (reviews.isEmpty && error == null) return const SliverToBoxAdapter(child: SizedBox.shrink());
      final all = controller.reviewsExpanded.value || reviews.length <= InstructorDetailsController.previewReviews;
      final shown = all ? reviews.length : InstructorDetailsController.previewReviews;
      return SliverMainAxisGroup(
        slivers: [
          SliverPadding(
            padding: side,
            sliver: SliverToBoxAdapter(
              child: _SectionTitle(
                'tab_reviews'.tr,
                badge: reviews.isEmpty
                    ? null
                    : _RatingSummary(average: controller.averageRating, count: reviews.length),
              ),
            ),
          ),
          if (reviews.isEmpty)
            SliverToBoxAdapter(
              child: AppLoadErrorState(message: error!, onRetry: controller.retryReviews, compact: true),
            )
          else
            SliverPadding(
              padding: side,
              sliver: SliverToBoxAdapter(
                child: ReviewsListCard(
                  children: [
                    for (final review in reviews.take(shown))
                      ReviewTile(
                        review: review,
                        showCourse: true,
                        onReport: Get.find<TokenStorage>().isLoggedIn
                            ? () => ReviewReportFlow.start(context, review)
                            : null,
                      ),
                  ],
                ),
              ),
            ),
          if (!all)
            SliverPadding(
              padding: side.copyWith(top: 12),
              sliver: SliverToBoxAdapter(
                child: _ShowAllButton(
                  label: 'show_all_reviews'.trParams({'count': '${reviews.length}'}),
                  onPressed: () => controller.reviewsExpanded.value = true,
                ),
              ),
            ),
        ],
      );
    });
  }
}

class _RatingSummary extends StatelessWidget {
  const _RatingSummary({required this.average, required this.count});

  final double average;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, color: AppColors.ratingStar, size: 20),
        const SizedBox(width: 4),
        Text(
          average.toStringAsFixed(1),
          style: AppFonts.tajawal(fontSize: AppTextSize.lg, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
        ),
        const SizedBox(width: 6),
        Text(
          pluralTr('reviews_total', count),
          style: AppFonts.tajawal(fontSize: AppTextSize.sm, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(color: AppColors.indicatorFill, borderRadius: BorderRadius.circular(AppRadius.full)),
      child: Text(
        '$count',
        style: AppFonts.tajawal(fontSize: AppTextSize.sm, fontWeight: FontWeight.w700, color: AppColors.primaryInk),
      ),
    );
  }
}

class _ShowAllButton extends StatelessWidget {
  const _ShowAllButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: OutlinedButton(
      onPressed: onPressed,
      child: Text(label, textAlign: TextAlign.center),
    ),
  );
}

/// واتساب واتصال، ثابتان أسفل الصفحة — فقط لأستاذ وضع رقمه.
class _ContactBar extends StatelessWidget {
  const _ContactBar({required this.mobile});

  final String mobile;

  @override
  Widget build(BuildContext context) {
    final inset = AppLayout.readableInset(context);
    Widget label(Widget icon, String text) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [icon, const SizedBox(width: 8), Text(text)]),
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
        boxShadow: [BoxShadow(color: AppColors.shadowPrimary, blurRadius: 20, offset: Offset(0, -6))],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(inset, 12, inset, 12 + MediaQuery.viewPaddingOf(context).bottom),
        child: Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: () => ExternalLauncher.openWhatsApp(mobile),
                child: label(const WhatsAppIcon(size: 20), 'contact_whatsapp'.tr),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: () => ExternalLauncher.callOrCopy(mobile),
                child: label(const CallIcon(size: 20), 'contact_call'.tr),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
