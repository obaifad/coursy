import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_fonts.dart';

/// خطوة مرقّمة، ويصلها بالتي بعدها خط رفيع. [active]: الخطوة التي يقوم بها الطالب الآن.
class NumberedStep extends StatelessWidget {
  const NumberedStep({
    super.key,
    required this.number,
    required this.title,
    this.subtitle,
    this.active = false,
    this.last = false,
    this.child,
  });

  final int number;
  final String title;
  final String? subtitle;
  final bool active;
  final bool last;
  final Widget? child;

  static const double _circle = 32;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (!last)
          const PositionedDirectional(
            start: _circle / 2 - 1,
            top: _circle,
            bottom: 0,
            width: 2,
            child: ColoredBox(color: AppColors.surfaceVariant),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: _circle,
              height: _circle,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? AppColors.primaryStrong : AppColors.surfaceVariant,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$number',
                textScaler: TextScaler.noScaling,
                style: AppFonts.tajawal(
                  fontSize: AppTextSize.md,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                  color: active ? Colors.white : AppColors.primaryInk,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 4, bottom: last ? 0 : 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      title,
                      style: AppFonts.tajawal(
                        fontSize: AppTextSize.md,
                        fontWeight: FontWeight.w800,
                        height: 1.4,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: AppFonts.tajawal(fontSize: AppTextSize.sm, height: 1.5, color: AppColors.textSecondary),
                      ),
                    if (child != null) ...[const SizedBox(height: 8), child!],
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
