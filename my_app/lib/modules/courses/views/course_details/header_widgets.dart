part of '../course_details_view.dart';

class _AttributeBadges extends StatelessWidget {
  const _AttributeBadges({required this.item});
  final CourseModel item;

  @override
  Widget build(BuildContext context) {
    final badges = <Widget>[
      // التصنيف يظهر فوق العنوان في الرأس — لا يتكرر هنا.
      if (item.language != null && item.language!.isNotEmpty)
        _DetailBadge(
          icon: Icons.language_rounded,
          label: courseLanguageLabel(item.language!, locale: Get.locale?.languageCode ?? 'ar'),
        ),
      if (item.requiresAdvancePayment) _DetailBadge(icon: Icons.payments_outlined, label: 'course_advance_payment'.tr),
    ];

    if (badges.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(spacing: 8, runSpacing: 8, children: badges),
    );
  }
}

class _DetailBadge extends StatelessWidget {
  const _DetailBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: AppColors.indicatorFill, borderRadius: BorderRadius.circular(AppRadius.sm)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(fontSize: AppTextSize.xs, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }
}

/// بطاقة «معلومات سريعة»: ثلاثة عناصر فقط — المستوى، النمط (حضوري/عن بُعد/هجين)، الشهادة. عدد الطلاب
/// والمقاعد في بطاقة السعة وحدها، فلا يتكرر في الغلاف ولا هنا.
class _QuickStatsGrid extends StatelessWidget {
  const _QuickStatsGrid({required this.item});
  final CourseModel item;

  @override
  Widget build(BuildContext context) {
    final stats = <_StatItem>[
      _StatItem(Icons.bar_chart_rounded, item.level),
      if (item.studyType != null && item.studyType!.isNotEmpty) _StatItem(Icons.laptop_mac_rounded, item.studyType!),
      _StatItem(
        item.certificateAvailable ? Icons.verified_rounded : Icons.cancel_outlined,
        item.certificateAvailable ? 'course_certificate_yes'.tr : 'course_certificate_no'.tr,
        highlighted: item.certificateAvailable,
      ),
    ];

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('course_stats_title'.tr, style: AppTypography.sectionTitle()),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero, // الافتراضي يضيف حشوة شريط الحالة العلوية فيظهر فراغ كبير تحت العنوان
            physics: const NeverScrollableScrollPhysics(),
            itemCount: stats.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              // كل العناصر في صف واحد (٢ أو ٣).
              crossAxisCount: stats.length,
              crossAxisSpacing: 6,
              // أطول عند تكبير الخط: نص طويل يحتاج سطرين.
              mainAxisExtent: 48 * CourseCardMetrics.textScaleOf(context),
            ),
            itemBuilder: (_, i) => _StatTile(stat: stats[i]),
          ),
        ],
      ),
    );
  }
}

class _StatItem {
  const _StatItem(this.icon, this.label, {this.highlighted = false});
  final IconData icon;
  final String label;
  final bool highlighted;
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.stat});
  final _StatItem stat;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: AlignmentDirectional.centerStart,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: stat.highlighted ? AppColors.primary.withValues(alpha: 0.1) : AppColors.indicatorFill,
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Row(
        children: [
          Icon(stat.icon, size: 15, color: stat.highlighted ? AppColors.primary : AppColors.textSecondary),
          const SizedBox(width: 6),
          Expanded(child: LayoutBuilder(builder: (context, constraints) => _label(context, constraints.maxWidth))),
        ],
      ),
    );
  }

  static const _style = TextStyle(fontWeight: FontWeight.w700, fontSize: AppTextSize.xs, height: 1.15);

  /// سطران عادةً؛ لكن كلمة واحدة أعرض من الخلية («Intermediate» على هاتف 360) كانت تُقسم من منتصفها
  /// («Intermedi / ate») — فتُصغَّر حتى تتسع كاملة بدل ذلك.
  Widget _label(BuildContext context, double width) {
    final style = DefaultTextStyle.of(context).style.merge(_style);
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    var widest = 0.0;
    for (final word in stat.label.split(RegExp(r'\s+'))) {
      painter
        ..text = TextSpan(text: word, style: style)
        ..layout();
      if (painter.width > widest) widest = painter.width;
    }
    painter.dispose();
    if (widest <= width) {
      return Text(stat.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: _style);
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(stat.label, maxLines: 1, style: _style),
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

class _CourseDateTimeline extends StatelessWidget {
  const _CourseDateTimeline({required this.item});
  final CourseModel item;

  @override
  Widget build(BuildContext context) {
    final steps = <_TimelineStep>[
      if (item.registrationDeadline != null)
        _TimelineStep(
          icon: Icons.hourglass_bottom_rounded,
          title: 'course_registration_deadline'.tr,
          date: JsonHelpers.formatDisplayDate(item.registrationDeadline),
        ),
      if (item.startDate != null)
        _TimelineStep(
          icon: Icons.play_circle_outline_rounded,
          title: 'course_start_date'.tr,
          date: JsonHelpers.formatDisplayDate(item.startDate),
        ),
      if (item.endDate != null)
        _TimelineStep(
          icon: Icons.flag_rounded,
          title: 'course_end_date'.tr,
          date: JsonHelpers.formatDisplayDate(item.endDate),
        ),
    ];

    // المدة وعدد الجلسات بجانب التواريخ (كانا في بطاقة المعلومات السريعة).
    final totals = <_StatItem>[
      if (item.durationHours != null && item.durationHours! > 0)
        _StatItem(Icons.schedule_rounded, pluralTr('hours_unit', item.durationHours!)),
      if (item.sessionsCount != null && item.sessionsCount! > 0)
        _StatItem(Icons.event_note_rounded, pluralTr('sessions_unit', item.sessionsCount!)),
    ];

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('course_dates_title'.tr, style: AppTypography.sectionTitle()),
          const SizedBox(height: 16),
          ...List.generate(steps.length, (i) {
            final step = steps[i];
            final isLast = i == steps.length - 1;
            return _TimelineRow(step: step, showLine: !isLast);
          }),
          if (totals.isNotEmpty) ...[
            if (steps.isNotEmpty) ...[
              const SizedBox(height: 14),
              Divider(height: 1, color: AppColors.primary.withValues(alpha: 0.12)),
              const SizedBox(height: 14),
            ],
            Wrap(spacing: 8, runSpacing: 8, children: [for (final t in totals) _DurationChip(stat: t)]),
          ],
        ],
      ),
    );
  }
}

class _DurationChip extends StatelessWidget {
  const _DurationChip({required this.stat});
  final _StatItem stat;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: AppColors.indicatorFill, borderRadius: BorderRadius.circular(AppRadius.sm)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(stat.icon, size: 16, color: AppColors.primary),
            const SizedBox(width: 6),
            Text(
              stat.label,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppTextSize.sm),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineStep {
  const _TimelineStep({required this.icon, required this.title, required this.date});
  final IconData icon;
  final String title;
  final String date;
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.step, required this.showLine});
  final _TimelineStep step;
  final bool showLine;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: Icon(step.icon, size: 18, color: AppColors.primary),
              ),
              if (showLine)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: AppColors.primary.withValues(alpha: 0.2),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: showLine ? 20 : 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.title,
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: AppTextSize.xs),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    step.date,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppTextSize.lg),
                  ),
                ],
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

bool _hasTimelineDates(CourseModel item) {
  return item.registrationDeadline != null ||
      item.startDate != null ||
      item.endDate != null ||
      (item.durationHours ?? 0) > 0 ||
      (item.sessionsCount ?? 0) > 0;
}

/// زر الرجوع فوق الغلاف: دائرة بيضاء بظل خفيف، مثل زر المفضلة المقابل له.
class _HeroBackButton extends StatelessWidget {
  const _HeroBackButton();

  @override
  Widget build(BuildContext context) {
    final label = MaterialLocalizations.of(context).backButtonTooltip;
    return Center(
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).maybePop(),
            child: SizedBox.square(
              dimension: 48,
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.92),
                    boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 3))],
                  ),
                  child: const SizedBox.square(
                    dimension: 38,
                    // arrow_back ينعكس مع اتجاه اللغة: → بالعربية.
                    child: Icon(Icons.arrow_back_rounded, size: 20, color: AppColors.textPrimary),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// الورقة البيضاء تحت الغلاف: التصنيف (ومميّزة)، العنوان، المعهد بشعاره وتوثيقه، ثم التاريخ والوقت ونمط
/// الدراسة في صف واحد بفواصل رأسية رفيعة. بلا تقييم هنا (له تبويب التقييمات).
class _CourseHeaderSheet extends StatelessWidget {
  const _CourseHeaderSheet({required this.item});

  final CourseModel item;

  static const Color _ink = Color(0xFF1A1A2E);
  static const Color _muted = Color(0xFF6B6B80);
  static const Color _lavender = Color(0xFFF1EEFF);
  static const Color _violet = Color(0xFF6C63FF);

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
            if (item.institute.trim().isNotEmpty) ...[const SizedBox(height: 2), _SheetInstituteRow(item: item)],
            if (meta.isNotEmpty) ...[const SizedBox(height: 10), _SheetMetaRow(items: meta)],
          ],
        ),
      ),
    );
  }

  static List<(IconData, String)> _metaItems(CourseModel item) {
    final start = item.startDayMonth;
    final end = JsonHelpers.formatDayMonth(item.endDate);
    final date = switch ((start, end)) {
      (final String s, final String e) => '$s – $e',
      (final String s, null) => s,
      (null, final String e) => e,
      _ => null,
    };
    final time = item.schedules.isEmpty ? null : _friendlyTime(item.schedules.first.startTime);
    final mode = item.studyType;
    return [
      if (date != null) (Icons.calendar_today_rounded, date),
      if (time != null) (Icons.schedule_rounded, time),
      if (mode != null && mode.isNotEmpty) (item.isOnline ? Icons.wifi_rounded : Icons.location_on_outlined, mode),
    ];
  }

  /// «14:00» ← «2:00 ظهراً» / «2:00 PM».
  static String? _friendlyTime(String raw) {
    final parts = raw.split(':');
    final h = int.tryParse(parts.first);
    if (h == null || h < 0 || h > 23) return raw.isEmpty ? null : raw;
    final m = parts.length > 1 ? parts[1].padLeft(2, '0').substring(0, 2) : '00';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    final period = h < 12 ? 'time_morning'.tr : (h < 15 ? 'time_noon'.tr : 'time_evening'.tr);
    return '$h12:$m $period';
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
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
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

class _SheetInstituteRow extends StatelessWidget {
  const _SheetInstituteRow({required this.item});

  final CourseModel item;

  static const double _logo = 22;

  @override
  Widget build(BuildContext context) {
    final url = item.resolvedInstituteLogoUrl;
    final onTap = item.instituteId != null
        ? () => Get.toNamed(AppRoutes.instituteDetails, arguments: item.instituteId)
        : null;
    // 48 على الأقل: مساحة لمس كاملة لفتح صفحة المعهد.
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          SizedBox.square(
            dimension: _logo,
            child: url == null
                ? const DecoratedBox(
                    decoration: BoxDecoration(color: _CourseHeaderSheet._lavender, shape: BoxShape.circle),
                    child: Center(
                      child: Icon(Icons.account_balance_rounded, size: 13, color: _CourseHeaderSheet._violet),
                    ),
                  )
                : ClipOval(
                    child: AppNetworkImage(
                      url: url,
                      width: _logo,
                      height: _logo,
                      fit: BoxFit.cover,
                      ignorePointer: true,
                    ),
                  ),
          ),
          const SizedBox(width: 8),
          Flexible(
            // سطران: أسماء المعاهد الطويلة («Arc - Al Nahda Academy») تظهر كاملة بدل «...» مبكرة.
            child: BidiText(
              item.institute.trim(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.tajawal(
                fontSize: AppTextSize.sm,
                fontWeight: FontWeight.w600,
                height: 1.3,
                color: _CourseHeaderSheet._muted,
              ),
            ),
          ),
          if (item.instituteVerified) ...[
            const SizedBox(width: 5),
            Icon(
              Icons.verified_rounded,
              size: 16,
              color: _CourseHeaderSheet._violet,
              semanticLabel: 'verified_badge'.tr,
            ),
          ],
          if (onTap != null) ...[
            const Spacer(),
            // chevron_left ينعكس: ‹ بالعربية (نحو داخل الصفحة)، › بالإنجليزية.
            const Icon(Icons.chevron_right_rounded, size: 20, color: _CourseHeaderSheet._muted),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(AppRadius.xs), child: row);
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
