part of '../app_widgets.dart';

/// بطاقة الدورة الأفقية لصفحة «كل الدورات»: بيضاء بحافة رفيعة وظل خفيف، الصورة مربعة واضحة في جهة
/// البداية (يمين بالعربية) بلا أي طبقة فوقها، وفي الجهة الأخرى: كبسولة التصنيف والمستوى مع القلب، العنوان
/// (سطران)، المعهد بشعاره وشارة التوثيق، ثم المدة والتقييم وكبسولة السعر. أيقونة كتاب باهتة جداً في الزاوية.
class CourseListCard extends StatelessWidget {
  const CourseListCard({super.key, required this.course, this.onTap, this.onFavoritePressed});

  final CourseModel course;
  final VoidCallback? onTap;

  /// بديل لتبديل المفضلة الافتراضي (صفحة المفضلة: إزالة مع تلاشٍ وتراجع).
  final Future<void> Function()? onFavoritePressed;

  static const double thumbSize = 104;
  static const double padding = 12;

  /// موضع مساحة لمس القلب (48×48) من أعلى البطاقة ونهايتها: مركزه في منتصف مكانه بصف التصنيف (28×26).
  static const double heartTop = padding + 13 - CourseFavoriteButton.tapTarget / 2;
  static const double heartEnd = padding + 14 - CourseFavoriteButton.tapTarget / 2;

  static const Color pageBackground = Color(0xFFF6F6FB);
  static const Color border = Color(0xFFE7E6F2);
  static const Color ink = Color(0xFF1A1A2E);
  static const Color muted = Color(0xFF6B6B80);
  static const Color lavender = Color(0xFFF1EEFF);
  static const Color violet = Color(0xFF6C63FF);

  static const List<BoxShadow> shadow = [
    BoxShadow(color: Color(0x0A1A1A2E), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0F1A1A2E), blurRadius: 14, offset: Offset(0, 6)),
  ];

  static final BorderRadius _radius = BorderRadius.circular(AppRadius.md);
  static final BorderRadius _thumbRadius = BorderRadius.circular(AppRadius.sm);

  @override
  Widget build(BuildContext context) {
    return CoursePosterHero(
      courseId: course.id,
      onTap: onTap,
      builder: (context, onTap, poster) => _build(context, onTap, poster),
    );
  }

  Widget _build(BuildContext context, VoidCallback? onTap, Widget Function(Widget, String?) poster) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: _radius,
        border: Border.all(color: border),
        boxShadow: shadow,
      ),
      child: ClipRRect(
        borderRadius: _radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            splashColor: violet.withValues(alpha: 0.08),
            highlightColor: violet.withValues(alpha: 0.04),
            child: Stack(
              children: [
                // لمسة تعليمية باهتة في زاوية النهاية السفلية، خلف المحتوى.
                const PositionedDirectional(
                  end: -8,
                  bottom: -12,
                  child: IgnorePointer(
                    child: ExcludeSemantics(child: Icon(Icons.menu_book_rounded, size: 70, color: Color(0x0F6C63FF))),
                  ),
                ),
                // النصوص وحدها تحدد ارتفاع البطاقة (لا أقل من [thumbSize])، والصورة مثبّتة من الأعلى والأسفل فتمتد
                // بطول عمود النصوص تماماً. لا تدخل في IntrinsicHeight — صورة الشبكة فيها LayoutBuilder وFlutter يرفض
                // قياسها مسبقاً؛ IntrinsicHeight حول النصوص فقط (كي ينزل صف المدة والسعر إلى أسفل العمود).
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(padding + thumbSize + 12, padding, padding, padding),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: thumbSize),
                    child: IntrinsicHeight(child: _ListCardContent(course: course)),
                  ),
                ),
                PositionedDirectional(
                  top: padding,
                  bottom: padding,
                  start: padding,
                  width: thumbSize,
                  child: poster(
                    _CourseCardImage(course: course, borderRadius: _thumbRadius, fallbackSize: 28),
                    course.resolvedImageUrl,
                  ),
                ),
                // القلب هنا لا داخل صف التصنيف: Flutter لا يقبل اللمس خارج حدود الأب، فكان 48 مرسوماً داخل مكان
                // 28×26 يستقبل اللمس — والضغطة على حافته تفتح الدورة. مركزه في مكانه السابق تماماً.
                PositionedDirectional(
                  top: heartTop,
                  end: heartEnd,
                  child: CourseFavoriteButton(
                    courseId: course.id,
                    diameter: 28,
                    plain: true,
                    onPressed: onFavoritePressed,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ListCardContent extends StatelessWidget {
  const _ListCardContent({required this.course});

  final CourseModel course;

  @override
  Widget build(BuildContext context) {
    // التصنيف وحده في الكبسولة (المستوى في صف المدة): لا قصّ في منتصف كلمة مثل «High school diploma · Be…».
    final eyebrow = course.categoryName?.trim() ?? '';
    final institute = course.institute.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: eyebrow.isEmpty ? const SizedBox.shrink() : _ListPill(text: eyebrow),
                  ),
                ),
                // مكان القلب فقط؛ القلب نفسه على مستوى البطاقة (انظر [CourseListCard.heartTop]).
                const SizedBox(width: 28, height: 26),
              ],
            ),
            const SizedBox(height: 6),
            BidiText(
              course.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.tajawal(
                fontSize: AppTextSize.md,
                fontWeight: FontWeight.w800,
                height: 1.35,
                color: CourseListCard.ink,
              ),
            ),
            if (institute.isNotEmpty) ...[const SizedBox(height: 4), _ListInstituteRow(course: course)],
          ],
        ),
        const SizedBox(height: 8),
        _ListFooter(course: course),
      ],
    );
  }
}

class _ListPill extends StatelessWidget {
  const _ListPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: CourseListCard.lavender, borderRadius: AppCorners.full),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppFonts.tajawal(
            fontSize: AppTextSize.xs,
            fontWeight: FontWeight.w700,
            height: 1.3,
            color: CourseListCard.violet,
          ),
        ),
      ),
    );
  }
}

class _ListInstituteRow extends StatelessWidget {
  const _ListInstituteRow({required this.course});

  final CourseModel course;

  static const double _logo = 18;

  @override
  Widget build(BuildContext context) {
    final url = course.resolvedInstituteLogoUrl;
    final fallback = DecoratedBox(
      decoration: const BoxDecoration(color: CourseListCard.lavender, shape: BoxShape.circle),
      child: const Center(child: Icon(Icons.account_balance_rounded, size: 11, color: CourseListCard.violet)),
    );
    return Row(
      children: [
        SizedBox.square(
          dimension: _logo,
          child: url == null
              ? fallback
              : ClipOval(
                  child: AppNetworkImage(url: url, width: _logo, height: _logo, fit: BoxFit.cover, ignorePointer: true),
                ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: BidiText(
            course.institute.trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppFonts.tajawal(
              fontSize: AppTextSize.xs,
              fontWeight: FontWeight.w600,
              height: 1.3,
              color: CourseListCard.muted,
            ),
          ),
        ),
        if (course.instituteVerified) ...[
          const SizedBox(width: 4),
          Icon(Icons.verified_rounded, size: 14, color: CourseListCard.violet, semanticLabel: 'verified_badge'.tr),
        ],
      ],
    );
  }
}

/// «📅 26 أسبوعاً · مبتدئ  ★ 4.5» في جهة البداية، وكبسولة السعر في جهة النهاية. بلا تقييم: لا شيء عنه
/// (كانت «· بلا تقييم» تزاحم كبسولة السعر).
class _ListFooter extends StatelessWidget {
  const _ListFooter({required this.course});

  final CourseModel course;

  @override
  Widget build(BuildContext context) {
    final weeks = course.durationWeeks;
    final duration = weeks != null ? pluralTr('card_weeks', weeks) : (course.duration == '—' ? '' : course.duration);
    final level = (course.levelCode ?? '').trim().isEmpty ? '' : course.level.trim();
    final meta = [duration, level].where((p) => p.isNotEmpty).join(' · ');
    final style = AppFonts.tajawal(
      fontSize: AppTextSize.xs,
      fontWeight: FontWeight.w600,
      height: 1.2,
      color: CourseListCard.muted,
    );
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              if (meta.isNotEmpty) ...[
                const Icon(Icons.calendar_today_rounded, size: 13, color: CourseListCard.muted),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
                ),
              ],
              if (course.hasRating) ...[
                if (meta.isNotEmpty) const SizedBox(width: 8),
                const Icon(Icons.star_rounded, size: 13, color: AppColors.ratingStar),
                const SizedBox(width: 2),
                Text(course.rating.toStringAsFixed(1), textDirection: TextDirection.ltr, style: style),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        // يصغر الخط إن ضاق المكان («Price coming soon» طويلة) بدل أن يزاحم المدة.
        Flexible(child: _ListPricePill(course: course)),
      ],
    );
  }
}

class _ListPricePill extends StatelessWidget {
  const _ListPricePill({required this.course});

  final CourseModel course;

  static const Color _slate = Color(0xFFEDEEF4);
  static const Color _freeBg = Color(0xFFE8F8F0);
  static const Color _freeInk = Color(0xFF12804A);

  @override
  Widget build(BuildContext context) {
    final parts = course.price.trim().split(RegExp(r'\s+'));
    final amount = parts.first;
    final onRequest = !course.isFree && amount == '—';
    final (Color bg, Color fg, String text) = course.isFree
        ? (_freeBg, _freeInk, course.price)
        : onRequest
        ? (_slate, CourseListCard.ink, 'price_on_request'.tr)
        : (CourseListCard.lavender, CourseListCard.ink, course.price.trim());
    return DecoratedBox(
      decoration: BoxDecoration(color: bg, borderRadius: AppCorners.full),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            maxLines: 1,
            style: AppFonts.tajawal(fontSize: AppTextSize.xs, fontWeight: FontWeight.w800, height: 1.3, color: fg),
          ),
        ),
      ),
    );
  }
}
