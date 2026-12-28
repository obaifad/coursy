import 'package:flutter/material.dart';

import '../core/models/app_models.dart';
import '../theme/app_colors.dart';
import '../theme/app_fonts.dart';
import 'app_widgets.dart';
import 'clipped_text.dart';

/// لوحة المادة مصغّرة إلى مربع بجانب اسم الدورة.
class CourseThumb extends StatelessWidget {
  const CourseThumb({super.key, required this.course, this.size = 48});

  final CourseModel course;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: SizedBox.square(
        dimension: size,
        child: FittedBox(
          child: SizedBox.square(
            dimension: 96,
            child: CourseSubjectTile(subject: courseSubject(course), category: course.categoryName),
          ),
        ),
      ),
    );
  }
}

/// أي دورة تخصّ النافذة: لوحة المادة واسم الدورة ومعهدها على خلفية خفيفة.
class CourseDialogDetail extends StatelessWidget {
  const CourseDialogDetail({super.key, required this.course});

  final CourseModel course;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: AppColors.surfaceSoft, borderRadius: BorderRadius.circular(AppRadius.sm)),
      child: Row(
        children: [
          CourseThumb(course: course, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClippedText(
                  course.title,
                  maxLines: 2,
                  style: AppFonts.tajawal(
                    fontSize: AppTextSize.sm,
                    fontWeight: FontWeight.w800,
                    height: 1.35,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (course.institute.trim().isNotEmpty)
                  ClippedText(
                    course.institute,
                    maxLines: 1,
                    style: AppFonts.tajawal(fontSize: AppTextSize.xs, height: 1.4, color: AppColors.textSecondary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
