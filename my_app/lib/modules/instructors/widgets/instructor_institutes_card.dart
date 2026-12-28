import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/locale/plural.dart';
import '../../../core/models/app_models.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../widgets/app_selection_sheet.dart';
import '../../../widgets/clipped_text.dart';
import '../../../widgets/design_system.dart';

/// معاهد الأستاذ: معهد أو معهدان = سطر لكل منهما. أكثر من ذلك = سطر واحد يفتح القائمة كاملة، فلا تنزل
/// الدورات إلى آخر الصفحة.
class InstructorInstitutesCard extends StatelessWidget {
  const InstructorInstitutesCard({super.key, required this.instructor, this.coursesIn});

  final InstructorModel instructor;

  /// عدد دورات الأستاذ في معهد، أو null قبل معرفتها كلها.
  final int? Function(int instituteId)? coursesIn;

  static const int maxRows = 2;

  /// «معهد اليمان» ← «اليمان»: للشرائح والحرف الأول. بلا الكلمة نفسها إن كانت الاسم كله.
  static String shortName(String name) {
    final short = name.trim().replaceFirst(RegExp(r'^معهد\s+'), '');
    return short.isEmpty ? name.trim() : short;
  }

  static void open(InstructorInstituteLink link) {
    final address = link.address?.trim() ?? '';
    Get.toNamed(
      AppRoutes.instituteDetails,
      arguments: InstituteModel(
        id: link.id,
        name: link.name,
        city: address.isEmpty ? '—' : address,
        rating: link.rating,
        coursesCount: 0,
        description: link.description,
        address: link.address,
        isVerified: link.isVerified,
      ),
    );
  }

  /// «يدرّس في» / «تدرّس في»، أو فارغ حين لا نعرف الجنس.
  String get _teachesAt => switch (instructor.gender) {
    'male' => 'instructor_teaches_at_male'.tr,
    'female' => 'instructor_teaches_at_female'.tr,
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final institutes = instructor.institutes;
    if (institutes.length <= maxRows) {
      return InstructorLinesCard(
        children: [
          for (final link in institutes)
            InstructorLine(
              leading: const InstructorLineIcon(Icons.apartment_rounded),
              label: _teachesAt.isEmpty ? 'instructor_institute_label'.tr : _teachesAt,
              value: link.name,
              onTap: () => open(link),
            ),
        ],
      );
    }
    final count = pluralTr('city_institutes_count', institutes.length);
    return InstructorLinesCard(
      children: [
        InstructorLine(
          leading: _LettersStack(institutes: institutes),
          value: _teachesAt.isEmpty ? count : '$_teachesAt $count',
          note: institutes.map((i) => shortName(i.name)).join('، '),
          onTap: () => _showAll(context),
        ),
      ],
    );
  }

  void _showAll(BuildContext context) {
    showAppFloatingSheet(
      context: context,
      builder: (sheetContext) => AppFloatingSheetFrame(
        title: pluralTr('city_institutes_count', instructor.institutes.length),
        titleIcon: Icons.apartment_rounded,
        child: Material(
          type: MaterialType.transparency,
          child: ListView.separated(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            itemCount: instructor.institutes.length,
            separatorBuilder: (_, __) => const Divider(height: 1, thickness: 1, color: AppColors.surface),
            itemBuilder: (_, i) {
              final link = instructor.institutes[i];
              final courses = coursesIn?.call(link.id) ?? 0;
              return InstructorLine(
                leading: _Letter(name: link.name, index: i),
                value: link.name,
                note: courses > 0 ? pluralTr('instructor_courses_count', courses) : null,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  open(link);
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

/// بطاقة بيضاء فيها أسطر بينها خط رفيع.
class InstructorLinesCard extends StatelessWidget {
  const InstructorLinesCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: AppCorners.md,
        boxShadow: [BoxShadow(color: Color(0x1F6C63FF), blurRadius: 20, offset: Offset(0, 8))],
      ),
      child: Material(
        color: AppColors.card,
        borderRadius: AppCorners.md,
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) const Divider(height: 1, thickness: 1, indent: 14, endIndent: 14, color: AppColors.surface),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// سطر: رمز، ثم اسم المعلومة فوق قيمتها (أو [note] تحتها)، وسهم إن كان يُفتح.
class InstructorLine extends StatelessWidget {
  const InstructorLine({super.key, required this.leading, required this.value, this.label, this.note, this.onTap});

  final Widget leading;
  final String value;
  final String? label;
  final String? note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final small = AppFonts.tajawal(fontSize: AppTextSize.sm, height: 1.35, color: AppColors.textSecondary);
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 9, 10, 9),
              child: Row(
                children: [
                  ExcludeSemantics(child: leading),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (label != null) Text(label!, style: small),
                        Text(
                          value,
                          style: AppFonts.tajawal(
                            fontSize: AppTextSize.lg,
                            fontWeight: FontWeight.w700,
                            height: 1.35,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (note != null) ClippedText(note!, maxLines: 1, style: small),
                      ],
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right_rounded, color: AppColors.primary, size: 22),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class InstructorLineIcon extends StatelessWidget {
  const InstructorLineIcon(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(AppRadius.sm)),
      child: Icon(icon, color: AppColors.primaryInk, size: 20),
    );
  }
}

/// أول حرف من اسم المعهد في دائرة (الربط لا يحمل شعاره).
class _Letter extends StatelessWidget {
  const _Letter({required this.name, required this.index});

  final String name;
  final int index;

  static const double size = 38;
  static const _colors = [
    AppColors.primaryStrong,
    Color(0xFF0B6E66),
    Color(0xFFB83244),
    Color(0xFFA85508),
    Color(0xFF0B5F80),
    Color(0xFF6A329B),
  ];

  @override
  Widget build(BuildContext context) {
    final short = InstructorInstitutesCard.shortName(name).replaceFirst(RegExp(r'^ال(?=\S{2})'), '');
    return _circle(
      color: _colors[index % _colors.length],
      foreground: Colors.white,
      text: short.isEmpty ? '' : short.characters.first,
    );
  }

  static Widget _circle({required Color color, required Color foreground, required String text}) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Text(
        text,
        textScaler: TextScaler.noScaling,
        style: AppFonts.tajawal(
          fontSize: AppTextSize.md,
          fontWeight: FontWeight.w800,
          height: 1.2,
          color: foreground,
        ).copyWith(leadingDistribution: TextLeadingDistribution.even),
      ),
    );
  }
}

/// أول معهدين والباقي عدداً، دوائر متراكبة.
class _LettersStack extends StatelessWidget {
  const _LettersStack({required this.institutes});

  final List<InstructorInstituteLink> institutes;

  static const double _step = 26;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _step * 2 + _Letter.size,
      height: _Letter.size,
      child: Stack(
        children: [
          for (var i = 0; i < 2; i++)
            PositionedDirectional(
              start: _step * i,
              child: _Letter(name: institutes[i].name, index: i),
            ),
          PositionedDirectional(
            start: _step * 2,
            child: _Letter._circle(
              color: AppColors.indicatorFill,
              foreground: AppColors.primaryInk,
              text: '+${institutes.length - 2}',
            ),
          ),
        ],
      ),
    );
  }
}
