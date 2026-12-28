part of '../course_details_view.dart';

/// بطاقة «تفاصيل الدورة»: موعد البدء، والجلسات وطولها، ثم طريقة الدوام والمستوى واللغة، والشهادة والدفعة المقدّمة إن
/// وُجدتا. ما لا نعرفه لا يظهر. عدد الطلاب والمقاعد في بطاقة السعة وحدها.
class _CourseFactsCard extends StatelessWidget {
  const _CourseFactsCard({required this.item});
  final CourseModel item;

  List<_CourseFact> get _facts {
    final start = JsonHelpers.tryParseDateOnly(item.startDate);
    final now = DateTime.now();
    final sessions = item.sessionsCount ?? 0;
    final hours = item.durationHours ?? 0;
    final length = courseSessionLength(hours: hours, sessions: sessions);
    final language = item.language?.trim() ?? '';
    final mode = item.studyType?.trim() ?? '';
    return [
      if (start != null)
        (
          icon: Icons.event_rounded,
          label:
              (item.isSingleDay
                      ? 'course_session_date'
                      : start.isBefore(DateTime(now.year, now.month, now.day))
                      ? 'course_started_short'
                      : 'course_starts_short')
                  .tr,
          value: JsonHelpers.formatFullDate(item.startDate),
        ),
      if (sessions > 0)
        (icon: Icons.event_note_rounded, label: 'course_sessions_label'.tr, value: pluralTr('sessions_unit', sessions)),
      if (length != null)
        (icon: Icons.schedule_rounded, label: 'course_session_length_label'.tr, value: length)
      else if (hours > 0)
        (icon: Icons.schedule_rounded, label: 'course_hours_label'.tr, value: pluralTr('hours_unit', hours)),
      if (mode.isNotEmpty)
        (
          icon: item.isOnline ? Icons.wifi_rounded : Icons.storefront_rounded,
          label: 'course_mode_label'.tr,
          value: mode,
        ),
      if ((item.levelCode ?? '').trim().isNotEmpty)
        (icon: Icons.bar_chart_rounded, label: 'course_level_label'.tr, value: item.level),
      if (language.isNotEmpty)
        (
          icon: Icons.language_rounded,
          label: 'course_language_short'.tr,
          value: courseLanguageLabel(language, locale: Get.locale?.languageCode ?? 'ar'),
        ),
      if (item.certificateAvailable)
        (icon: Icons.verified_rounded, label: 'course_certificate_label'.tr, value: 'course_certificate_yes'.tr),
      if (item.requiresAdvancePayment)
        (icon: Icons.payments_outlined, label: 'course_payment_label'.tr, value: 'course_advance_payment'.tr),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final facts = _facts;
    if (facts.isEmpty) return const SizedBox.shrink();
    // شاشة ضيقة أو خط كبير: خانة في كل سطر بدل كسر الكلمات.
    final columns = MediaQuery.sizeOf(context).width / CourseCardMetrics.textScaleOf(context) >= 320 ? 2 : 1;
    return SoftCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 2),
            child: Text('course_stats_title'.tr, style: AppTypography.sectionTitle()),
          ),
          for (var i = 0; i < facts.length; i += columns) ...[
            const SizedBox(height: 8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (j, fact) in facts.skip(i).take(columns).indexed) ...[
                    if (j > 0) const SizedBox(width: 8),
                    Expanded(child: _CourseFactTile(fact: fact)),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CourseFactTile extends StatelessWidget {
  const _CourseFactTile({required this.fact});
  final _CourseFact fact;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.sm)),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Icon(fact.icon, size: 20, color: AppColors.primaryInk),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fact.label,
                    style: AppFonts.tajawal(fontSize: AppTextSize.xs, height: 1.3, color: AppColors.textSecondary),
                  ),
                  Text(
                    fact.value,
                    style: AppFonts.tajawal(
                      fontSize: AppTextSize.sm,
                      fontWeight: FontWeight.w800,
                      height: 1.4,
                      color: AppColors.textPrimary,
                    ),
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

class _SeatsProgressCard extends StatelessWidget {
  const _SeatsProgressCard({required this.item});
  final CourseModel item;

  @override
  Widget build(BuildContext context) {
    final max = item.maxStudents;
    final current = item.enrolledCountForCapacity;
    if (max == null || max <= 0) return const SizedBox.shrink();

    final progress = (current / max).clamp(0.0, 1.0);
    final remaining = (max - current).clamp(0, max);

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('course_capacity'.tr, style: AppTypography.sectionTitle()),
              const Spacer(),
              Text(
                remaining == 0 ? 'course_full'.tr : pluralTr('seats_available', remaining),
                style: const TextStyle(
                  color: AppColors.primaryInk,
                  fontWeight: FontWeight.w700,
                  fontSize: AppTextSize.xs,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'seats_filled'.trParams({'current': '$current', 'max': '$max'}),
            style: const TextStyle(color: AppColors.textSecondary, fontSize: AppTextSize.sm),
          ),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progress),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (_, value, __) => ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.xs),
              child: LinearProgressIndicator(
                value: value,
                minHeight: 10,
                backgroundColor: AppColors.indicatorFill,
                color: value > 0.85 ? AppColors.warning : AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseHeroImage extends StatelessWidget {
  const _CourseHeroImage({required this.imagePath});
  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    final url = ApiConfig.resolveMediaUrl(imagePath);
    if (url == null) return _fallback();
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : null;
        final h = constraints.maxHeight.isFinite ? constraints.maxHeight : null;
        // الملصق كاملاً (contain) بلا قصّ حوافه، وخلفه نسخة مموّهة منه تملأ الفراغ الجانبي بألوانه.
        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18, tileMode: TileMode.decal),
                child: AppNetworkImage(url: url, width: w, height: h, fit: BoxFit.cover, ignorePointer: true),
              ),
            ),
            AppNetworkImage(
              url: url,
              width: w,
              height: h,
              fit: BoxFit.contain,
              ignorePointer: true,
              errorWidget: _fallback(),
            ),
          ],
        );
      },
    );
  }

  Widget _fallback() {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppGradients.category),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const BrandBannerPattern(),
          Align(
            alignment: Alignment.center,
            child: Icon(Icons.school_rounded, color: Colors.white.withValues(alpha: 0.35), size: 56),
          ),
        ],
      ),
    );
  }
}

/// الورقة البيضاء تحت الغلاف: التصنيف (ومميّزة)، العنوان، المعهد بشعاره وتوثيقه، ثم التاريخ والوقت ونمط
/// الدراسة في صف واحد بفواصل رأسية رفيعة. بلا تقييم هنا (له تبويب التقييمات).
class _CourseHeaderSheet extends StatelessWidget {
  const _CourseHeaderSheet({super.key, required this.item});

  final CourseModel item;

  static const Color _ink = Color(0xFF1A1A2E);
  static const Color _muted = Color(0xFF6B6B80);
  static const Color _lavender = Color(0xFFF1EEFF);
  static const Color _violet = AppColors.primary;

  @override
  Widget build(BuildContext context) {
    final inset = AppLayout.readableInset(context);
    final category = item.categoryName?.trim() ?? '';
    final pills = <Widget>[
      // الضغط على التصنيف يفتح دوراته (كانت شارة التصنيف تحت التبويبات تفعل ذلك).
      if (category.isNotEmpty)
        _SheetPill(
          icon: courseCategoryIcon(category, rounded: true),
          label: category,
          onTap: item.categoryId != null
              ? () => Get.toNamed(AppRoutes.categoryCourses, arguments: {'id': item.categoryId, 'name': category})
              : null,
        ),
      if (item.isFeatured)
        _SheetPill(icon: Icons.star_rounded, label: 'featured_course'.tr, iconColor: AppColors.ratingStar),
    ];
    final meta = _metaItems(item);

    return ColoredBox(
      color: Colors.white,
      child: Padding(
        padding: EdgeInsets.fromLTRB(inset, 2, inset, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (pills.isNotEmpty) ...[Wrap(spacing: 6, runSpacing: 6, children: pills), const SizedBox(height: 10)],
            BidiText(
              item.title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.tajawal(fontSize: AppTextSize.xl, fontWeight: FontWeight.w800, height: 1.3, color: _ink),
            ),
            if (meta.isNotEmpty) ...[const SizedBox(height: 10), _SheetMetaRow(items: meta)],
          ],
        ),
      ),
    );
  }

  static List<(IconData, String)> _metaItems(CourseModel item) {
    // جلسة يوم واحد: «24 كانون الأول» لا «24 كانون الأول – 24 كانون الأول».
    final date = JsonHelpers.formatShortDateRange(item.startDate, item.isSingleDay ? null : item.endDate);
    final time = _sharedTimeRange(item.schedules);
    final mode = item.studyType;
    return [
      if (date != null) (Icons.calendar_today_rounded, date),
      if (time != null) (Icons.schedule_rounded, time),
      if (mode != null && mode.isNotEmpty) (item.isOnline ? Icons.wifi_rounded : Icons.location_on_outlined, mode),
    ];
  }

  /// وقت الجلسات إن كان واحداً في كل الأيام: «2:00 – 4:00 ظهراً». أوقات مختلفة → لا شيء
  /// (وقت أول جلسة وحده كان يُضلّل عن باقي الأيام؛ الجدول الكامل في تبويبه).
  static String? _sharedTimeRange(List<ScheduleModel> schedules) {
    if (schedules.isEmpty) return null;
    final first = schedules.first;
    final same = schedules.every(
      (s) => s.startTime.trim() == first.startTime.trim() && s.endTime.trim() == first.endTime.trim(),
    );
    if (!same) return null;
    final start = _clock(first.startTime);
    if (start == null) return null;
    final end = _clock(first.endTime);
    if (end == null) return '${start.$1} ${start.$2}';
    if (start.$2 == end.$2) return '${start.$1} – ${end.$1} ${end.$2}';
    return '${start.$1} ${start.$2} – ${end.$1} ${end.$2}';
  }

  /// «14:00» ← («2:00», «ظهراً» / «PM»).
  static (String, String)? _clock(String raw) {
    final parts = raw.trim().split(':');
    final h = int.tryParse(parts.first);
    if (h == null || h < 0 || h > 23) return null;
    final m = parts.length > 1 ? parts[1].padLeft(2, '0').substring(0, 2) : '00';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    final period = h < 12 ? 'time_morning'.tr : (h < 15 ? 'time_noon'.tr : 'time_evening'.tr);
    return ('$h12:$m', period);
  }
}

class _SheetPill extends StatelessWidget {
  const _SheetPill({required this.icon, required this.label, this.iconColor, this.onTap});

  final IconData icon;
  final String label;
  final Color? iconColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pill = _pill();
    if (onTap == null) return pill;
    // مساحة لمس 48 حول الكبسولة الصغيرة.
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppCorners.full,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(widthFactor: 1, child: pill),
        ),
      ),
    );
  }

  Widget _pill() {
    return DecoratedBox(
      decoration: BoxDecoration(color: _CourseHeaderSheet._lavender, borderRadius: AppCorners.full),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: iconColor ?? _CourseHeaderSheet._violet),
            const SizedBox(width: 5),
            ClippedText(
              label,
              maxLines: 1,
              style: AppFonts.tajawal(
                fontSize: AppTextSize.xs,
                fontWeight: FontWeight.w700,
                height: 1.3,
                color: _CourseHeaderSheet._violet,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetMetaRow extends StatelessWidget {
  const _SheetMetaRow({required this.items});

  final List<(IconData, String)> items;

  @override
  Widget build(BuildContext context) {
    final style = AppFonts.tajawal(
      fontSize: AppTextSize.xs,
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: _CourseHeaderSheet._muted,
    );
    final children = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      if (i > 0) {
        children.add(
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: SizedBox(height: 14, child: VerticalDivider(width: 1, thickness: 1, color: Color(0xFFE7E6F2))),
          ),
        );
      }
      final (icon, text) = items[i];
      children.add(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: _CourseHeaderSheet._muted),
            const SizedBox(width: 4),
            Text(text, maxLines: 1, style: style),
          ],
        ),
      );
    }
    // Wrap: على الشاشات الضيقة أو الخط الكبير ينزل العنصر الأخير لسطر ثانٍ بدل أن يُقصّ.
    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 6, children: children);
  }
}
