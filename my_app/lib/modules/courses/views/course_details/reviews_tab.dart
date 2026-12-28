part of '../course_details_view.dart';

class _ReviewsTab extends StatelessWidget {
  const _ReviewsTab({required this.controller});
  final CourseDetailsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final reviews = controller.reviews;
      final average = _reviewAverage(reviews);
      final distribution = _ratingDistribution(reviews);

      return _CourseTabScrollBody(
        children: [
          if (reviews.isNotEmpty) ...[
            SoftCard(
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
                        pluralTr('reviews_total', reviews.length),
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
                          final count = distribution[star] ?? 0;
                          final ratio = reviews.isEmpty ? 0.0 : count / reviews.length;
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
                                  '$count',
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
            ),
            const SizedBox(height: 14),
          ],
          _ReviewFormSection(controller: controller),
          if (reviews.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('recent_reviews'.tr, style: AppTypography.sectionTitle()),
            const SizedBox(height: 10),
            ReviewsListCard(
              children: [
                for (final r in reviews.take(8))
                  ReviewTile(
                    review: r,
                    isMine: r.id > 0 && r.id == controller.myReview.value?.id,
                    onReport: controller.isLoggedIn ? () => ReviewReportFlow.start(context, r) : null,
                  ),
              ],
            ),
          ],
        ],
      );
    });
  }
}

/// داخل Obx خاص به: Obx الأب يتتبّع التقييمات فقط، فكان الهيكل (أو «غير مسجّل») يبقى بعد انتهاء
/// التحقق من التسجيل حتى تبديل التبويب.
class _ReviewFormSection extends StatelessWidget {
  const _ReviewFormSection({required this.controller});
  final CourseDetailsController controller;

  @override
  Widget build(BuildContext context) => Obx(() {
    final card = _card();
    // المسافة هنا لا في الأب: قد لا يكون للزائر بطاقة أصلاً.
    return card == null ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(bottom: 8), child: card);
  });

  Widget? _card() {
    final noReviews = controller.reviews.isEmpty;
    if (!controller.isLoggedIn) {
      return noReviews ? NoReviewsCard(message: 'review_completed_required'.tr) : null;
    }
    if (controller.isCheckingEnrollment.value) {
      return Skeletonizer(
        enabled: true,
        child: noReviews
            ? NoReviewsCard(message: 'review_completed_required'.tr)
            : ReviewHintCard(message: 'review_completed_required'.tr),
      );
    }
    if (!controller.isEnrolled.value) {
      final message = controller.hasCourseEnrollment.value
          ? 'review_completed_required'.tr
          : 'review_not_enrolled_hint'.tr;
      return noReviews ? NoReviewsCard(message: message) : ReviewHintCard(message: message);
    }
    if (controller.hasSubmittedReview.value) {
      return ReviewThanksCard(note: 'review_locked_note'.tr, rating: controller.myReview.value?.rating);
    }
    return RatingPickerCard(
      question: 'course_rate_question'.tr,
      rating: controller.courseRating.value,
      onRating: (star) => controller.courseRating.value = star,
      submitLabel: 'submit_review'.tr,
      loading: controller.isSubmittingReview.value,
      onSubmit: controller.submitReviews,
      note: 'review_final_note'.tr,
    );
  }
}

double _reviewAverage(List<ReviewModel> reviews) {
  if (reviews.isEmpty) return 0;
  return reviews.map((r) => r.rating).reduce((a, b) => a + b) / reviews.length;
}

Map<int, int> _ratingDistribution(List<ReviewModel> reviews) {
  final map = <int, int>{};
  for (final review in reviews) {
    map[review.rating] = (map[review.rating] ?? 0) + 1;
  }
  return map;
}
