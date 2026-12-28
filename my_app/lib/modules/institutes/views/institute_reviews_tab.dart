import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../../core/locale/locale_rebuild.dart';
import '../../../core/locale/plural.dart';
import '../../../core/models/app_models.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../widgets/app_dialog.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/review_card.dart';
import '../../../widgets/review_report.dart';
import '../../../widgets/review_widgets.dart';
import '../controllers/institutes_controller.dart';

/// تبويب «التقييمات» في صفحة المعهد: الملخّص (المتوسط والعدد من الخادم)، تقييم الطالب أو نموذج
/// التقييم (نجوم فقط، بلا تعليق مكتوب)، ثم القائمة — تقييمات المعهد نفسه وتقييمات دوراته، كلٌّ موسوم بنوعه.
class InstituteReviewsTab extends StatelessWidget {
  const InstituteReviewsTab({super.key, required this.controller});
  final InstituteDetailsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = localeRebuildToken;
      final institute = controller.institute.value;
      final reviews = controller.reviews.toList(growable: false);
      final error = controller.reviewsError.value;
      if (reviews.isEmpty && error != null) {
        return AppNestedTabScrollView(
          slivers: [
            AppEmptyState.sliver(
              message: error,
              icon: Icons.cloud_off_outlined,
              action: FilledButton(onPressed: controller.loadDetails, child: Text('retry'.tr)),
            ),
          ],
        );
      }
      final padding = AppLayout.scrollPadding(context, top: 16);
      if (reviews.isEmpty && controller.isLoading.value) {
        return AppNestedTabScrollView(
          physics: const NeverScrollableScrollPhysics(),
          slivers: [
            Skeletonizer.sliver(
              enabled: true,
              child: SliverPadding(
                padding: padding,
                sliver: SliverList.list(
                  children: [
                    ReviewsListCard(children: [for (var i = 0; i < 3; i++) ReviewTile(review: _skeletonReview)]),
                  ],
                ),
              ),
            ),
          ],
        );
      }
      // لا تقييمات ولا يستطيع هذا المستخدم التقييم الآن: بطاقة واحدة فيها الخطوة التالية بدل بطاقتين.
      final canRate = controller.isLoggedIn && institute != null && (institute.canReview || institute.myReview != null);
      if (reviews.isEmpty && (institute?.reviewsCount ?? 0) <= 0 && !canRate) {
        return AppNestedTabScrollView(
          slivers: [
            SliverPadding(
              padding: padding,
              sliver: SliverToBoxAdapter(child: _NoReviewsCard(controller: controller)),
            ),
          ],
        );
      }
      return AppNestedTabScrollView(
        slivers: [
          SliverPadding(
            padding: padding,
            sliver: SliverList.list(
              children: [
                if (reviews.isNotEmpty || (institute?.reviewsCount ?? 0) > 0) ...[
                  _ReviewsSummary(institute: institute, reviews: reviews),
                  const SizedBox(height: 14),
                ],
                _InstituteReviewForm(controller: controller),
                if (reviews.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  Text('recent_reviews'.tr, style: AppTypography.sectionTitle()),
                  const SizedBox(height: 10),
                  ReviewsListCard(
                    children: [
                      for (final r in reviews)
                        ReviewTile(
                          review: r,
                          showCourse: true,
                          isMine: r.id > 0 && r.id == institute?.myReview?.id,
                          onReport: controller.isLoggedIn ? () => ReviewReportFlow.start(context, r) : null,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    });
  }

  static final _skeletonReview = ReviewModel(id: 0, rating: 5, comment: '', studentName: 'اسم الطالب');
}

/// لا تقييمات بعد: كيف يصير الطالب أول من يقيّم، وزر ينقله إلى الدورات (أو إلى الدخول للزائر).
class _NoReviewsCard extends StatelessWidget {
  const _NoReviewsCard({required this.controller});
  final InstituteDetailsController controller;

  static const int _coursesTab = 1;

  /// Obx خاص بها: الدورات قد تصل بعد فتح التبويب.
  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final guest = !controller.isLoggedIn;
    final hasCourses = controller.displayedCoursesCount > 0;
    final action = guest || hasCourses;
    return NoReviewsCard(
      message:
          (guest
                  ? 'institute_no_reviews_guest'
                  : hasCourses
                  ? 'institute_no_reviews_student'
                  : 'institute_review_not_eligible')
              .tr,
      actionLabel: action ? (guest ? 'login' : 'institute_view_courses').tr : null,
      actionIcon: guest ? Icons.login_rounded : Icons.menu_book_rounded,
      onAction: guest ? controller.loginToReview : () => DefaultTabController.of(context).animateTo(_coursesTab),
    );
  }
}

class _ReviewsSummary extends StatelessWidget {
  const _ReviewsSummary({required this.institute, required this.reviews});
  final InstituteModel? institute;
  final List<ReviewModel> reviews;

  @override
  Widget build(BuildContext context) {
    // المتوسط والعدد من الخادم (يشملان كل الصفحات)؛ القائمة احتياط إن لم يرسلهما.
    final count = institute?.reviewsCount ?? reviews.length;
    final listAverage = reviews.isEmpty ? 0.0 : reviews.map((r) => r.rating).reduce((a, b) => a + b) / reviews.length;
    final serverRating = institute?.rating ?? 0;
    final average = serverRating > 0 ? serverRating : listAverage;

    if (count <= 0 || average <= 0) {
      return SoftCard(
        child: Row(
          children: [
            const Icon(Icons.star_outline_rounded, color: AppColors.ratingStar, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'institute_no_reviews_yet'.tr,
                style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
              ),
            ),
          ],
        ),
      );
    }

    final distribution = <int, int>{};
    for (final review in reviews) {
      distribution[review.rating] = (distribution[review.rating] ?? 0) + 1;
    }
    return SoftCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Text(
                average.toStringAsFixed(1),
                style: const TextStyle(
                  fontSize: AppTextSize.display,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryInk,
                ),
              ),
              Row(
                children: List.generate(5, (i) {
                  return Icon(
                    i < average.round() ? Icons.star_rounded : Icons.star_border_rounded,
                    color: AppColors.ratingStar,
                    size: 18,
                  );
                }),
              ),
              const SizedBox(height: 4),
              Text(
                pluralTr('reviews_total', count),
                style: const TextStyle(color: AppColors.textSecondary, fontSize: AppTextSize.xs),
              ),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'rating_distribution'.tr,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppTextSize.sm),
                ),
                const SizedBox(height: 8),
                ...List.generate(5, (i) {
                  final star = 5 - i;
                  final starCount = distribution[star] ?? 0;
                  final ratio = reviews.isEmpty ? 0.0 : starCount / reviews.length;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Text(
                          '$star',
                          style: const TextStyle(fontSize: AppTextSize.xs, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.full),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 6,
                              backgroundColor: AppColors.indicatorFill,
                              color: AppColors.ratingStar,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$starCount',
                          style: const TextStyle(fontSize: AppTextSize.xs, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// حالات بطاقة التقييم: غير مسجّل، غير مؤهّل، له تقييم (عرض مع تعديل/حذف)، أو النموذج.
class _InstituteReviewForm extends StatelessWidget {
  const _InstituteReviewForm({required this.controller});
  final InstituteDetailsController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final institute = controller.institute.value;
    if (institute == null) return const SizedBox.shrink();

    if (!controller.isLoggedIn) {
      return ReviewHintCard(
        message: 'institute_review_login_hint'.tr,
        actionLabel: 'login'.tr,
        onAction: controller.loginToReview,
      );
    }

    final mine = institute.myReview;
    final editing = controller.isEditingReview.value;

    if (mine != null && !editing) {
      return MyReviewCard(
        title: 'institute_your_review'.tr,
        rating: mine.rating,
        editLabel: 'institute_review_edit'.tr,
        deleteLabel: 'institute_review_delete'.tr,
        deleting: controller.isDeletingReview.value,
        onEdit: controller.startEditingReview,
        onDelete: _confirmDelete,
      );
    }

    if (mine == null && !institute.canReview) {
      return ReviewHintCard(message: 'institute_review_not_eligible'.tr);
    }

    final updating = editing && mine != null;
    return RatingPickerCard(
      question: updating ? 'institute_review_edit_title'.tr : 'institute_rate_question'.tr,
      rating: controller.reviewRating.value,
      onRating: (star) => controller.reviewRating.value = star,
      submitLabel: updating ? 'institute_review_save'.tr : 'submit_review'.tr,
      loading: controller.isSubmittingReview.value,
      onSubmit: controller.submitReview,
      onCancel: updating ? controller.cancelEditingReview : null,
    );
  }

  Future<void> _confirmDelete() async {
    final confirmed = await AppDialog.confirm(
      icon: Icons.delete_outline_rounded,
      tone: AppDialogTone.danger,
      title: 'institute_review_delete_title'.tr,
      message: 'institute_review_delete_confirm'.tr,
      confirmLabel: 'institute_review_delete'.tr,
      cancelLabel: 'dialog_back'.tr,
    );
    if (confirmed) await controller.deleteMyReview();
  }
}
