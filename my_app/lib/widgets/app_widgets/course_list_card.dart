part of '../app_widgets.dart';

/// بطاقة الدورة الأفقية (كل الدورات، التصنيفات، المفضلة): لوحة بلون المادة ورمزها بكامل الارتفاع في جهة
/// البداية ([CourseSubjectTile]) — ملصقات الدورات العريضة لا تُقرأ بهذا الحجم، وتظهر كاملة في صفحة الدورة.
/// وفي الجهة الأخرى: التصنيف بلون المادة مع القلب، العنوان، المعهد، ثم موعد البدء والجلسات والسعر.
class CourseListCard extends StatelessWidget {
  const CourseListCard({
    super.key,
    required this.course,
    this.onTap,
    this.onFavoritePressed,
    this.showInstitute = true,
  });

  final CourseModel course;
  final VoidCallback? onTap;

  /// بديل لتبديل المفضلة الافتراضي (صفحة المفضلة: إزالة مع تلاشٍ وتراجع).
  final Future<void> Function()? onFavoritePressed;

  /// false داخل صفحة المعهد: اسمه في رأسها، فلا يتكرر في كل بطاقة.
  final bool showInstitute;

  static const double tileWidth = 80;
  static const double minHeight = 128;
  static const double padding = 12;

  /// موضع مساحة لمس القلب (48×48) من أعلى البطاقة ونهايتها: مركزه في منتصف مكانه بصف التصنيف (28×26).
  static const double heartTop = 0;
  static const double heartEnd = padding + 14 - CourseFavoriteButton.tapTarget / 2;

  static const Color pageBackground = Color(0xFFF6F6FB);
  static const Color border = Color(0xFFE7E6F2);
  static const Color ink = Color(0xFF1A1A2E);
  static const Color muted = Color(0xFF6B6B80);
  static const Color lavender = Color(0xFFF1EEFF);
  static const Color violet = Color(0xFF6C63FF);
  static const Color divider = Color(0xFFEFEEF7);

  static const List<BoxShadow> shadow = [
    BoxShadow(color: Color(0x0A1A1A2E), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0F1A1A2E), blurRadius: 14, offset: Offset(0, 6)),
  ];

  static final BorderRadius _radius = BorderRadius.circular(AppRadius.md);

  @override
  Widget build(BuildContext context) {
    return CoursePosterHero(
      courseId: course.id,
      onTap: onTap,
      crossfade: true,
      builder: (context, onTap, poster) => _build(context, onTap, poster),
    );
  }

  Widget _build(BuildContext context, VoidCallback? onTap, Widget Function(Widget, String?) poster) {
    final subject = courseSubject(course);
    final colors = courseSubjectColors(subject);
    return CourseTileFrame(
      onTap: onTap,
      tile: poster(CourseSubjectTile(subject: subject, category: course.categoryName), course.resolvedImageUrl),
      content: _ListCardContent(course: course, accent: colors.dark, showInstitute: showInstitute),
      // القلب هنا لا داخل صف التصنيف: Flutter لا يقبل اللمس خارج حدود الأب، فكان 48 مرسوماً داخل مكان
      // 28×26 يستقبل اللمس — والضغطة على حافته تفتح الدورة. مركزه بمحاذاة سطر التصنيف.
      corner: PositionedDirectional(
        top: heartTop,
        end: heartEnd,
        child: CourseFavoriteButton(courseId: course.id, diameter: 28, plain: true, onPressed: onFavoritePressed),
      ),
    );
  }
}

/// هيكل البطاقة: لوحة المادة بطول البطاقة في جهة البداية، والمحتوى بجانبها، و[below] تحتهما بفاصل (أزرار الحجز).
/// لبطاقة الدورة وبطاقة الحجز في «دوراتي».
class CourseTileFrame extends StatelessWidget {
  const CourseTileFrame({
    super.key,
    required this.tile,
    required this.content,
    this.onTap,
    this.corner,
    this.below,
    this.minHeight = CourseListCard.minHeight,
  });

  final Widget tile;
  final Widget content;
  final VoidCallback? onTap;

  /// عنصر فوق البطاقة (القلب)، داخل Stack.
  final Widget? corner;
  final Widget? below;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    const divider = SizedBox(
      height: 1,
      width: double.infinity,
      child: ColoredBox(color: CourseListCard.divider),
    );
    final main = Stack(
      children: [
        // النصوص وحدها تحدد ارتفاع البطاقة، واللوحة مثبّتة من الأعلى والأسفل فتمتد بطولها.
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            CourseListCard.tileWidth + CourseListCard.padding,
            10,
            CourseListCard.padding,
            10,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: math.max(0, minHeight - 20)),
            child: IntrinsicHeight(child: content),
          ),
        ),
        PositionedDirectional(top: 0, bottom: 0, start: 0, width: CourseListCard.tileWidth, child: tile),
        ?corner,
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: CourseListCard._radius,
        border: Border.all(color: CourseListCard.border),
        boxShadow: CourseListCard.shadow,
      ),
      child: ClipRRect(
        borderRadius: CourseListCard._radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            splashColor: CourseListCard.violet.withValues(alpha: 0.08),
            highlightColor: CourseListCard.violet.withValues(alpha: 0.04),
            child: below == null ? main : Column(mainAxisSize: MainAxisSize.min, children: [main, divider, below!]),
          ),
        ),
      ),
    );
  }
}

class _ListCardContent extends StatelessWidget {
  const _ListCardContent({required this.course, required this.accent, required this.showInstitute});

  final CourseModel course;
  final Color accent;
  final bool showInstitute;

  @override
  Widget build(BuildContext context) {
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
                    child: ClippedText(
                      eyebrow,
                      maxLines: 1,
                      style: AppFonts.tajawal(
                        fontSize: AppTextSize.xs,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                        color: accent,
                      ),
                    ),
                  ),
                ),
                // مكان القلب فقط؛ القلب نفسه على مستوى البطاقة (انظر [CourseListCard.heartTop]).
                const SizedBox(width: 28, height: 26),
              ],
            ),
            const SizedBox(height: 2),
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
            if (showInstitute && institute.isNotEmpty) ...[
              const SizedBox(height: 4),
              CourseInstituteLine(course: course),
            ],
          ],
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: SizedBox(
            height: 1,
            width: double.infinity,
            child: ColoredBox(color: CourseListCard.divider),
          ),
        ),
        _ListFooter(course: course),
      ],
    );
  }
}

/// شعار المعهد واسمه وعلامة التوثيق في سطر واحد.
class CourseInstituteLine extends StatelessWidget {
  const CourseInstituteLine({super.key, required this.course});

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

/// موعد البدء والجلسات (أو المدة) في جهة البداية، والسعر في جهة النهاية. ما لا يُعرف لا يظهر.
class _ListFooter extends StatelessWidget {
  const _ListFooter({required this.course});

  final CourseModel course;

  static const double _priceMaxWidth = 100;
  static const Color _freeInk = Color(0xFF12804A);

  String? get _date {
    final start = JsonHelpers.tryParseDateOnly(course.startDate);
    if (start == null) return null;
    final now = DateTime.now();
    // سنة أخرى بالأرقام («17/4/2027»): اسم الشهر مع السنة كان يدفع المدة إلى سطر ثانٍ فتكبر البطاقة.
    final day = start.year == now.year
        ? JsonHelpers.formatDayMonth(course.startDate)!
        : '${start.day}/${start.month}/${start.year}';
    return start.isBefore(DateTime(now.year, now.month, now.day)) ? 'card_started'.trParams({'date': day}) : day;
  }

  String? get _length {
    final sessions = course.sessionsCount ?? 0;
    if (sessions > 0) return pluralTr('sessions_unit', sessions);
    final weeks = course.durationWeeks;
    if (weeks != null) return pluralTr('card_weeks', weeks);
    final duration = course.duration;
    return duration.isEmpty || duration == '—' ? null : duration;
  }

  @override
  Widget build(BuildContext context) {
    final date = _date;
    final length = _length;
    final hasLevel = (course.levelCode ?? '').trim().isNotEmpty;
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 7,
            runSpacing: 3,
            children: [
              if (date != null) CourseCardMeta(icon: Icons.calendar_today_rounded, text: date),
              if (length != null) CourseCardMeta(icon: Icons.menu_book_rounded, text: length),
              // المستوى أقل ما يفيد: فقط حين لا موعد ولا مدة.
              if (date == null && length == null && hasLevel)
                CourseCardMeta(icon: Icons.signal_cellular_alt_rounded, text: course.level.trim()),
              if (course.hasRating)
                CourseCardMeta(
                  icon: Icons.star_rounded,
                  iconColor: AppColors.ratingStar,
                  text: course.rating.toStringAsFixed(1),
                ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        // يصغر الخط إن ضاق المكان («Price coming soon» طويلة) بدل أن يزاحم الموعد.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _priceMaxWidth),
          child: FittedBox(fit: BoxFit.scaleDown, child: _price()),
        ),
      ],
    );
  }

  Widget _price() {
    final price = course.price.trim();
    final onRequest = !course.isFree && price.split(RegExp(r'\s+')).first == '—';
    return Text(
      onRequest ? 'price_on_request'.tr : price,
      maxLines: 1,
      style: AppFonts.tajawal(
        fontSize: onRequest ? AppTextSize.xs : AppTextSize.md,
        fontWeight: onRequest ? FontWeight.w700 : FontWeight.w900,
        height: 1.3,
        color: course.isFree
            ? _freeInk
            : onRequest
            ? CourseListCard.muted
            : AppColors.primaryInk,
      ),
    );
  }
}

/// أيقونة صغيرة ونص رمادي في أسفل البطاقة.
class CourseCardMeta extends StatelessWidget {
  const CourseCardMeta({
    super.key,
    required this.icon,
    required this.text,
    this.iconColor = CourseListCard.muted,
    this.textColor = CourseListCard.muted,
  });

  final IconData icon;
  final Color iconColor;
  final Color textColor;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 12, color: iconColor),
      const SizedBox(width: 3),
      Flexible(
        child: ClippedText(
          text,
          maxLines: 1,
          style: AppFonts.tajawal(fontSize: AppTextSize.xs, fontWeight: FontWeight.w700, height: 1.3, color: textColor),
        ),
      ),
    ],
  );
}
