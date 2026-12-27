part of '../app_widgets.dart';

/// بطاقة الدورة الأفقية (كل الدورات، التصنيفات، المفضلة): لوحة بلون المادة ورمزها بكامل الارتفاع في جهة
/// البداية ([CourseSubjectTile]) — ملصقات الدورات العريضة لا تُقرأ بهذا الحجم، وتظهر كاملة في صفحة الدورة.
/// وفي الجهة الأخرى: التصنيف بلون المادة مع القلب، العنوان، المعهد، ثم موعد البدء والجلسات والسعر.
class CourseListCard extends StatelessWidget {
  const CourseListCard({super.key, required this.course, this.onTap, this.onFavoritePressed});

  final CourseModel course;
  final VoidCallback? onTap;

  /// بديل لتبديل المفضلة الافتراضي (صفحة المفضلة: إزالة مع تلاشٍ وتراجع).
  final Future<void> Function()? onFavoritePressed;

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
                // النصوص وحدها تحدد ارتفاع البطاقة، واللوحة مثبّتة من الأعلى والأسفل فتمتد بطولها.
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(tileWidth + padding, 10, padding, 10),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: minHeight - 20),
                    child: IntrinsicHeight(
                      child: _ListCardContent(course: course, accent: colors.dark),
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: 0,
                  bottom: 0,
                  start: 0,
                  width: tileWidth,
                  child: poster(
                    CourseSubjectTile(subject: subject, category: course.categoryName),
                    course.resolvedImageUrl,
                  ),
                ),
                // القلب هنا لا داخل صف التصنيف: Flutter لا يقبل اللمس خارج حدود الأب، فكان 48 مرسوماً داخل مكان
                // 28×26 يستقبل اللمس — والضغطة على حافته تفتح الدورة. مركزه بمحاذاة سطر التصنيف.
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
  const _ListCardContent({required this.course, required this.accent});

  final CourseModel course;
  final Color accent;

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
            if (institute.isNotEmpty) ...[const SizedBox(height: 4), _ListInstituteRow(course: course)],
          ],
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: SizedBox(
            height: 1,
            width: double.infinity,
            child: ColoredBox(color: Color(0xFFEFEEF7)),
          ),
        ),
        _ListFooter(course: course),
      ],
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
              if (date != null) _ListMeta(icon: Icons.calendar_today_rounded, text: date),
              if (length != null) _ListMeta(icon: Icons.menu_book_rounded, text: length),
              // المستوى أقل ما يفيد: فقط حين لا موعد ولا مدة.
              if (date == null && length == null && hasLevel)
                _ListMeta(icon: Icons.signal_cellular_alt_rounded, text: course.level.trim()),
              if (course.hasRating)
                _ListMeta(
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

class _ListMeta extends StatelessWidget {
  const _ListMeta({required this.icon, required this.text, this.iconColor = CourseListCard.muted});

  final IconData icon;
  final Color iconColor;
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
          style: AppFonts.tajawal(
            fontSize: AppTextSize.xs,
            fontWeight: FontWeight.w700,
            height: 1.3,
            color: CourseListCard.muted,
          ),
        ),
      ),
    ],
  );
}
