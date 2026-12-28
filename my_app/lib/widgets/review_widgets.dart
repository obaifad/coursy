import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../modules/auth/widgets/register_form_widgets.dart';
import '../theme/app_colors.dart';
import '../theme/app_fonts.dart';
import 'design_system.dart';

/// «ممتاز»، «جيد جداً»... مقابل عدد النجوم.
String ratingWord(int rating) => 'rating_word_${rating.clamp(1, 5)}'.tr;

/// نجوم للعرض فقط.
class ReviewStars extends StatelessWidget {
  const ReviewStars(this.rating, {super.key, this.size = 16});

  final int rating;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'rate_n_of_5'.trParams({'n': '$rating'}),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 5; i++)
          Icon(i < rating ? Icons.star_rounded : Icons.star_border_rounded, color: AppColors.ratingStar, size: size),
      ],
    ),
  );
}

/// كتابة التقييم وتعديله (الدورة والمعهد): تبدأ النجوم فارغة ([rating] = 0) ولا يُرسل شيء قبل الاختيار —
/// كانت الخمس معبّأة مسبقاً فتُرسل بضغطة واحدة.
class RatingPickerCard extends StatelessWidget {
  const RatingPickerCard({
    super.key,
    required this.question,
    required this.rating,
    required this.onRating,
    required this.submitLabel,
    required this.onSubmit,
    this.loading = false,
    this.note,
    this.onCancel,
  });

  final String question;
  final int rating;
  final ValueChanged<int> onRating;
  final String submitLabel;
  final VoidCallback onSubmit;
  final bool loading;

  /// سطر صغير تحت الزر.
  final String? note;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final chosen = rating > 0;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(question, textAlign: TextAlign.center, style: AppTypography.sectionTitle()),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var star = 1; star <= 5; star++)
                IconButton(
                  tooltip: 'rate_n_of_5'.trParams({'n': '$star'}),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: loading ? null : () => onRating(star),
                  icon: Icon(
                    star <= rating ? Icons.star_rounded : Icons.star_border_rounded,
                    color: AppColors.ratingStar,
                    size: 40,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Semantics(
            liveRegion: true,
            child: Text(
              chosen ? ratingWord(rating) : 'rating_tap_stars'.tr,
              textAlign: TextAlign.center,
              style: AppFonts.tajawal(
                fontSize: AppTextSize.lg,
                fontWeight: chosen ? FontWeight.w800 : FontWeight.w600,
                color: chosen ? AppColors.warningText : AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 14),
          RegisterGradientButton(label: submitLabel, loading: loading, onPressed: chosen && !loading ? onSubmit : null),
          if (note != null) ...[const SizedBox(height: 12), _Note(Icons.info_outline_rounded, note!)],
          if (onCancel != null) ...[
            const SizedBox(height: 4),
            TextButton(onPressed: loading ? null : onCancel, child: Text('cancel'.tr)),
          ],
        ],
      ),
    );
  }
}

/// لا تقييمات بعد: خمس نجوم فارغة وجملة تشرح متى يمكن التقييم، وزر اختياري للخطوة التالية.
class NoReviewsCard extends StatelessWidget {
  const NoReviewsCard({super.key, required this.message, this.actionLabel, this.actionIcon, this.onAction});

  final String message;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => SoftCard(
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 5; i++)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 3),
                  child: Icon(Icons.star_border_rounded, color: AppColors.ratingStar, size: 30),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text('no_reviews_title'.tr, textAlign: TextAlign.center, style: AppTypography.sectionTitle()),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: AppTextSize.md, height: 1.6),
        ),
        if (actionLabel != null) ...[
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: onAction,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 48),
              backgroundColor: AppColors.indicatorFill,
              foregroundColor: AppColors.primaryInk,
              shape: const RoundedRectangleBorder(borderRadius: AppCorners.sm),
              textStyle: AppFonts.tajawal(fontSize: AppTextSize.lg, fontWeight: FontWeight.w800),
            ),
            icon: Icon(actionIcon, size: 20),
            label: Text(actionLabel!, textAlign: TextAlign.center),
          ),
        ],
      ],
    ),
  );
}

/// متى يمكن التقييم، حين توجد تقييمات لغيره.
class ReviewHintCard extends StatelessWidget {
  const ReviewHintCard({super.key, required this.message, this.actionLabel, this.onAction});

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => SoftCard(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppFirstLineIcon(
              Icons.info_outline_rounded,
              size: 22,
              color: AppColors.primary,
              textStyle: TextStyle(height: 1.4),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: const TextStyle(height: 1.4, color: AppColors.textSecondary)),
            ),
          ],
        ),
        if (actionLabel != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ),
      ],
    ),
  );
}

/// تقييم المستخدم المحفوظ: نجومه وكلمتها، وزرّا التعديل والحذف.
class MyReviewCard extends StatelessWidget {
  const MyReviewCard({
    super.key,
    required this.title,
    required this.rating,
    required this.editLabel,
    required this.deleteLabel,
    required this.onEdit,
    required this.onDelete,
    this.deleting = false,
  });

  final String title;
  final int rating;
  final String editLabel;
  final String deleteLabel;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool deleting;

  @override
  Widget build(BuildContext context) => SoftCard(
    padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 12, 14),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTypography.sectionTitle()),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ReviewStars(rating, size: 20),
                  Text(
                    ratingWord(rating),
                    style: AppFonts.tajawal(
                      fontSize: AppTextSize.sm,
                      fontWeight: FontWeight.w800,
                      color: AppColors.warningText,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _SquareButton(
          tooltip: editLabel,
          icon: Icons.edit_outlined,
          background: AppColors.indicatorFill,
          color: AppColors.primaryInk,
          onPressed: deleting ? null : onEdit,
        ),
        const SizedBox(width: 8),
        _SquareButton(
          tooltip: deleteLabel,
          icon: Icons.delete_outline_rounded,
          background: AppColors.dangerSoft,
          color: AppColors.dangerText,
          loading: deleting,
          onPressed: deleting ? null : onDelete,
        ),
      ],
    ),
  );
}

/// بعد إرسال تقييم لا يقبل التعديل (تقييم الدورة).
class ReviewThanksCard extends StatelessWidget {
  const ReviewThanksCard({super.key, required this.note, this.rating});

  final String note;
  final int? rating;

  @override
  Widget build(BuildContext context) => SoftCard(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(
          child: CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.successSoft,
            child: Icon(Icons.check_rounded, color: AppColors.success, size: 28),
          ),
        ),
        const SizedBox(height: 10),
        Text('review_thanks_title'.tr, textAlign: TextAlign.center, style: AppTypography.sectionTitle()),
        if (rating != null && rating! > 0) ...[
          const SizedBox(height: 8),
          Center(child: ReviewStars(rating!, size: 26)),
        ],
        const SizedBox(height: 12),
        _Note(Icons.lock_outline_rounded, note),
      ],
    ),
  );
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({
    required this.tooltip,
    required this.icon,
    required this.background,
    required this.color,
    required this.onPressed,
    this.loading = false,
  });

  final String tooltip;
  final IconData icon;
  final Color background;
  final Color color;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      fixedSize: const Size.square(48),
      backgroundColor: background,
      disabledBackgroundColor: background,
      foregroundColor: color,
      shape: const RoundedRectangleBorder(borderRadius: AppCorners.sm),
    ),
    icon: loading
        ? SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: color))
        : Icon(icon, size: 20),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(icon, size: 16, color: AppColors.textSecondary),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          text,
          style: const TextStyle(fontSize: AppTextSize.xs, height: 1.4, color: AppColors.textSecondary),
        ),
      ),
    ],
  );
}
