part of '../course_details_view.dart';

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.item});
  final CourseModel item;

  @override
  Widget build(BuildContext context) {
    return _CourseTabScrollBody(
      children: [
        _CourseFactsCard(item: item),
        const SizedBox(height: 14),
        _SeatsProgressCard(item: item),
        if (_hasText(item.description)) ...[
          const SizedBox(height: 16),
          _SectionCard(
            title: 'about_course'.tr,
            child: Text(item.description!.trim(), style: const TextStyle(height: 1.55, fontSize: AppTextSize.lg)),
          ),
        ],
        if (_hasText(item.requirements)) ...[
          const SizedBox(height: 16),
          _SectionCard(
            title: 'course_requirements'.tr,
            child: Text(item.requirements!.trim(), style: const TextStyle(height: 1.55, fontSize: AppTextSize.lg)),
          ),
        ],
        if (item.institute.isNotEmpty) ...[const SizedBox(height: 16), _InstituteCard(item: item)],
      ],
    );
  }
}

bool _hasText(String? value) => value != null && value.trim().isNotEmpty;

/// تبويب الجدول: موعد البدء وكم بقي له، ثم الجلسات والساعات، والمكان، وأيام الدوام.
class _ScheduleTab extends StatelessWidget {
  const _ScheduleTab({required this.item, required this.controller});
  final CourseModel item;
  final CourseDetailsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final schedules = ScheduleModel.inWeekOrder(controller.schedules);
      final hasDates = item.startDate != null || item.endDate != null || item.registrationDeadline != null;
      final facts = _facts(hasWeeklyTimes: schedules.isNotEmpty);
      final cards = <Widget>[
        if (hasDates) _CourseDatesCard(item: item),
        if (facts.isNotEmpty) _CourseFactsRow(facts: facts),
        ?_placeCard(),
        if (schedules.isNotEmpty)
          _SectionCard(
            title: 'schedule_title'.tr,
            child: Column(children: schedules.map((s) => _ScheduleTile(schedule: s)).toList()),
          )
        else if (controller.schedulesLoaded.value)
          _WeeklyTimesUnsetCard(item: item),
      ];
      if (cards.isEmpty) {
        cards.add(
          _SectionCard(
            title: 'schedule_title'.tr,
            child: Text('no_schedule_yet'.tr, style: const TextStyle(color: AppColors.textSecondary)),
          ),
        );
      }
      return _CourseTabScrollBody(
        children: [
          for (final (i, card) in cards.indexed) ...[if (i > 0) const SizedBox(height: 10), card],
        ],
      );
    });
  }

  List<_CourseFact> _facts({required bool hasWeeklyTimes}) {
    final sessions = item.sessionsCount ?? 0;
    final hours = item.durationHours ?? 0;
    // أوقات الأيام معروضة تحتها: طول الجلسة واضح منها.
    final length = hasWeeklyTimes ? null : courseSessionLength(hours: hours, sessions: sessions);
    return [
      if (sessions > 0)
        (icon: Icons.event_note_rounded, value: pluralTr('sessions_unit', sessions), label: 'course_sessions_label'.tr),
      if (hours > 0)
        (icon: Icons.schedule_rounded, value: pluralTr('hours_unit', hours), label: 'course_hours_label'.tr),
      if (length != null)
        (icon: Icons.hourglass_bottom_rounded, value: length, label: 'course_session_length_label'.tr),
    ];
  }

  /// «حضوري · معهد اليمان» وتحته العنوان (الضغط يفتح الخريطة). الأونلاين بلا عنوان.
  Widget? _placeCard() {
    final institute = item.institute.trim();
    final address = item.instituteAddress?.trim() ?? '';
    final mode = item.studyType?.trim() ?? '';
    if (item.isOnline) {
      if (institute.isEmpty) return null;
      return SoftCard(
        padding: const EdgeInsets.all(14),
        child: _CourseInfoRow(icon: Icons.wifi_rounded, label: mode, value: institute),
      );
    }
    if (address.isEmpty) return null;
    return SoftCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: SoftCard.radius,
        onTap: () => ExternalLauncher.openMapsQuery(
          [address, item.instituteCity ?? ''].where((p) => p.trim().isNotEmpty).join(', '),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: _CourseInfoRow(
            icon: Icons.location_on_outlined,
            label: [mode, institute].where((p) => p.isNotEmpty).join(' · '),
            value: address,
            opens: true,
          ),
        ),
      ),
    );
  }
}

typedef _CourseFact = ({IconData icon, String value, String label});

/// ورقة تقويم بيوم البدء، وبجانبها التاريخ كاملاً وكم بقي له؛ وتحتها آخر موعد للتسجيل وتاريخ الانتهاء إن وُجدا.
class _CourseDatesCard extends StatelessWidget {
  const _CourseDatesCard({required this.item});
  final CourseModel item;

  @override
  Widget build(BuildContext context) {
    final start = JsonHelpers.tryParseDateOnly(item.startDate);
    final deadline = item.registrationDeadline;
    final end = item.isSingleDay ? null : item.endDate;
    final more = [
      if (deadline != null)
        _CourseInfoRow(
          icon: Icons.event_busy_rounded,
          label: 'course_registration_deadline'.tr,
          value: JsonHelpers.formatFullDate(deadline),
        ),
      if (end != null)
        _CourseInfoRow(icon: Icons.flag_outlined, label: 'course_end_date'.tr, value: JsonHelpers.formatFullDate(end)),
    ];
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (start != null) _start(start),
          for (final (i, row) in more.indexed) ...[
            if (i > 0 || start != null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, thickness: 1, color: AppColors.borderNeutral),
              ),
            row,
          ],
        ],
      ),
    );
  }

  Widget _start(DateTime start) {
    final color = courseSubjectColors(courseSubject(item)).dark;
    final now = DateTime.now();
    // بتوقيت UTC: يوم تغيير الساعة (23 أو 25 ساعة) كان ينقص العدد يوماً.
    final days = DateTime.utc(
      start.year,
      start.month,
      start.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
    final left = switch (days) {
      < 0 => null,
      0 => 'course_starts_today'.tr,
      1 => 'course_starts_tomorrow'.tr,
      _ => pluralTr('course_days_left', days),
    };
    final title = item.isSingleDay
        ? 'course_session_date'
        : days < 0
        ? 'course_started_on'
        : 'course_starts_on';
    const weekdays = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
    final weekday = JsonHelpers.weekdayLabel(weekdays[start.weekday - 1]);
    return Row(
      children: [
        ExcludeSemantics(
          child: _CalendarLeaf(date: start, color: color),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title.tr, style: AppTypography.cardSubtitle()),
              const SizedBox(height: 2),
              Text(
                '$weekday ${JsonHelpers.formatFullDate(item.startDate)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: AppTextSize.lg,
                  color: AppColors.textPrimary,
                ),
              ),
              if (left != null) ...[
                const SizedBox(height: 4),
                Text(
                  left,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppTextSize.sm, color: color),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// ورقة تقويم صغيرة: الشهر على شريط بلون المادة واليوم تحته. رسم، فلا يكبر مع خط النظام.
class _CalendarLeaf extends StatelessWidget {
  const _CalendarLeaf({required this.date, required this.color});
  final DateTime date;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withNoTextScaling(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: ColoredBox(
          color: color.withValues(alpha: 0.09),
          child: SizedBox(
            width: 68,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 24,
                  color: color,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      JsonHelpers.monthNames[date.month - 1],
                      style: AppFonts.tajawal(
                        fontSize: AppTextSize.xs,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text(
                    '${date.day}',
                    style: AppFonts.tajawal(
                      fontSize: AppTextSize.display,
                      fontWeight: FontWeight.w900,
                      height: 1.2,
                      color: color,
                    ),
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

/// مربعات متساوية: عدد الجلسات، ومجموع الساعات، ومدة الجلسة.
class _CourseFactsRow extends StatelessWidget {
  const _CourseFactsRow({required this.facts});
  final List<_CourseFact> facts;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, fact) in facts.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: SoftCard(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                child: Column(
                  children: [
                    Icon(fact.icon, size: 21, color: AppColors.primary),
                    const SizedBox(height: 6),
                    Text(
                      fact.value,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: AppTextSize.md,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      fact.label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: AppTextSize.xs),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// أيقونة ثم تسمية رمادية وتحتها القيمة.
class _CourseInfoRow extends StatelessWidget {
  const _CourseInfoRow({required this.icon, required this.label, required this.value, this.opens = false});
  final IconData icon;
  final String label;
  final String value;

  /// سهم في النهاية: الضغط يفتح شيئاً.
  final bool opens;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: AppColors.indicatorFill, borderRadius: BorderRadius.circular(AppRadius.sm)),
          child: Icon(icon, size: 20, color: AppColors.primaryInk),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (label.isNotEmpty)
                BidiText(
                  label,
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: AppTextSize.xs),
                ),
              const SizedBox(height: 2),
              BidiText(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: AppTextSize.md,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        if (opens) const Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
      ],
    );
  }
}

/// المعهد لم يحدد أيام الدوام: نقولها بوضوح، مع زر يسأله مباشرة (واتساب، وإلا اتصال).
class _WeeklyTimesUnsetCard extends StatelessWidget {
  const _WeeklyTimesUnsetCard({required this.item});
  final CourseModel item;

  @override
  Widget build(BuildContext context) {
    final whatsapp = item.instituteWhatsapp?.trim() ?? '';
    final phone = item.institutePhone?.trim() ?? '';
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CourseInfoRow(
            icon: Icons.calendar_month_rounded,
            label: 'course_weekly_times'.tr,
            value: 'course_weekly_times_unset'.tr,
          ),
          if (whatsapp.isNotEmpty || phone.isNotEmpty) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              style: TextButton.styleFrom(
                backgroundColor: AppColors.indicatorFill,
                foregroundColor: AppColors.primaryInk,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
                textStyle: AppFonts.tajawal(fontSize: AppTextSize.md, fontWeight: FontWeight.w700),
              ),
              onPressed: () =>
                  whatsapp.isNotEmpty ? ExternalLauncher.openWhatsApp(whatsapp) : ExternalLauncher.callOrCopy(phone),
              icon: whatsapp.isNotEmpty ? const WhatsAppIcon(size: 18) : const CallIcon(size: 18),
              label: Text(whatsapp.isNotEmpty ? 'ask_institute_whatsapp'.tr : 'ask_institute_call'.tr),
            ),
          ],
        ],
      ),
    );
  }
}

class _ScheduleTile extends StatelessWidget {
  const _ScheduleTile({required this.schedule});
  final ScheduleModel schedule;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.indicatorFill, borderRadius: BorderRadius.circular(AppRadius.sm)),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: const Icon(Icons.calendar_month_rounded, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(JsonHelpers.weekdayLabel(schedule.dayOfWeek), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(
                  '${schedule.startTime} - ${schedule.endTime}',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: AppTextSize.sm),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InstructorTab extends StatefulWidget {
  const _InstructorTab({required this.item, required this.controller});
  final CourseModel item;
  final CourseDetailsController controller;

  @override
  State<_InstructorTab> createState() => _InstructorTabState();
}

class _InstructorTabState extends State<_InstructorTab> {
  /// ما يظهر من دوراته هنا؛ الباقي في صفحته.
  static const int _previewCourses = 3;

  @override
  void initState() {
    super.initState();
    // بعد الإطار: التحميل يغيّر حالة تراقبها هذه الشجرة نفسها.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.loadTeacher();
    });
  }

  @override
  Widget build(BuildContext context) {
    final fromCourse = widget.item.instructor;
    if (fromCourse == null) {
      return _CourseTabScrollBody(
        children: [
          _SectionCard(
            title: 'tab_instructor'.tr,
            child: Text('no_instructor_info'.tr, style: const TextStyle(color: AppColors.textSecondary)),
          ),
        ],
      );
    }

    final controller = widget.controller;
    return Obx(() {
      final teacher = controller.teacher.value ?? fromCourse;
      final others = controller.otherTeacherCourses;
      final total = controller.teacherCoursesTotal.value;
      final loading = controller.isLoadingTeacher.value && controller.teacherCourses.isEmpty;
      void openPage() => Get.toNamed(AppRoutes.instructorDetails, arguments: teacher);
      return _CourseTabScrollBody(
        children: [
          _TeacherCard(teacher: teacher, course: widget.item, coursesCount: total, onTap: openPage),
          if (loading || others.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(4, 20, 4, 10),
              child: Text(
                _byGender('instructor_other_courses', teacher.gender).tr,
                style: AppTypography.sectionTitle(),
              ),
            ),
            if (loading)
              Skeletonizer(enabled: true, child: CourseListCard(course: AppSkeletonData.course))
            else
              for (final (i, course) in others.take(_previewCourses).indexed) ...[
                if (i > 0) const SizedBox(height: 12),
                CourseListCard(
                  course: course,
                  // صفحة دورة فوق صفحة دورة: بدونه يُعدّ الفتح مكرراً فلا يحدث شيء.
                  onTap: () => Get.toNamed(AppRoutes.courseDetails, arguments: course, preventDuplicates: false),
                ),
              ],
            if (!loading && total - 1 > _previewCourses) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: openPage,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primaryInk,
                  minimumSize: const Size.fromHeight(48),
                  textStyle: AppFonts.tajawal(fontSize: AppTextSize.md, fontWeight: FontWeight.w700),
                ),
                child: Text('show_all_courses'.trParams({'count': '$total'})),
              ),
            ],
          ],
        ],
      );
    });
  }
}

String _byGender(String key, String? gender) => gender == 'male' || gender == 'female' ? '${key}_$gender' : key;

/// الاسم والمادة وعدد الدورات؛ الضغط يفتح صفحته.
class _TeacherCard extends StatelessWidget {
  const _TeacherCard({required this.teacher, required this.course, required this.coursesCount, required this.onTap});

  final InstructorModel teacher;
  final CourseModel course;
  final int coursesCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subject = teacher.subjectTitle;
    // قبل وصول ملفه لا نعرف مادته: لون الدورة نفسها.
    final color = courseSubjectColors(subject == null ? courseSubject(course) : teacher.subject).dark;
    final details = [
      if (coursesCount > 0) pluralTr('instructor_courses_count', coursesCount),
      if (teacher.experienceYears > 0) pluralTr('instructor_experience', teacher.experienceYears),
    ].join('  ·  ');
    final bio = teacher.bio?.trim() ?? '';
    final url = teacher.resolvedImageUrl;
    final initials = InstructorPlaceholder(name: teacher.name, color: color);
    return SoftCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: SoftCard.radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 10, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox.square(
                    dimension: 60,
                    child: ClipOval(
                      child: url == null
                          ? initials
                          : AppNetworkImage(url: url, fit: BoxFit.cover, ignorePointer: true, errorWidget: initials),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BidiText(
                          teacher.name,
                          style: AppFonts.tajawal(
                            fontSize: AppTextSize.lg,
                            fontWeight: FontWeight.w800,
                            height: 1.35,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        BidiText(
                          subject ?? 'instructor_default'.tr,
                          style: AppFonts.tajawal(
                            fontSize: AppTextSize.sm,
                            fontWeight: FontWeight.w700,
                            height: 1.35,
                            color: color,
                          ),
                        ),
                        if (details.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(details, style: AppTypography.cardSubtitle()),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // شاشة ضيقة مع خط كبير: السهم وحده، والعرض للاسم كي لا تنكسر كلماته.
                  if (MediaQuery.sizeOf(context).width / CourseCardMetrics.textScaleOf(context) >= 300)
                    Text(
                      _byGender('instructor_page', teacher.gender).tr,
                      style: AppFonts.tajawal(
                        fontSize: AppTextSize.sm,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryInk,
                      ),
                    ),
                  const Icon(Icons.chevron_right_rounded, size: 22, color: AppColors.primaryInk),
                ],
              ),
              if (bio.isNotEmpty) ...[
                const SizedBox(height: 12),
                ClippedText(bio, maxLines: 4, style: const TextStyle(height: 1.55, color: AppColors.textBody)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _InstituteCard extends StatelessWidget {
  const _InstituteCard({required this.item});
  final CourseModel item;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: item.instituteId != null
            ? () => Get.toNamed(AppRoutes.instituteDetails, arguments: item.instituteId)
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('course_institute_section'.tr, style: AppTypography.sectionTitle()),
            const SizedBox(height: 12),
            Row(
              children: [
                _InstituteLogo(item: item),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // اسم المعهد هنا فقط (لم يعد تحت العنوان)، مع علامة التوثيق.
                      Row(
                        children: [
                          Flexible(
                            child: BidiText(
                              item.institute.trim(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.cardTitle(),
                            ),
                          ),
                          if (item.instituteVerified) ...[
                            const SizedBox(width: 5),
                            Icon(
                              Icons.verified_rounded,
                              size: 16,
                              color: AppColors.primary,
                              semanticLabel: 'verified_badge'.tr,
                            ),
                          ],
                        ],
                      ),
                      if (item.instituteCity != null) Text(item.instituteCity!, style: AppTypography.cardSubtitle()),
                    ],
                  ),
                ),
                if (item.instituteId != null) const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
              ],
            ),
            if (item.instituteAddress != null && item.instituteAddress!.isNotEmpty) ...[
              const SizedBox(height: 10),
              _InstituteInfoLine(
                icon: Icons.place_outlined,
                text: item.instituteAddress!,
                onTap: () => ExternalLauncher.openMapsQuery(
                  [item.instituteAddress!, item.instituteCity ?? ''].where((p) => p.trim().isNotEmpty).join(', '),
                ),
              ),
            ],
            if (item.institutePhone != null && item.institutePhone!.isNotEmpty)
              _InstituteInfoLine(
                icon: Icons.phone_outlined,
                text: item.institutePhone!,
                onTap: () => ExternalLauncher.callOrCopy(item.institutePhone!),
              ),
          ],
        ),
      ),
    );
  }
}

class _InstituteLogo extends StatelessWidget {
  const _InstituteLogo({required this.item});
  final CourseModel item;

  static const double _size = 48;

  @override
  Widget build(BuildContext context) {
    final url = item.resolvedInstituteLogoUrl;
    final placeholder = DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: const Center(child: Icon(Icons.school_rounded, color: AppColors.primary)),
    );
    return SizedBox.square(
      dimension: _size,
      child: url == null
          ? placeholder
          : ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: AppNetworkImage(
                url: url,
                width: _size,
                height: _size,
                fit: BoxFit.cover,
                ignorePointer: true,
                errorWidget: placeholder,
              ),
            ),
    );
  }
}

/// سطر عنوان/هاتف: الضغط يفتح الخريطة أو الاتصال (كان نصاً لا يفعل شيئاً).
class _InstituteInfoLine extends StatelessWidget {
  const _InstituteInfoLine({required this.icon, required this.text, this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = onTap == null ? AppColors.textSecondary : AppColors.primaryInk;
    final line = ConstrainedBox(
      constraints: BoxConstraints(minHeight: onTap == null ? 0 : 40),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Transform.flip(
              // سمّاعة الهاتف مرسومة لليسار إلى اليمين (انظر CallIcon).
              flipX: icon == Icons.phone_outlined && Directionality.of(context) == TextDirection.rtl,
              child: AppFirstLineIcon(icon, size: 16, color: color, textStyle: const TextStyle(height: 1.35)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text, style: TextStyle(color: color, height: 1.35)),
            ),
          ],
        ),
      ),
    );
    if (onTap == null) return line;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(AppRadius.xs), child: line);
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.sectionTitle()),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
