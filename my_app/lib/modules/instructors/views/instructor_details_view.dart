import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../theme/app_motion.dart';

import '../../../core/locale/locale_rebuild.dart';
import '../../../core/models/app_models.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/app_skeletons.dart';
import '../../../widgets/app_widgets.dart';
import '../../../widgets/design_system.dart';
import '../../../core/storage/token_storage.dart';
import '../../../widgets/review_card.dart';
import '../../../widgets/review_report.dart';
import '../controllers/instructor_details_controller.dart';
import '../../../core/locale/plural.dart';

import '../../../theme/app_fonts.dart';
import '../../../core/utils/app_toast.dart';
import '../../../widgets/clipped_text.dart';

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
      if (controller.isLoading.value && item == null) {
        return const Scaffold(body: AppDetailSkeleton());
      }
      // فتح بالمعرّف فقط (إشعار) وفشل الجلب: خطأ مع «إعادة المحاولة» بدل صفحة فارغة.
      final detailsError = controller.detailsError.value;
      if (item == null && detailsError != null) {
        return Scaffold(
          appBar: AppBar(title: ClippedText('instructor_details'.tr)),
          body: AppLoadErrorState(message: detailsError, onRetry: controller.loadDetails),
        );
      }

      final name = item?.name ?? 'instructor_details'.tr;

      return DefaultTabController(
        length: 4,
        child: Scaffold(
          // الشريط أبيض فوق التدرّج البنفسجي وداكن بعد طيّه (كان داكناً فوق البنفسجي فلا يُقرأ).
          body: AppHeaderSnap(
            child: CollapsingHeroScope(
              collapseOffset: () => AppDetailHero.collapseOffset(context, avatarSize: _InstructorHeroAvatar.size),
              builder: (context, collapsed) => RefreshIndicator(
                color: AppColors.primary,
                edgeOffset: MediaQuery.paddingOf(context).top + kToolbarHeight,
                // قوائم التبويبات رأسية داخل PageView أفقي: نقبل كل إشعار رأسي (الأفقي للتبديل بين التبويبات لا يحدّث).
                notificationPredicate: (n) => n.metrics.axis == Axis.vertical,
                onRefresh: controller.loadDetails,
                child: NestedScrollView(
                  headerSliverBuilder: (context, inner) => [
                    // الجزء المثبّت (الشريط والتبويبات) يُحسب في كل تبويب ([AppNestedTabScrollView]).
                    SliverOverlapAbsorber(
                      handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
                      sliver: SliverAppBar(
                        expandedHeight: AppDetailHero.expandedHeight(context, avatarSize: _InstructorHeroAvatar.size),
                        pinned: true,
                        backgroundColor: AppColors.surface,
                        iconTheme: HeroAppBarStyle.icons(collapsed),
                        actionsIconTheme: HeroAppBarStyle.icons(collapsed),
                        titleTextStyle: HeroAppBarStyle.title(collapsed),
                        systemOverlayStyle: HeroAppBarStyle.overlay(collapsed),
                        // مفضلة المدرّسين غير مدعومة في الخادم (POST /student/favorites يقبل الدورات فقط) — مخفية حتى تُضاف.
                        // العنوان في الشريط بعد الانطواء فقط؛ وهو مفتوح يعرض الرأس الاسم تحت الصورة.
                        title: AnimatedOpacity(
                          opacity: collapsed ? 1 : 0,
                          duration: AppMotion.fast,
                          child: ClippedText(name, maxLines: 1),
                        ),
                        flexibleSpace: FlexibleSpaceBar(
                          background: AppDetailHeroContent(
                            name: name,
                            background: const Stack(
                              fit: StackFit.expand,
                              children: [
                                DecoratedBox(decoration: BoxDecoration(gradient: AppGradients.primary)),
                                BrandBannerPattern(),
                              ],
                            ),
                            avatar: _InstructorHeroAvatar(instructor: item),
                          ),
                        ),
                        bottom: PreferredSize(
                          preferredSize: const Size.fromHeight(60),
                          child: ColoredBox(
                            color: AppColors.surface,
                            child: Builder(
                              builder: (context) => Padding(
                                padding: AppTabBarSection.padding,
                                child: AppSegmentedTabBar(
                                  controller: DefaultTabController.of(context),
                                  tabs: [
                                    Tab(text: 'tab_info'.tr),
                                    Tab(text: 'tab_courses'.tr),
                                    Tab(text: 'tab_institutes'.tr),
                                    Tab(text: 'tab_reviews'.tr),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  body: TabBarView(
                    children: [
                      _InstructorInfoTab(instructor: item, controller: controller),
                      _InstructorCoursesTab(controller: controller),
                      _InstructorInstitutesTab(instructor: item),
                      _InstructorReviewsTab(controller: controller),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _InstructorHeroAvatar extends StatelessWidget {
  const _InstructorHeroAvatar({required this.instructor});

  final InstructorModel? instructor;

  static const double size = 104;

  @override
  Widget build(BuildContext context) {
    final url = instructor?.resolvedImageUrl;
    final fallback = InstructorPlaceholder(name: instructor?.name);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: Colors.white, width: 4),
        boxShadow: const [BoxShadow(color: AppColors.shadowPurple, blurRadius: 20, offset: Offset(0, 8))],
      ),
      child: ClipOval(
        child: url != null ? AppNetworkImage(url: url, fit: BoxFit.cover, errorWidget: fallback) : fallback,
      ),
    );
  }
}

class _InstructorInfoTab extends StatelessWidget {
  const _InstructorInfoTab({required this.instructor, required this.controller});

  final InstructorModel? instructor;
  final InstructorDetailsController controller;

  @override
  Widget build(BuildContext context) {
    if (instructor == null) {
      return AppNestedTabScrollView(
        slivers: [AppEmptyState.sliver(message: 'no_description'.tr, icon: Icons.info_outline_rounded)],
      );
    }

    return AppNestedTabScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, AppLayout.scrollBottomInset(context)),
          sliver: SliverList.list(
            children: [
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            instructor!.name,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppTextSize.xxl),
                          ),
                        ),
                        if (instructor!.isPrivate)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(AppRadius.full),
                            ),
                            child: Text(
                              'private_instructor_badge'.tr,
                              style: const TextStyle(
                                color: AppColors.primaryInk,
                                fontWeight: FontWeight.w700,
                                fontSize: AppTextSize.xs,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      instructor!.specializationLabel ?? 'instructor_default'.tr,
                      style: const TextStyle(color: AppColors.primaryInk, fontWeight: FontWeight.w700),
                    ),
                    if (instructor!.experienceYears > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        pluralTr('instructor_experience', instructor!.experienceYears),
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('about_instructor'.tr, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    Text(
                      instructor!.bio?.trim().isNotEmpty == true ? instructor!.bio! : 'no_description'.tr,
                      style: const TextStyle(color: AppColors.textSecondary, height: 1.45),
                    ),
                  ],
                ),
              ),
              // Obx هنا لا في الصفحة: CollapsingHeroScope يبني محتواه خارج Obx الصفحة، فكان العدد يبقى 0
              // حتى أول تمرير. وقبل وصوله (أو إن تعذّر) «—»؛ والصفر المؤكد لا يُعرض، ولا خبرة غير مذكورة.
              Obx(() {
                final total = controller.totalCourses.value;
                final unknown =
                    total == 0 && (controller.isLoadingCourses.value || controller.coursesError.value != null);
                final years = instructor!.experienceYears;
                final showCourses = total > 0 || unknown;
                if (!showCourses && years <= 0) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    children: [
                      if (showCourses)
                        Expanded(
                          child: _StatChip(label: 'stat_courses'.tr, value: unknown ? '—' : '$total'),
                        ),
                      if (showCourses && years > 0) const SizedBox(width: 10),
                      if (years > 0)
                        Expanded(
                          child: _StatChip(
                            label: 'stat_experience'.tr,
                            value: pluralTr('instructor_years_short', years),
                          ),
                        ),
                    ],
                  ),
                );
              }),
              if (instructor!.hourlyPrice != null || instructor!.sessionPrice != null) ...[
                const SizedBox(height: 12),
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('instructor_pricing'.tr, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 12),
                      if (instructor!.hourlyPrice != null)
                        _InfoRow(
                          icon: Icons.schedule_rounded,
                          label: 'hourly_price'.tr,
                          value: instructor!.hourlyPrice!,
                        ),
                      if (instructor!.sessionPrice != null) ...[
                        const SizedBox(height: 10),
                        _InfoRow(
                          icon: Icons.event_available_rounded,
                          label: 'session_price'.tr,
                          value: instructor!.sessionPrice!,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (instructor!.mobile != null && instructor!.mobile!.isNotEmpty) ...[
                const SizedBox(height: 12),
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('contact_instructor'.tr, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 12),
                      _InfoRow(icon: Icons.phone_rounded, label: 'phone'.tr, value: instructor!.mobile!),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _copyPhone(instructor!.mobile!),
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          label: Text('copy_phone'.tr),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (instructor!.address != null && instructor!.address!.isNotEmpty) ...[
                const SizedBox(height: 12),
                SoftCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const AppFirstLineIcon(
                        Icons.location_on_rounded,
                        size: 22,
                        color: AppColors.primary,
                        textStyle: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('address'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text(
                              instructor!.address!,
                              style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void _copyPhone(String phone) {
    Clipboard.setData(ClipboardData(text: phone));
    AppToast.show('copied'.tr, 'phone_copied'.tr, kind: ToastKind.success);
  }
}

class _InstructorCoursesTab extends StatelessWidget {
  const _InstructorCoursesTab({required this.controller});

  final InstructorDetailsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isLoadingCourses.value && controller.courses.isEmpty) {
        // حشوة القائمة الحقيقية نفسها (12 من الأعلى) كي لا تتحرك البطاقات عند وصول البيانات.
        return AppNestedTabScrollView(
          physics: const NeverScrollableScrollPhysics(),
          slivers: [
            AppSliverRowListSkeleton(padding: EdgeInsets.fromLTRB(16, 12, 16, AppLayout.scrollBottomInset(context))),
          ],
        );
      }
      final error = controller.coursesError.value;
      if (controller.courses.isEmpty && error != null) {
        return AppNestedTabScrollView(
          slivers: [
            AppEmptyState.sliver(
              message: error,
              icon: Icons.cloud_off_outlined,
              action: FilledButton(onPressed: controller.retryCourses, child: Text('retry'.tr)),
            ),
          ],
        );
      }
      if (controller.courses.isEmpty) {
        return AppNestedTabScrollView(
          slivers: [AppEmptyState.sliver(message: 'no_courses_for_instructor'.tr, icon: Icons.menu_book_outlined)],
        );
      }

      // بطاقة نتائج البحث نفسها ([CourseRowCard]).
      return AppNestedTabScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, AppLayout.scrollBottomInset(context)),
            sliver: SliverList.separated(
              itemCount: controller.courses.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final course = controller.courses[i];
                return CourseRowCard(
                  course: course,
                  onTap: () => Get.toNamed(AppRoutes.courseDetails, arguments: course),
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            child: AppLoadMoreFooter(
              hasMore: controller.hasMoreCourses.value,
              isLoading: controller.isLoadingMoreCourses.value,
              failed: controller.loadMoreCoursesFailed.value,
              onLoadMore: controller.loadMoreCourses,
            ),
          ),
        ],
      );
    });
  }
}

/// تقييمات دورات المدرّس من `GET /instructors/{id}/reviews` (الأحدث أولاً، مع اسم الدورة).
class _InstructorReviewsTab extends StatelessWidget {
  const _InstructorReviewsTab({required this.controller});

  final InstructorDetailsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final reviews = controller.reviews.toList(growable: false);
      if (controller.isLoadingReviews.value && reviews.isEmpty) {
        return const AppNestedTabScrollView(
          physics: NeverScrollableScrollPhysics(),
          slivers: [AppSliverListSkeleton(itemCount: 3)],
        );
      }
      final reviewsError = controller.reviewsError.value;
      if (reviews.isEmpty && reviewsError != null) {
        return AppNestedTabScrollView(
          slivers: [
            AppEmptyState.sliver(
              message: reviewsError,
              icon: Icons.cloud_off_outlined,
              action: FilledButton(onPressed: controller.retryReviews, child: Text('retry'.tr)),
            ),
          ],
        );
      }
      if (reviews.isEmpty) {
        return AppNestedTabScrollView(
          slivers: [AppEmptyState.sliver(message: 'no_instructor_reviews'.tr, icon: Icons.reviews_outlined)],
        );
      }
      final avg = reviews.map((r) => r.rating).reduce((a, b) => a + b) / reviews.length;
      return AppNestedTabScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, AppLayout.scrollBottomInset(context)),
            sliver: SliverList.separated(
              itemCount: reviews.length + 1,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                if (i == 0) {
                  return Row(
                    children: [
                      const Icon(Icons.star_rounded, color: AppColors.ratingStar, size: 22),
                      const SizedBox(width: 6),
                      Text(
                        avg.toStringAsFixed(1),
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppTextSize.xl),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        pluralTr('reviews_total', reviews.length),
                        style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                      ),
                    ],
                  );
                }
                final review = reviews[i - 1];
                return ReviewCard(
                  review: review,
                  showCourse: true,
                  onReport: Get.find<TokenStorage>().isLoggedIn ? () => ReviewReportFlow.start(context, review) : null,
                );
              },
            ),
          ),
        ],
      );
    });
  }
}

class _InstructorInstitutesTab extends StatelessWidget {
  const _InstructorInstitutesTab({required this.instructor});

  final InstructorModel? instructor;

  @override
  Widget build(BuildContext context) {
    final institutes = instructor?.institutes ?? const <InstructorInstituteLink>[];
    if (institutes.isEmpty) {
      return AppNestedTabScrollView(
        slivers: [AppEmptyState.sliver(message: 'no_institutes_for_instructor'.tr, icon: Icons.apartment_outlined)],
      );
    }

    return AppNestedTabScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, AppLayout.scrollBottomInset(context)),
          sliver: SliverList.separated(
            itemCount: institutes.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) {
              final linked = institutes[i];
              final address = linked.address?.trim() ?? '';
              // بطاقة تبويب المعاهد نفسها، ببيانات الربط فقط: لا شعار (أيقونة المبنى) ولا عدد دورات (يُخفى).
              final institute = InstituteModel(
                id: linked.id,
                name: linked.name,
                city: address,
                rating: linked.rating,
                coursesCount: 0,
                description: linked.description,
                address: linked.address,
                isVerified: linked.isVerified,
              );
              return InstituteListCard(
                institute: institute,
                showCoursesCount: false,
                onTap: () => Get.toNamed(
                  AppRoutes.instituteDetails,
                  arguments: institute.copyWith(city: address.isEmpty ? '—' : address),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.primary, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: AppColors.textSecondary, fontSize: AppTextSize.xs),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppTextSize.lg),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(color: AppColors.indicatorFill, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppTextSize.xl, color: AppColors.primaryInk),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: AppTextSize.xs, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
