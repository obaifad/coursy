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

/// بطاقة معهد في القوائم (تبويب المعاهد، المحافظة، البحث) — بطاقة صفّية مضغوطة ([AppRowCard]):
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
    final count = institute.reviewsCount;
    final rating = institute.rating > 0
        ? AppRowMeta(
            icon: Icons.star_rounded,
            iconColor: AppColors.ratingStar,
            emphasized: true,
            text: count != null && count > 0
                ? '${institute.rating.toStringAsFixed(1)} ($count)'
                : institute.rating.toStringAsFixed(1),
          )
        : AppRowMeta(icon: Icons.star_outline_rounded, text: 'rating_none_short'.tr);

    return AppRowCard(
      onTap: onTap,
      leading: _InstituteRowThumb(institute: institute),
      title: AppRowTitle(institute.name),
      trailing: institute.rating >= 4.5
          ? Tooltip(
              message: 'institute_top_rated_badge'.tr,
              child: Semantics(
                label: 'institute_top_rated_badge'.tr,
                // أخضر: البرتقالي لنجمة التقييم في نفس البطاقة.
                child: const Icon(Icons.verified_user_rounded, size: 20, color: AppColors.success),
              ),
            )
          : null,
      subtitle: city.isEmpty && !institute.isVerified
          ? null
          : Row(
              children: [
                if (city.isNotEmpty)
                  Flexible(
                    child: AppRowMeta(icon: Icons.location_on_outlined, text: city),
                  ),
                if (institute.isVerified) ...[
                  const SizedBox(width: 6),
                  Tooltip(
                    message: 'institute_verified_badge'.tr,
                    child: Semantics(
                      label: 'institute_verified_badge'.tr,
                      child: const Icon(Icons.verified_rounded, size: 16, color: AppColors.info),
                    ),
                  ),
                ],
              ],
            ),
      footer: Row(
        children: [
          Expanded(
            child: AppRowMetaLine(
              items: [
                rating,
                if (showCoursesCount)
                  AppRowMeta(
                    icon: Icons.menu_book_outlined,
                    iconColor: AppColors.primary,
                    text: pluralTr('category_courses_count', institute.coursesCount),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
        ],
      ),
    );
  }
}

/// الشعار (أو صورة الغلاف) بخلفية بيضاء، أو تدرّج الهوية بأيقونة مبنى.
class _InstituteRowThumb extends StatelessWidget {
  const _InstituteRowThumb({required this.institute});

  final InstituteModel institute;

  @override
  Widget build(BuildContext context) {
    final url = institute.resolvedLogoUrl ?? institute.resolvedCoverImageUrl;
    if (url != null) {
      return ColoredBox(
        color: Colors.white,
        child: AppNetworkImage(url: url, fit: BoxFit.cover, ignorePointer: true),
      );
    }
    return const DecoratedBox(
      decoration: BoxDecoration(gradient: AppGradients.category),
      child: Center(child: Icon(Icons.apartment_rounded, color: Colors.white, size: 40)),
    );
  }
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

/// بطاقة مدرّس صفّية ([AppRowCard]): الصورة في جهة البداية، الاسم وشارة «خصوصي»، التخصص،
/// ثم الخبرة والعنوان في جهة البداية وسعر الساعة في جهة النهاية.
class PrivateInstructorListCard extends StatelessWidget {
  const PrivateInstructorListCard({super.key, required this.instructor, this.onTap});

  final InstructorModel instructor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final address = instructor.address?.trim() ?? '';
    final price = instructor.hourlyPrice;
    return AppRowCard(
      onTap: onTap,
      leading: _InstructorRowThumb(imageUrl: instructor.resolvedImageUrl, name: instructor.name),
      title: AppRowTitle(instructor.name),
      trailing: instructor.isPrivate ? const _PrivateBadge() : null,
      subtitle: BidiText(
        instructor.specializationLabel ?? 'instructor_default'.tr,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _TutorText.specialization(AppTextSize.sm),
      ),
      footer: Row(
        children: [
          Expanded(
            flex: 5,
            child: AppRowMetaLine(
              items: [
                if (instructor.experienceYears > 0)
                  AppRowMeta(
                    icon: Icons.workspace_premium_outlined,
                    text: pluralTr('instructor_experience', instructor.experienceYears),
                  ),
                if (address.isNotEmpty) AppRowMeta(icon: Icons.location_on_outlined, text: address),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (price != null)
            Flexible(
              flex: 4,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: _HourlyPrice(price: price),
              ),
            )
          else
            // يتبع اتجاه اللغة تلقائياً (matchTextDirection) — قلبه يدوياً كان يجعله يشير للخلف بالعربية.
            const Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
        ],
      ),
    );
  }
}

class _InstructorRowThumb extends StatelessWidget {
  const _InstructorRowThumb({required this.imageUrl, this.name});

  final String? imageUrl;
  final String? name;

  @override
  Widget build(BuildContext context) {
    final fallback = InstructorPlaceholder(name: name);
    if (imageUrl == null) return fallback;
    return AppNetworkImage(url: imageUrl!, fit: BoxFit.cover, ignorePointer: true, errorWidget: fallback);
  }
}

/// بطاقة مدرّس للقائمة الأفقية في الرئيسية (تجربة بلا رأس ملوّن): بطاقة بيضاء، الصورة الدائرية في أعلاها مع
/// شارة قبعة التخرّج، ثم الاسم والتخصص في المنتصف، كبسولة الخبرة، وزر السعر.
///
/// خفيفة على التمرير: أيقونات ثابتة (const) وظلّان فقط (البطاقة والصورة)، بلا تمويه أو أقنعة.
class PrivateInstructorMiniCard extends StatelessWidget {
  const PrivateInstructorMiniCard({super.key, required this.instructor, this.onTap});

  final InstructorModel instructor;
  final VoidCallback? onTap;

  static const double _cardWidth = 200;
  static const double _avatarSize = 88;

  /// تجربة بلا رأس ملوّن: الصورة على البطاقة البيضاء مباشرة، تحت أعلاها بـ [_avatarTop].
  static const double _avatarTop = 18;
  static const double _badgeRowHeight = 28;
  static const double _buttonHeight = 44;

  /// ارتفاع شريط الرئيسية: الأجزاء الثابتة (الرأس والصورة، الشارات، الزر، المسافات) + سطرا الاسم والتخصص
  /// مع تكبير الخط.
  static double railHeight(BuildContext context) {
    final s = CourseCardMetrics.textScaleOf(context);
    const fixed = _avatarTop + _avatarSize + 10 + 2 + 10 + _badgeRowHeight + 14 + _buttonHeight + 14.0;
    // 1.45 لا 1.3: الأسطر تُقرَّب لأعلى بكسل، والفرق يكبر مع تكبير الخط.
    final text = (AppTextSize.lg + AppTextSize.sm) * 1.45 * s;
    return (fixed + text + 2).ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final experience = instructor.experienceYears > 0
        ? pluralTr('instructor_experience', instructor.experienceYears)
        : null;
    final price = instructor.hourlyPrice;
    return SizedBox(
      width: _cardWidth,
      child: _TutorCardShell(
        onTap: onTap,
        padding: EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: _avatarTop),
              child: Center(
                child: _TutorAvatar(imageUrl: instructor.resolvedImageUrl, size: _avatarSize, name: instructor.name),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BidiText(
                    instructor.name,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.tajawal(
                      fontSize: AppTextSize.lg,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  BidiText(
                    instructor.specializationLabel ?? 'instructor_default'.tr,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.tajawal(
                      fontSize: AppTextSize.sm,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  // كبسولة الخبرة في المنتصف؛ بلا خبرة يبقى مكانها فارغاً فتبقى بطاقات الشريط بارتفاع واحد.
                  SizedBox(
                    height: _badgeRowHeight,
                    child: experience == null
                        ? null
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [Flexible(child: _TutorExperiencePill(label: experience))],
                          ),
                  ),
                  const SizedBox(height: 14),
                  _BookInstructorButton(
                    height: _buttonHeight,
                    label: price == null ? 'book_now'.tr : '${'hourly_rate_label'.tr} $price',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// صورة المدرّس الدائرية: حلقة بلون الهوية حولها إطار أبيض وظل خفيف، وشارة قبعة التخرّج تطفو على حافّتها
/// العليا اليمنى. بلا صورة (أو فشل تحميلها): [InstructorPlaceholder] (الحروف الأولى من الاسم).
class _TutorAvatar extends StatelessWidget {
  const _TutorAvatar({required this.imageUrl, required this.size, this.name});

  final String? imageUrl;
  final double size;
  final String? name;

  static const double _ring = 2.5;
  static const double _white = 3;
  static const double _badgeSize = 28;

  @override
  Widget build(BuildContext context) {
    final fallback = InstructorPlaceholder(name: name);
    final photo = size - (_ring + _white) * 2;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            padding: const EdgeInsets.all(_white),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.45), width: _ring),
              boxShadow: AppShadows.card,
            ),
            child: ClipOval(
              child: imageUrl != null
                  ? AppNetworkImage(
                      url: imageUrl!,
                      width: photo,
                      height: photo,
                      fit: BoxFit.cover,
                      errorWidget: fallback,
                    )
                  : fallback,
            ),
          ),
          const Positioned(top: 0, right: -2, child: _GraduationCapBadge(size: _badgeSize)),
        ],
      ),
    );
  }
}

class _GraduationCapBadge extends StatelessWidget {
  const _GraduationCapBadge({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFE8EEFF),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: const Icon(Icons.school_rounded, size: 16, color: AppColors.primaryInk),
    );
  }
}

/// شارة الخبرة: كبسولة بخلفية ذهبية فاتحة ونص داكن، والوسام بعد النص.
class _TutorExperiencePill extends StatelessWidget {
  const _TutorExperiencePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(color: Color(0xFFFEF0C3), borderRadius: AppCorners.full),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        // يصغر قليلاً حين لا يتّسع («15 years of experience») بدل أن يُقصّ بـ «…».
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                style: AppFonts.tajawal(
                  fontSize: AppTextSize.sm,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textBody,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.workspace_premium_rounded, size: 15, color: AppColors.ratingStar),
            ],
          ),
        ),
      ),
    );
  }
}

/// زر عريض كبسولي بتدرّج الهوية: السعر بالأبيض، وساعة رملية بعده.
class _BookInstructorButton extends StatelessWidget {
  const _BookInstructorButton({required this.label, required this.height});

  final String label;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(gradient: AppGradients.primary, borderRadius: AppCorners.full),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              maxLines: 1,
              style: AppFonts.tajawal(fontSize: AppTextSize.md, fontWeight: FontWeight.w700, color: Colors.white),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.hourglass_bottom_rounded, size: 16, color: Colors.white),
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

abstract final class _TutorText {
  static TextStyle specialization(double size) =>
      AppFonts.tajawal(fontSize: size, fontWeight: FontWeight.w700, height: 1.3, color: AppColors.primaryInk);
}

/// «سعر الساعة» صغير رمادي ثم المبلغ بالبنفسجي العريض.
class _HourlyPrice extends StatelessWidget {
  const _HourlyPrice({required this.price});

  final String price;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'hourly_rate_label'.tr,
            style: AppFonts.tajawal(
              fontSize: AppTextSize.xs,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 6),
          CoursePriceText(price: price, amountSize: AppTextSize.lg, currencySize: AppTextSize.xs),
        ],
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
