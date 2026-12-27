import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../theme/app_colors.dart';
import '../theme/app_fonts.dart';
import '../theme/app_motion.dart';

/// عنوان فوق حقل، وبجانبه «اختياري» بخط أخف.
class FieldCaption extends StatelessWidget {
  const FieldCaption({super.key, required this.label, this.optional = false});

  final String label;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 2, bottom: 8),
      child: Text.rich(
        TextSpan(
          text: label,
          style: AppFonts.tajawal(fontWeight: FontWeight.w700, fontSize: AppTextSize.md, color: AppColors.textPrimary),
          children: [
            if (optional)
              TextSpan(
                text: '  ${'optional_word'.tr}',
                style: AppFonts.tajawal(
                  fontWeight: FontWeight.w500,
                  fontSize: AppTextSize.xs,
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// اختيار الجنس ببطاقتين متساويتين، بوجه صغير وعلامة على المختارة.
class GenderPicker extends StatelessWidget {
  const GenderPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.optional = false,
    this.canClear = false,
    this.showCaption = true,
    this.errorText,
  });

  /// `male` أو `female` أو null.
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool optional;

  /// الضغط على المختارة يلغيها.
  final bool canClear;

  /// false داخل ورقة عنوانها «الجنس» أصلاً.
  final bool showCaption;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    Widget card(String gender) {
      final selected = value == gender;
      return Expanded(
        child: _GenderCard(
          gender: gender,
          selected: selected,
          onTap: () {
            if (selected && !canClear) return;
            HapticFeedback.selectionClick();
            onChanged(selected ? null : gender);
          },
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showCaption) FieldCaption(label: 'gender'.tr, optional: optional),
        Row(children: [card('male'), const SizedBox(width: 10), card('female')]),
        if (errorText != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 12, top: 6),
            child: Text(
              errorText!,
              style: AppFonts.tajawal(color: AppColors.dangerText, fontSize: AppTextSize.xs, height: 1.4),
            ),
          ),
      ],
    );
  }
}

class _GenderCard extends StatelessWidget {
  const _GenderCard({required this.gender, required this.selected, required this.onTap});

  final String gender;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.sm);
    // خط كبير جداً: العرض للكلمة بدل الوجه.
    final showFace = MediaQuery.textScalerOf(context).scale(AppTextSize.lg) / AppTextSize.lg <= 1.6;
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        height: 60,
        decoration: BoxDecoration(
          color: selected ? AppColors.surface : Colors.white,
          borderRadius: radius,
          border: Border.all(
            color: selected ? AppColors.primaryStrong : AppColors.borderNeutral,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  if (showFace) ...[
                    ExcludeSemantics(
                      child: CustomPaint(
                        size: const Size.square(36),
                        painter: _FacePainter(female: gender == 'female'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          gender.tr,
                          maxLines: 1,
                          style: AppFonts.tajawal(
                            fontWeight: FontWeight.w700,
                            fontSize: AppTextSize.lg,
                            color: selected ? AppColors.primaryInk : AppColors.textBody,
                          ),
                        ),
                      ),
                    ),
                  ),
                  AnimatedScale(
                    scale: selected ? 1 : 0,
                    duration: AppMotion.fast,
                    child: const Icon(Icons.check_circle_rounded, color: AppColors.primaryStrong, size: 22),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// وجه بسيط داخل دائرة، مرسوم بالكود على مربع 36.
class _FacePainter extends CustomPainter {
  const _FacePainter({required this.female});

  final bool female;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 36, size.height / 36);
    canvas.clipPath(Path()..addOval(const Rect.fromLTWH(0, 0, 36, 36)));
    Paint fill(Color color) => Paint()..color = color;

    canvas.drawPaint(fill(female ? const Color(0xFFFFE3EC) : const Color(0xFFDDE3FF)));
    canvas.drawPath(
      Path()
        ..moveTo(5, 37)
        ..quadraticBezierTo(6, 26, 18, 26)
        ..quadraticBezierTo(30, 26, 31, 37)
        ..close(),
      fill(female ? AppColors.accentPink : AppColors.primaryStrong),
    );
    canvas.drawRect(const Rect.fromLTWH(14.5, 20, 7, 7), fill(const Color(0xFFF3C5A3)));
    canvas.drawCircle(const Offset(18, 16.5), 7, fill(const Color(0xFFFFD9BD)));

    final hair = female
        ? (Path()
            ..moveTo(7, 26)
            ..quadraticBezierTo(6, 6, 18, 6)
            ..quadraticBezierTo(30, 6, 29, 26)
            ..lineTo(25, 27)
            ..lineTo(25, 15)
            ..quadraticBezierTo(18, 16, 15, 12)
            ..quadraticBezierTo(14, 16, 11, 16)
            ..lineTo(11, 27)
            ..close())
        : (Path()
            ..moveTo(8, 15)
            ..quadraticBezierTo(8, 6, 18, 6)
            ..quadraticBezierTo(28, 6, 28, 15)
            ..lineTo(26, 16)
            ..quadraticBezierTo(24, 11, 18, 11)
            ..quadraticBezierTo(12, 11, 10, 16)
            ..close());
    canvas.drawPath(hair, fill(AppColors.authHeroTitle));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FacePainter oldDelegate) => oldDelegate.female != female;
}
