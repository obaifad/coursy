import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/responsive/responsive.dart';

import '../../../theme/app_fonts.dart';
import 'study_book_illustration.dart';

/// مقاسات متجاوبة لشاشات الدخول والتسجيل.
class LoginPageMetrics {
  const LoginPageMetrics({
    required this.logoHeight,
    required this.illustrationSize,
    required this.horizontalPadding,
    required this.pageVerticalPadding,
    required this.welcomeTitleSize,
    required this.welcomeSubtitleSize,
    required this.formVerticalPadding,
    required this.sectionGap,
    required this.fieldGap,
    required this.maxContentWidth,
    required this.splitPanelPadding,
    required this.headerHeight,
    required this.shortHeaderHeight,
    required this.shortIllustrationSize,
    required this.useSplitLayout,
  });

  final double logoHeight;
  final double illustrationSize;
  final double horizontalPadding;
  final double pageVerticalPadding;
  final double welcomeTitleSize;
  final double welcomeSubtitleSize;
  final double formVerticalPadding;
  final double sectionGap;
  final double fieldGap;
  final double maxContentWidth;
  final double splitPanelPadding;

  /// أقل ارتفاع لرأس الدخول على الهاتف (بلا شريط الحالة).
  final double headerHeight;

  /// مقاسا الرأس القصير لشاشة التسجيل.
  final double shortHeaderHeight;
  final double shortIllustrationSize;

  /// تخطيط نصفين (فورم + لوحة ترحيب) على التابلت وسطح المكتب.
  final bool useSplitLayout;

  static LoginPageMetrics of(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = size.width;
    final height = size.height;
    final isTablet = width >= AppBreakpoints.mobile;

    if (isTablet) {
      final isDesktop = width >= AppBreakpoints.desktop;
      return LoginPageMetrics(
        logoHeight: isDesktop ? 52 : 48,
        illustrationSize: isDesktop ? 200 : 168,
        horizontalPadding: isDesktop ? 40 : 32,
        pageVerticalPadding: isDesktop ? 32 : 24,
        welcomeTitleSize: AppTextSize.display,
        welcomeSubtitleSize: isDesktop ? AppTextSize.xl : AppTextSize.lg,
        formVerticalPadding: isDesktop ? 36 : 28,
        sectionGap: isDesktop ? 20 : 16,
        fieldGap: 14,
        maxContentWidth: width * 0.5,
        splitPanelPadding: isDesktop ? 48 : 36,
        headerHeight: 0,
        // لصفحة «دوراتي» للزائر؛ شاشتا الدخول والتسجيل هنا بنصفين بلا رأس.
        shortHeaderHeight: 200,
        shortIllustrationSize: 168,
        useSplitLayout: true,
      );
    }

    final heightScale = (height / 780).clamp(0.82, 1.06);
    final widthScale = (width / 390).clamp(0.88, 1.10);
    final scale = (heightScale * 0.55 + widthScale * 0.45);
    // شاشة قصيرة، أو خط كبير على شاشة متوسطة: شعار ومسافات أصغر.
    final textScale = MediaQuery.textScalerOf(context).scale(AppTextSize.lg) / AppTextSize.lg;
    final tight = height / textScale < 660;

    // ما يبقى للرأس بعد النموذج والزرين تحته: يكبر على الشاشات الطويلة ويصغر مع القصيرة أو الخط الكبير.
    final formHeight = 416 + 150 * (textScale - 1).clamp(0.0, 2.0);
    final available = height - MediaQuery.paddingOf(context).vertical;
    // الحد الأعلى لا ينزل تحت الأدنى: نافذة قصيرة جداً عند تقسيم الشاشة.
    final headerHeight = (available - formHeight).clamp(124.0, math.max<double>(124.0, height * 0.34));
    final shortHeaderHeight = (available - formHeight - 76).clamp(120.0, math.max<double>(120.0, height * 0.24));
    // خط كبير أو شاشة ضيقة: العرض للنص، والرسمة تصغر ثم تختفي.
    double illustrationFor(double header, double widthShare) => textScale > 1.6
        ? 0
        : math
              .min<double>(
                header - 14,
                (width * widthShare - 60 * (textScale - 1).clamp(0.0, 2.0)) / StudyBookIllustration.aspectRatio,
              )
              .clamp(84.0, 260.0);

    return LoginPageMetrics(
      logoHeight: tight ? 40 : (66 * scale).clamp(54.0, 78.0),
      illustrationSize: illustrationFor(headerHeight, 0.46),
      horizontalPadding: (width * 0.055).clamp(16.0, 28.0),
      pageVerticalPadding: 0,
      // متجاوب مع الارتفاع لكن على درجات السلّم فقط.
      welcomeTitleSize: AppTextSize.snap((22 * scale).clamp(19.0, 24.0)),
      welcomeSubtitleSize: AppTextSize.snap((14 * scale).clamp(12.5, 15.0)),
      formVerticalPadding: (16 * scale).clamp(12.0, 20.0),
      sectionGap: tight ? 12 : (20 * scale).clamp(16.0, 24.0),
      fieldGap: 14,
      maxContentWidth: width - (width * 0.11).clamp(32.0, 56.0),
      splitPanelPadding: 0,
      headerHeight: headerHeight,
      shortHeaderHeight: shortHeaderHeight,
      shortIllustrationSize: illustrationFor(shortHeaderHeight, 0.36),
      useSplitLayout: false,
    );
  }
}
