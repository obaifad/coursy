import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/models/app_models.dart';
import '../theme/app_colors.dart';
import '../theme/app_fonts.dart';
import 'app_widgets.dart';
import 'clipped_text.dart';
import 'design_system.dart';
import 'review_widgets.dart';

/// آراء الطلاب في بطاقة واحدة، بين كل رأيين خط رفيع (صفحتا الدورة والمعهد).
class ReviewsListCard extends StatelessWidget {
  const ReviewsListCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SoftCard(
    padding: const EdgeInsetsDirectional.fromSTEB(14, 2, 6, 2),
    child: Column(
      children: [
        for (final (i, child) in children.indexed) ...[if (i > 0) const ReviewDivider(), child],
      ],
    ),
  );
}

class ReviewDivider extends StatelessWidget {
  const ReviewDivider({super.key});

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1, endIndent: 8, color: AppColors.surfaceVariant);
}

/// رأي واحد (صفحات الدورة والمدرّس والمعهد): صورة صاحبه أو أول حرف من اسمه، الاسم، والنجوم، واسم الدورة إن
/// وُجد (تقييمات المدرّس والمعهد تشمل دوراتهما) أو «تقييم للمعهد». التقييم نجوم فقط: تعليق قديم إن أرسله
/// الخادم لا يُعرض.
class ReviewTile extends StatelessWidget {
  const ReviewTile({super.key, required this.review, this.showCourse = false, this.isMine = false, this.onReport});

  final ReviewModel review;
  final bool showCourse;

  /// تقييم المستخدم نفسه: عليه «أنت» ولا يُبلَّغ عنه.
  final bool isMine;

  /// يُظهر قائمة «إبلاغ» (للطالب المسجّل فقط).
  final VoidCallback? onReport;

  /// أضيق من هذا (مع تكبير الخط): النجوم تحت الاسم بدل أن تقصّه.
  static const double _inlineStarsWidth = 290;

  @override
  Widget build(BuildContext context) {
    final name = review.studentName.trim();
    final image = review.resolvedStudentImageUrl;
    final report = isMine ? null : onReport;
    // في قائمة المعهد: تقييم المعهد نفسه يُوسَم بذلك، وتقييم الدورة باسمها.
    final about = review.isInstituteReview ? 'review_type_institute'.tr : review.courseTitle?.trim();
    return LayoutBuilder(
      builder: (context, constraints) {
        final inline = constraints.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= _inlineStarsWidth;
        final stars = ReviewStars(review.rating);
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 62),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                ClipOval(
                  child: SizedBox.square(
                    dimension: 38,
                    child: image != null
                        ? AppNetworkImage(url: image, width: 38, height: 38, errorWidget: _initial(name))
                        : _initial(name),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: ClippedText(
                              name.isEmpty ? 'student'.tr : name,
                              maxLines: 1,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          if (isMine && name != 'review_you'.tr) ...[const SizedBox(width: 6), const _MineBadge()],
                        ],
                      ),
                      if (!inline) Padding(padding: const EdgeInsets.only(top: 2), child: stars),
                      if (showCourse && about != null && about.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        ClippedText(
                          about,
                          maxLines: 2,
                          style: const TextStyle(fontSize: AppTextSize.xs, height: 1.4, color: AppColors.textSecondary),
                        ),
                      ],
                    ],
                  ),
                ),
                if (inline) ...[const SizedBox(width: 8), stars],
                if (report != null)
                  PopupMenuButton<int>(
                    tooltip: 'review_report_title'.tr,
                    icon: const Icon(Icons.more_vert_rounded, size: 20, color: AppColors.textSecondary),
                    padding: EdgeInsets.zero,
                    onSelected: (_) => report(),
                    itemBuilder: (_) => [
                      PopupMenuItem<int>(
                        value: 0,
                        child: Row(
                          children: [
                            const Icon(Icons.flag_outlined, size: 18, color: AppColors.textSecondary),
                            const SizedBox(width: 8),
                            Text('review_report_action'.tr),
                          ],
                        ),
                      ),
                    ],
                  )
                else
                  // نجوم تقييمي في عمود نجوم غيري؛ وللزائر (بلا قائمة أصلاً) هامش البطاقة فقط.
                  SizedBox(width: isMine && onReport != null ? 48 : 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _initial(String name) {
    return ColoredBox(
      color: AppColors.indicatorFill,
      child: Center(
        child: Text(
          name.isNotEmpty ? name.characters.first.toUpperCase() : '?',
          style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primaryInk),
        ),
      ),
    );
  }
}

class _MineBadge extends StatelessWidget {
  const _MineBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
    decoration: const BoxDecoration(color: AppColors.indicatorFill, borderRadius: AppCorners.xs),
    child: Text(
      'review_you'.tr,
      style: const TextStyle(fontSize: AppTextSize.xs, fontWeight: FontWeight.w800, color: AppColors.primaryInk),
    ),
  );
}
