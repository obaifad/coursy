import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/locale/plural.dart';
import '../../../core/models/app_models.dart';
import '../../../core/utils/course_subject.dart';
import '../../../core/utils/instructor_subject.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../widgets/app_widgets.dart';
import '../../../widgets/design_system.dart';

/// رأس صفحة الأستاذ: خلفية بلون مادته ورمزها، وفوقها صورته واسمه ومادته وما نعرفه عنه في شرائح.
///
/// الارتفاع يتبع المحتوى (اسم طويل أو خط كبير)، والخلفية تنزل [overlap] تحت أول بطاقة.
class InstructorHero extends StatelessWidget {
  const InstructorHero({
    super.key,
    required this.instructor,
    required this.coursesCount,
    required this.coursesLoading,
    required this.rating,
    required this.overlap,
  });

  final InstructorModel instructor;
  final int coursesCount;

  /// العدد لم يصل بعد: مكان الشريحة محجوز كي لا يقفز ما تحتها.
  final bool coursesLoading;

  /// متوسط التقييمات، أو null بلا تقييمات.
  final double? rating;
  final double overlap;

  static const double avatarSize = 84;

  /// موضع التمرير الذي يختفي عنده الاسم تحت الشريط، فيظهر فيه.
  static const double nameOffset = 60;

  static Color topColor(CourseSubject subject) => courseSubjectColors(subject).dark;

  /// أسفل الخلفية: أفتح قليلاً، ويبقى النص الأبيض مقروءاً فوقه في كل المواد.
  static Color bottomColor(CourseSubject subject) {
    final colors = courseSubjectColors(subject);
    return Color.lerp(colors.dark, colors.light, 0.15)!;
  }

  /// تعتيم خفيف لا تفتيح: الأبيض فوق الأخضر والفيروزي كان يُضعف قراءة النص.
  static const Color chipColor = Color(0x24000000);

  @override
  Widget build(BuildContext context) {
    final subject = instructor.subject;
    final inset = AppLayout.readableInset(context, min: 20);
    final title = instructor.subjectTitle;
    final chips = _chips();
    return CustomPaint(
      painter: _HeroPainter(top: topColor(subject), bottom: bottomColor(subject), overlap: overlap),
      child: Stack(
        children: [
          PositionedDirectional(
            top: 0,
            bottom: 0,
            end: -30,
            child: ExcludeSemantics(
              child: Opacity(
                opacity: 0.16,
                child: LayoutBuilder(
                  builder: (context, constraints) => Align(
                    widthFactor: 1,
                    child: SizedBox.square(
                      dimension: math.min(constraints.maxHeight, 180),
                      child: FittedBox(child: CourseSubjectSymbol(subject: subject)),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: inset),
                  child: Row(
                    children: [
                      _Avatar(instructor: instructor),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                instructor.name,
                                style: AppFonts.tajawal(
                                  fontSize: AppTextSize.xxl,
                                  fontWeight: FontWeight.w800,
                                  height: 1.3,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            if (title != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                title,
                                style: AppFonts.tajawal(
                                  fontSize: AppTextSize.lg,
                                  fontWeight: FontWeight.w500,
                                  height: 1.35,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (chips.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  // سطر واحد دائماً: شريحة تصل متأخرة (التقييم) لا تُنزل ما تحتها، والزائد يُسحب أفقياً.
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: inset),
                    child: Row(spacing: 8, children: chips),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _chips() {
    final years = instructor.experienceYears;
    final institutes = instructor.institutes.length;
    return [
      if (instructor.isPrivate) _HeroChip(label: 'private_instructor_badge'.tr),
      if (coursesCount > 0)
        _HeroChip(label: pluralTr('instructor_courses_count', coursesCount))
      else if (coursesLoading)
        const _HeroChip(label: null),
      if (institutes > 0) _HeroChip(label: pluralTr('city_institutes_count', institutes)),
      if (years > 0) _HeroChip(label: pluralTr('instructor_experience', years)),
      if (rating != null) _HeroChip(label: rating!.toStringAsFixed(1), icon: Icons.star_rounded),
    ];
  }
}

class _HeroPainter extends CustomPainter {
  const _HeroPainter({required this.top, required this.bottom, required this.overlap});

  final Color top;
  final Color bottom;
  final double overlap;

  @override
  void paint(Canvas canvas, Size size) {
    // بكسل فوق الحد: لا خط رفيع بين الشريط والرأس.
    final rect = Rect.fromLTWH(0, -1, size.width, size.height + overlap + 1);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        rect,
        bottomLeft: const Radius.circular(AppRadius.lg),
        bottomRight: const Radius.circular(AppRadius.lg),
      ),
      Paint()
        ..shader = LinearGradient(
          colors: [top, bottom],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_HeroPainter old) => old.top != top || old.bottom != bottom || old.overlap != overlap;
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.instructor});

  final InstructorModel instructor;

  @override
  Widget build(BuildContext context) {
    final url = instructor.resolvedImageUrl;
    final fallback = InstructorPlaceholder(name: instructor.name);
    return Container(
      width: InstructorHero.avatarSize,
      height: InstructorHero.avatarSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 6))],
      ),
      child: ClipOval(
        child: url != null ? AppNetworkImage(url: url, fit: BoxFit.cover, errorWidget: fallback) : fallback,
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.label, this.icon});

  /// null = لم يصل بعد: شريحة فارغة تحجز المكان.
  final String? label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label ?? '          ',
      style: AppFonts.tajawal(fontSize: AppTextSize.sm, fontWeight: FontWeight.w700, height: 1.4, color: Colors.white),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(color: InstructorHero.chipColor, borderRadius: BorderRadius.circular(AppRadius.full)),
      child: icon == null
          ? text
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: AppColors.ratingStar),
                const SizedBox(width: 4),
                text,
              ],
            ),
    );
  }
}
