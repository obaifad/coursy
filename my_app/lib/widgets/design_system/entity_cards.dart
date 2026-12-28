part of '../design_system.dart';

/// بطاقة معهد في القائمة الأفقية للرئيسية: صورة الغلاف وشريط أبيض، بعرض ثابت.
class InstituteMiniCard extends StatelessWidget {
  const InstituteMiniCard({super.key, required this.institute, this.onTap});

  final InstituteModel institute;
  final VoidCallback? onTap;

  static const double width = 300;

  static double get coverHeight => _InstituteHeroCard.coverHeightFor(width);

  /// ارتفاع القائمة الأفقية (يتبع تكبير الخط).
  static double railHeight(BuildContext context) => _InstituteHeroCard.heightFor(width, context);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: _InstituteHeroCard(institute: institute, onTap: onTap),
    );
  }
}

/// بطاقة معهد في القوائم (تبويب المعاهد، المحافظة، البحث):
/// الشعار في جهة البداية، الاسم وشارة «الأعلى تقييماً»، المدينة وعلامة الاعتماد، ثم التقييم وعدد الدورات.
class InstituteListCard extends StatelessWidget {
  const InstituteListCard({super.key, required this.institute, this.onTap, this.showCoursesCount = true});

  final InstituteModel institute;
  final VoidCallback? onTap;

  /// false حين لا يأتي عدد الدورات من الخادم (معاهد المدرّس): يُخفى بدل «0 دورة».
  final bool showCoursesCount;

  @override
  Widget build(BuildContext context) {
    final city = institute.city.trim();
    final reviews = institute.reviewsCount ?? 0;
    final courses = institute.coursesCount;
    final meta = [
      if (city.isNotEmpty) AppRowMeta(icon: Icons.location_on_outlined, text: city),
      if (showCoursesCount)
        courses > 0
            ? AppRowMeta(
                icon: Icons.menu_book_rounded,
                iconColor: AppColors.primaryInk,
                textColor: AppColors.primaryInk,
                emphasized: true,
                text: pluralTr('category_courses_count', courses),
              )
            : Text(
                'institute_no_courses_now'.tr,
                style: AppFonts.tajawal(
                  fontSize: AppTextSize.sm,
                  fontWeight: FontWeight.w500,
                  height: 1.3,
                  color: AppColors.textSecondary,
                ),
              ),
      // بلا تقييمات: لا يظهر شيء، بدل «بلا تقييم» مكررة في كل بطاقة.
      if (institute.rating > 0)
        AppRowMeta(
          icon: Icons.star_rounded,
          iconColor: AppColors.ratingStar,
          emphasized: true,
          text: reviews > 0 ? '${institute.rating.toStringAsFixed(1)} ($reviews)' : institute.rating.toStringAsFixed(1),
        ),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppCorners.md,
        border: Border.all(color: AppColors.borderNeutral),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: AppCorners.md,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 8, 12),
            child: Row(
              children: [
                _InstituteRowThumb(institute: institute),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: BidiText(
                              institute.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.cardTitle(),
                            ),
                          ),
                          if (institute.isVerified) ...[
                            const SizedBox(width: 5),
                            _badge('institute_verified_badge'.tr, Icons.verified_rounded, AppColors.info),
                          ],
                          if (institute.rating >= 4.5) ...[
                            const SizedBox(width: 5),
                            // أخضر: البرتقالي لنجمة التقييم في نفس البطاقة.
                            _badge('institute_top_rated_badge'.tr, Icons.verified_user_rounded, AppColors.success),
                          ],
                        ],
                      ),
                      if (meta.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Wrap(spacing: 12, runSpacing: 3, crossAxisAlignment: WrapCrossAlignment.center, children: meta),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _badge(String label, IconData icon, Color color) => Tooltip(
    message: label,
    child: Semantics(
      label: label,
      child: Icon(icon, size: 16, color: color),
    ),
  );
}

/// شعار المعهد كاملاً على أبيض (أو صورة غلافه)؛ وبلا صورة أول حروف اسمه.
class _InstituteRowThumb extends StatelessWidget {
  const _InstituteRowThumb({required this.institute});

  final InstituteModel institute;

  static const double _size = 60;

  @override
  Widget build(BuildContext context) {
    final logo = institute.resolvedLogoUrl;
    final url = logo ?? institute.resolvedCoverImageUrl;
    final initials = instituteInitials(institute.name);
    final fallback = ColoredBox(
      color: AppColors.surfaceVariant,
      child: Center(
        child: initials.isEmpty
            ? const Icon(Icons.apartment_rounded, color: AppColors.primaryInk, size: 28)
            : ExcludeSemantics(
                child: Text(
                  initials,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: AppFonts.tajawal(
                    fontSize: AppTextSize.xxl,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    color: AppColors.primaryInk,
                  ),
                ),
              ),
      ),
    );
    return Container(
      width: _size,
      height: _size,
      clipBehavior: Clip.antiAlias,
      foregroundDecoration: BoxDecoration(
        borderRadius: AppCorners.sm,
        border: Border.all(color: AppColors.borderNeutral),
      ),
      decoration: const BoxDecoration(color: Colors.white, borderRadius: AppCorners.sm),
      child: url == null
          ? fallback
          : Padding(
              padding: EdgeInsets.all(logo == null ? 0 : 3),
              child: AppNetworkImage(
                url: url,
                fit: logo == null ? BoxFit.cover : BoxFit.contain,
                ignorePointer: true,
                errorWidget: fallback,
              ),
            ),
    );
  }
}

/// كلمات عامة تُتجاهل قبل أخذ الحروف («معهد اليمان» → «ي»، «Ma'had Al-Ferdaws» → «F»).
const _instituteTitles = {
  'معهد', 'المعهد', 'مركز', 'المركز', 'أكاديمية', 'اكاديمية', 'الأكاديمية', 'مدرسة', //
  'mahad', 'institute', 'center', 'centre', 'academy', 'school', 'the', 'of', 'for', 'and',
};

/// أول حرفين من اسم المعهد بلا الكلمات العامة؛ وإن كان الاسم كله كلمات عامة فمن أولها.
String instituteInitials(String name) {
  final words = name
      .replaceAll(RegExp("['’`]"), '')
      .split(RegExp(r'\s+'))
      .map((w) => w.replaceFirst(RegExp(r'^al-', caseSensitive: false), ''))
      .map((w) => w.replaceAll(RegExp(r'[^\p{L}]', unicode: true), ''))
      .where((w) => w.isNotEmpty)
      .toList();
  final own = words.where((w) => !_instituteTitles.contains(w.toLowerCase())).toList();
  String initial(String word) {
    final stripped = word.length > 3 && word.startsWith('ال') ? word.substring(2) : word;
    return stripped.characters.first.toUpperCase();
  }

  // بين الحرفين فاصل منع الوصل (ZWNJ) كي لا يتّصل الحرفان العربيان.
  return (own.isEmpty ? words : own).take(2).map(initial).join('\u200c');
}

/// صورة الغلاف كاملة (أو خلفية الهوية وعليها الاسم)، فوقها شارة الاعتماد والتقييم إن وُجد،
/// وتحتها شريط أبيض: المدينة وعدد الدورات وزر «عرض الملف». الشعار يتداخل مع حافة الصورة.
/// الاسم لا يُكتب فوق صورة الغلاف: هو مطبوع عليها. الضغط في أي مكان يفتح المعهد.
class _InstituteHeroCard extends StatelessWidget {
  const _InstituteHeroCard({required this.institute, this.onTap});

  final InstituteModel institute;
  final VoidCallback? onTap;

  static const double _radius = AppRadius.md;
  static const double _logoSize = 48;
  static const double _logoOverlap = 16;

  static double coverHeightFor(double width) => (width * 0.6).roundToDouble();

  static double footerHeightFor(BuildContext context) => 24 + 34 * CourseCardMetrics.textScaleOf(context);

  static double heightFor(double width, BuildContext context) => coverHeightFor(width) + footerHeightFor(context);

  @override
  Widget build(BuildContext context) {
    final logo = institute.resolvedLogoUrl;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final coverHeight = coverHeightFor(width);
        return Container(
          height: heightFor(width, context),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(_radius),
            boxShadow: AppShadows.card,
          ),
          child: Material(
            color: Colors.transparent,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius)),
            child: InkWell(
              onTap: onTap,
              child: Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: coverHeight,
                        child: _InstituteHeroCover(institute: institute),
                      ),
                      SizedBox(
                        height: footerHeightFor(context),
                        child: _InstituteHeroFooter(
                          institute: institute,
                          onTap: onTap,
                          startInset: logo == null ? 14 : 12 + _logoSize + 8,
                        ),
                      ),
                    ],
                  ),
                  if (logo != null)
                    PositionedDirectional(
                      top: coverHeight - _logoOverlap,
                      start: 12,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            boxShadow: const [BoxShadow(color: Color(0x24000000), blurRadius: 8, offset: Offset(0, 2))],
                          ),
                          child: _InstituteLogoBox(
                            imageUrl: logo,
                            size: _logoSize,
                            borderRadius: AppRadius.sm,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _InstituteHeroCover extends StatelessWidget {
  const _InstituteHeroCover({required this.institute});

  final InstituteModel institute;

  @override
  Widget build(BuildContext context) {
    final cover = institute.resolvedCoverImageUrl;
    final brand = _InstituteBrandCover(name: institute.name);

    return Stack(
      fit: StackFit.expand,
      children: [
        if (cover != null)
          Semantics(
            label: institute.name,
            child: AppNetworkImage(url: cover, fit: BoxFit.cover, ignorePointer: true, errorWidget: brand),
          )
        else
          brand,
        // تعتيم خفيف وموحّد: يفصل الأغلفة البيضاء عن الشريط الأبيض تحتها.
        if (cover != null) const IgnorePointer(child: ColoredBox(color: Color(0x1F000000))),
        PositionedDirectional(
          top: 12,
          start: 12,
          end: 12,
          child: Row(
            children: [
              if (institute.isVerified)
                Flexible(
                  child: _CoverChip(
                    icon: Icons.verified_rounded,
                    iconColor: const Color(0xFF22B573),
                    label: 'institute_verified_badge'.tr,
                    foreground: const Color(0xFF17694A),
                  ),
                ),
              const Spacer(),
              // بلا تقييم: لا شيء إطلاقاً.
              if (institute.rating > 0)
                _CoverChip(
                  icon: Icons.star_rounded,
                  iconColor: const Color(0xFFFFB932),
                  label: institute.rating.toStringAsFixed(1),
                  foreground: AppColors.textPrimary,
                  iconAtEnd: true,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// معهد بلا صورة غلاف (أو لم تُحمَّل): خلفية الهوية والاسم في وسطها.
class _InstituteBrandCover extends StatelessWidget {
  const _InstituteBrandCover({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.primaryDark, AppColors.primary, AppColors.primaryLight],
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
            ),
          ),
        ),
        const BrandBannerPattern(),
        PositionedDirectional(top: -40, end: -30, child: _GlowCircle(size: 130, alpha: 0.12)),
        PositionedDirectional(bottom: -50, start: 40, child: _GlowCircle(size: 110, alpha: 0.08)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 44, 16, 24),
          child: Center(
            child: BidiText(
              name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.tajawal(
                fontSize: AppTextSize.lg,
                fontWeight: FontWeight.w800,
                height: 1.25,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _InstituteHeroFooter extends StatelessWidget {
  const _InstituteHeroFooter({required this.institute, required this.startInset, this.onTap});

  final InstituteModel institute;
  final double startInset;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final city = institute.city.trim();
    final meta = AppFonts.tajawal(fontSize: AppTextSize.sm, fontWeight: FontWeight.w500, color: AppColors.textBody);
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(startInset, 0, 12, 0),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(
                children: [
                  if (city.isNotEmpty) ...[
                    const Icon(Icons.location_on_rounded, size: 16, color: AppColors.textHint),
                    const SizedBox(width: 3),
                    BidiText(city, maxLines: 1, style: meta.copyWith(color: AppColors.textSecondary)),
                    const SizedBox(width: 10),
                  ],
                  const Icon(Icons.menu_book_rounded, size: 16, color: AppColors.primaryStrong),
                  const SizedBox(width: 4),
                  Text(pluralTr('category_courses_count', institute.coursesCount), style: meta),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 34 * CourseCardMetrics.textScaleOf(context),
            child: FilledButton(
              onPressed: onTap,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryStrong,
                foregroundColor: Colors.white,
                elevation: 0,
                // الثيم يعطي الأزرار عرضاً أدنى لا نهائياً — داخل صف يجب تحديده.
                minimumSize: const Size(0, 0),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: const StadiumBorder(),
                textStyle: AppFonts.tajawal(fontSize: AppTextSize.sm, fontWeight: FontWeight.w700),
              ),
              child: Text('institute_view_profile'.tr, maxLines: 1),
            ),
          ),
        ],
      ),
    );
  }
}

/// شارة بيضاء فوق صورة الغلاف: تُقرأ فوق أي لون.
class _CoverChip extends StatelessWidget {
  const _CoverChip({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.foreground,
    this.iconAtEnd = false,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final Color foreground;
  final bool iconAtEnd;

  @override
  Widget build(BuildContext context) {
    final iconWidget = Icon(icon, size: 15, color: iconColor);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xE6F7F7F7),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: Colors.white),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!iconAtEnd) ...[iconWidget, const SizedBox(width: 5)],
            Flexible(
              child: ClippedText(
                label,
                maxLines: 1,
                style: AppFonts.tajawal(fontSize: AppTextSize.xs, fontWeight: FontWeight.w700, color: foreground),
              ),
            ),
            if (iconAtEnd) ...[const SizedBox(width: 5), iconWidget],
          ],
        ),
      ),
    );
  }
}

class _GlowCircle extends StatelessWidget {
  const _GlowCircle({required this.size, required this.alpha});

  final double size;
  final double alpha;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: alpha),
      ),
    );
  }
}

/// بطاقة مدرّس في القوائم: صورته الدائرية بلون مادته، ثم الاسم و«أستاذ المادة» والخبرة والعنوان كاملين.
/// الخصوصي تحته شريط بسعر الساعة والجلسة؛ ومدرّس المعهد بلا شريط، ومعه عدد دوراته في المعهد.
class PrivateInstructorListCard extends StatelessWidget {
  const PrivateInstructorListCard({
    super.key,
    required this.instructor,
    this.onTap,
    this.coursesCount,
    this.showPrivateBadge = false,
  });

  final InstructorModel instructor;
  final VoidCallback? onTap;

  /// عدد دوراته في المعهد المعروض؛ null أو 0 = لا يظهر.
  final int? coursesCount;

  /// في القوائم المختلطة (البحث) فقط: قائمة كلها خصوصيون لا تحتاج الشارة.
  final bool showPrivateBadge;

  @override
  Widget build(BuildContext context) {
    final color = courseSubjectColors(instructor.subject).dark;
    final address = instructor.address?.trim() ?? '';
    final courses = (coursesCount ?? 0) > 0 ? pluralTr('instructor_courses_count', coursesCount!) : null;
    // شاشة ضيقة أو خط كبير: العدد تحت الاسم، لا بجانبه يضيّق عليه.
    final coursesBeside = MediaQuery.sizeOf(context).width / CourseCardMetrics.textScaleOf(context) >= 330;
    final details = [
      if (courses != null && !coursesBeside) courses,
      if (instructor.experienceYears > 0) pluralTr('instructor_experience', instructor.experienceYears),
      if (address.isNotEmpty) address,
    ].join('  ·  ');
    final hourly = instructor.hourlyPrice;
    final session = instructor.sessionPrice;
    final hasPriceStrip = instructor.isPrivate || hourly != null || session != null;
    final muted = AppFonts.tajawal(
      fontSize: AppTextSize.sm,
      fontWeight: FontWeight.w500,
      height: 1.35,
      color: AppColors.textSecondary,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppCorners.md,
        border: Border.all(color: AppColors.borderNeutral),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: AppCorners.md,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: hasPriceStrip
                    ? const EdgeInsetsDirectional.fromSTEB(14, 14, 10, 14)
                    : const EdgeInsetsDirectional.fromSTEB(12, 11, 8, 11),
                child: Row(
                  children: [
                    _InstructorRowAvatar(instructor: instructor, color: color, size: hasPriceStrip ? 60 : 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BidiText(
                            instructor.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.cardTitle(),
                          ),
                          const SizedBox(height: 2),
                          BidiText(
                            instructor.subjectTitle ?? 'instructor_default'.tr,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppFonts.tajawal(
                              fontSize: AppTextSize.sm,
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                              color: color,
                            ),
                          ),
                          if (details.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            BidiText(details, maxLines: 2, overflow: TextOverflow.ellipsis, style: muted),
                          ],
                        ],
                      ),
                    ),
                    if (showPrivateBadge && instructor.isPrivate) ...[const SizedBox(width: 8), const _PrivateBadge()],
                    if (courses != null && coursesBeside) ...[const SizedBox(width: 8), Text(courses, style: muted)],
                    const SizedBox(width: 2),
                    // يتبع اتجاه اللغة تلقائياً (matchTextDirection) — قلبه يدوياً كان يجعله يشير للخلف بالعربية.
                    const Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
                  ],
                ),
              ),
              if (hasPriceStrip) _InstructorPriceStrip(hourly: hourly, session: session, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

/// صورة المدرّس في القائمة؛ وبلا صورة الحروف الأولى من اسمه بلون مادته.
class _InstructorRowAvatar extends StatelessWidget {
  const _InstructorRowAvatar({required this.instructor, required this.color, required this.size});

  final InstructorModel instructor;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final url = instructor.resolvedImageUrl;
    final fallback = InstructorPlaceholder(name: instructor.name, color: color);
    return SizedBox.square(
      dimension: size,
      child: ClipOval(
        child: url == null
            ? fallback
            : AppNetworkImage(
                url: url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                ignorePointer: true,
                errorWidget: fallback,
              ),
      ),
    );
  }
}

/// «50,000 ل.س / ساعة» و«75,000 ل.س / جلسة» بحجم مقروء؛ وينزل الثاني لسطر جديد حين لا يتسع العرض.
class _InstructorPriceStrip extends StatelessWidget {
  const _InstructorPriceStrip({required this.hourly, required this.session, required this.color});

  final String? hourly;
  final String? session;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final unitStyle = AppFonts.tajawal(
      fontSize: AppTextSize.sm,
      fontWeight: FontWeight.w500,
      color: AppColors.textSecondary,
    );
    Widget price(String value, String unit) => Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: value,
            style: AppFonts.tajawal(fontSize: AppTextSize.md, fontWeight: FontWeight.w800, color: color),
          ),
          TextSpan(text: ' $unit', style: unitStyle),
        ],
      ),
    );
    return ColoredBox(
      color: color.withValues(alpha: 0.07),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 4,
          children: [
            if (hourly != null) price(hourly!, 'price_per_hour'.tr),
            if (session != null) price(session!, 'price_per_session'.tr),
            if (hourly == null && session == null) Text('instructor_price_on_contact'.tr, style: unitStyle),
          ],
        ),
      ),
    );
  }
}

/// بطاقة مدرّس للقائمة الأفقية في الرئيسية: رأس بلون مادته ورمزها (كصفحته وبطاقات الدورات)، الصورة
/// الدائرية على حدّه، ثم الاسم والمادة والخبرة، وسعر الساعة في الأسفل.
class PrivateInstructorMiniCard extends StatelessWidget {
  const PrivateInstructorMiniCard({super.key, required this.instructor, this.onTap});

  final InstructorModel instructor;
  final VoidCallback? onTap;

  static const double _bandHeight = 78;
  static const double _avatarTop = 40;
  static const double _avatarSize = 74;
  static const double _priceHeight = 38;

  /// بطاقتان كاملتان على عرض 360؛ وتتّسع قليلاً مع تكبير الخط.
  static double widthFor(BuildContext context) => 158 * CourseCardMetrics.textScaleOf(context).clamp(1.0, 1.2);

  /// ارتفاع شريط الرئيسية: الأجزاء الثابتة (الرأس والصورة، السعر، المسافات) مع تكبير الخط.
  static double railHeight(BuildContext context) {
    const fixed = _avatarTop + _avatarSize + 8 + 2 + 4 + 10 + _priceHeight + 12.0;
    // 1.45 لا 1.3: الأسطر تُقرَّب لأعلى بكسل، والفرق يكبر مع تكبير الخط.
    final text = AppTextSize.lg * 1.45 * CourseCardMetrics.textScaleOf(context) + _lineHeight(context) * 2;
    return (fixed + text + 2).ceilToDouble();
  }

  static double _lineHeight(BuildContext context) =>
      (AppTextSize.sm * 1.45 * CourseCardMetrics.textScaleOf(context)).ceilToDouble();

  @override
  Widget build(BuildContext context) {
    final subject = instructor.subject;
    final color = courseSubjectColors(subject).dark;
    final years = instructor.experienceYears;
    Widget line(String text, TextStyle style) =>
        BidiText(text, maxLines: 1, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: style);
    return SizedBox(
      width: widthFor(context),
      child: _TutorCardShell(
        onTap: onTap,
        padding: EdgeInsets.zero,
        child: Stack(
          children: [
            PositionedDirectional(top: 0, start: 0, end: 0, height: _bandHeight, child: _TutorSubjectBand(subject)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, _avatarTop, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: _TutorAvatar(
                      imageUrl: instructor.resolvedImageUrl,
                      size: _avatarSize,
                      name: instructor.name,
                    ),
                  ),
                  const SizedBox(height: 8),
                  line(
                    instructor.name,
                    AppFonts.tajawal(
                      fontSize: AppTextSize.lg,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  line(
                    instructor.subjectTitle ?? 'instructor_default'.tr,
                    AppFonts.tajawal(fontSize: AppTextSize.sm, fontWeight: FontWeight.w700, color: color),
                  ),
                  const SizedBox(height: 4),
                  // بلا خبرة يبقى مكانها فارغاً فتبقى بطاقات الشريط بارتفاع واحد.
                  SizedBox(
                    height: _lineHeight(context),
                    child: years > 0
                        ? line(
                            pluralTr('instructor_experience', years),
                            AppFonts.tajawal(
                              fontSize: AppTextSize.sm,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondary,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(height: 10),
                  _TutorPriceBox(price: instructor.hourlyPrice, color: color, height: _priceHeight),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// رأس البطاقة: تدرّج لون المادة ورمزها باهتاً في طرفه.
class _TutorSubjectBand extends StatelessWidget {
  const _TutorSubjectBand(this.subject);

  final CourseSubject subject;

  @override
  Widget build(BuildContext context) {
    final colors = courseSubjectColors(subject);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [colors.light, colors.dark],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: ClipRect(
          child: Stack(
            children: [
              PositionedDirectional(
                top: -6,
                end: -16,
                child: Opacity(
                  opacity: 0.22,
                  child: SizedBox.square(
                    dimension: 88,
                    child: FittedBox(child: CourseSubjectSymbol(subject: subject)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// صورة المدرّس الدائرية بإطار أبيض. بلا صورة (أو فشل تحميلها): [InstructorPlaceholder] (الحروف الأولى من الاسم).
class _TutorAvatar extends StatelessWidget {
  const _TutorAvatar({required this.imageUrl, required this.size, this.name});

  final String? imageUrl;
  final double size;
  final String? name;

  static const double _border = 3;

  @override
  Widget build(BuildContext context) {
    final fallback = InstructorPlaceholder(name: name);
    final photo = size - _border * 2;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: Colors.white, width: _border),
      ),
      child: ClipOval(
        child: imageUrl != null
            ? AppNetworkImage(url: imageUrl!, width: photo, height: photo, fit: BoxFit.cover, errorWidget: fallback)
            : fallback,
      ),
    );
  }
}

/// «50,000 ل.س / ساعة» على خلفية فاتحة من لون المادة؛ وبلا سعر «عرض الصفحة» (الضغط يفتح صفحته لا الحجز).
class _TutorPriceBox extends StatelessWidget {
  const _TutorPriceBox({required this.price, required this.color, required this.height});

  final String? price;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final strong = AppFonts.tajawal(fontSize: AppTextSize.md, fontWeight: FontWeight.w800, color: color);
    return Container(
      height: height,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: price == null
            ? Text('instructor_open_page'.tr, maxLines: 1, style: strong)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(price!, maxLines: 1, style: strong),
                  const SizedBox(width: 4),
                  Text(
                    'price_per_hour'.tr,
                    maxLines: 1,
                    style: AppFonts.tajawal(
                      fontSize: AppTextSize.xs,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// غلاف بطاقة المدرّس: أبيض، زوايا 16، ظل ناعم، وتموّج الضغط داخل الحواف.
class _TutorCardShell extends StatelessWidget {
  const _TutorCardShell({required this.child, required this.padding, this.onTap});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.md);
    return DecoratedBox(
      decoration: BoxDecoration(color: AppColors.card, borderRadius: radius, boxShadow: AppShadows.card),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class _PrivateBadge extends StatelessWidget {
  const _PrivateBadge();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(AppRadius.xs)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          'private_instructor_badge'.tr,
          style: AppFonts.tajawal(fontSize: AppTextSize.xs, fontWeight: FontWeight.w700, color: AppColors.primaryInk),
        ),
      ),
    );
  }
}

class _InstituteLogoBox extends StatelessWidget {
  const _InstituteLogoBox({required this.imageUrl, required this.size, this.borderRadius = AppRadius.md, this.border});

  final String? imageUrl;
  final double size;
  final double borderRadius;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    final iconSize = size * 0.45;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: imageUrl == null ? AppGradients.category : null,
        color: imageUrl != null ? Colors.white : null,
        border: border,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: imageUrl != null
            ? AppNetworkImage(url: imageUrl!, width: size, height: size, fit: BoxFit.cover)
            : Icon(Icons.apartment_rounded, color: Colors.white, size: iconSize),
      ),
    );
  }
}

/// صف قائمة للملف الشخصي
class ProfileMenuTile extends StatelessWidget {
  const ProfileMenuTile({
    super.key,
    required this.title,
    required this.icon,
    this.onTap,
    this.trailing,
    this.destructive = false,
  });

  final String title;
  final IconData icon;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// إجراء خطِر (تسجيل الخروج): أحمر ليتميّز عن باقي العناصر.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          shape: SoftCard.shape,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: destructive ? AppColors.dangerSoft : AppColors.indicatorFill,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(icon, color: destructive ? AppColors.danger : AppColors.primary, size: 22),
          ),
          title: Text(
            title,
            style: TextStyle(fontWeight: FontWeight.w700, color: destructive ? AppColors.danger : null),
          ),
          trailing: trailing ?? const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
          onTap: onTap,
        ),
      ),
    );
  }
}

/// إشعار داخل بطاقة
class NotificationCard extends StatelessWidget {
  const NotificationCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.unread = true,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.indicatorFill,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(icon, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: AppTextSize.sm),
                ),
              ],
            ),
          ),
          if (unread)
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(top: 4),
              decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
            ),
        ],
      ),
    );
  }
}
