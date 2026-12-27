import 'package:flutter/material.dart';

import '../../../core/assets/app_assets.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import 'login_page_metrics.dart';
import 'study_book_illustration.dart';

/// رأس شاشتي الدخول والتسجيل على الهاتف — شعار وعنوان وكتاب مفتوح فوق خلفية بنفسجية بعرض الشاشة.
///
/// الخلفية تنزل [cardOverlap] تحت حدّ الرأس، فتظهر بطاقة الدخول طافية فوق حافتها.
class LoginHeroHeader extends StatelessWidget {
  const LoginHeroHeader({
    super.key,
    required this.metrics,
    required this.title,
    required this.subtitle,
    this.onBack,
    this.short = false,
  });

  final LoginPageMetrics metrics;
  final String title;
  final String subtitle;

  /// رأس أقصر لشاشة حقولها كثيرة (التسجيل).
  final bool short;

  /// زر رجوع بجانب الشعار؛ null يخفيه (الشاشة أول شاشة في التطبيق).
  final VoidCallback? onBack;

  static const double cardOverlap = 36;

  /// لون أعلى الخلفية، ويستمر خلف شريط الحالة.
  static const Color topColor = Color(0xFF352C9E);

  static const LinearGradient gradient = LinearGradient(
    colors: [topColor, AppColors.primaryStrong, Color(0xFF766CF8)],
    stops: [0, 0.7, 1],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  @override
  Widget build(BuildContext context) {
    final illustration = short ? metrics.shortIllustrationSize : metrics.illustrationSize;
    return CustomPaint(
      painter: _LoginHeaderPainter(mirrored: Directionality.of(context) == TextDirection.ltr),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: short ? metrics.shortHeaderHeight : metrics.headerHeight),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: metrics.maxContentWidth),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: _LoginWelcomeCopy(metrics: metrics, title: title, subtitle: subtitle, onBack: onBack),
                  ),
                  if (illustration > 0) ...[const SizedBox(width: 8), StudyBookIllustration(height: illustration)],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// خلفية الرأس مع رموز رياضيات باهتة.
class _LoginHeaderPainter extends CustomPainter {
  const _LoginHeaderPainter({required this.mirrored});

  final bool mirrored;

  static const _symbols = [
    ('Σ', 0.07, 0.10, 18.0, -0.2),
    ('√x', 0.52, 0.08, 19.0, -0.17),
    ('a²+b²', 0.56, 0.85, 17.0, 0.14),
    ('∫', 0.88, 0.84, 26.0, 0.2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & Size(size.width, size.height + LoginHeroHeader.cardOverlap);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        rect,
        bottomLeft: const Radius.circular(AppRadius.lg),
        bottomRight: const Radius.circular(AppRadius.lg),
      ),
      Paint()..shader = LoginHeroHeader.gradient.createShader(rect),
    );
    for (final (text, x, y, fontSize, angle) in _symbols) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'serif',
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w700,
            fontSize: fontSize,
            color: const Color(0x24FFFFFF),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(size.width * (mirrored ? 1 - x : x), size.height * y);
      canvas.rotate(angle);
      painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
      canvas.restore();
      painter.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant _LoginHeaderPainter oldDelegate) => oldDelegate.mirrored != mirrored;
}

class _LoginWelcomeCopy extends StatelessWidget {
  const _LoginWelcomeCopy({required this.metrics, required this.title, required this.subtitle, required this.onBack});

  final LoginPageMetrics metrics;
  final String title;
  final String subtitle;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (onBack != null) ...[
              IconButton(
                onPressed: onBack,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: const Icon(Icons.arrow_back_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.textPrimary,
                  minimumSize: const Size(44, 44),
                ),
              ),
              const SizedBox(width: 6),
            ],
            const Flexible(child: _WhiteLogo(height: 28)),
          ],
        ),
        SizedBox(height: onBack == null ? 10 : 4),
        Text(
          title,
          style: AppFonts.tajawal(
            fontSize: metrics.welcomeTitleSize,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: AppFonts.tajawal(
            fontSize: metrics.welcomeSubtitleSize,
            fontWeight: FontWeight.w500,
            color: AppColors.surfaceVariant,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

/// الشعار أبيض وبلا الهامش الشفاف الواسع الذي في الصورة، ليصطفّ مع النص تحته.
class _WhiteLogo extends StatelessWidget {
  const _WhiteLogo({required this.height});

  final double height;

  /// نسبة ارتفاع الشعار الظاهر وعرضه من الصورة كاملة.
  static const double _visibleHeight = 0.40;
  static const double _visibleWidth = 0.68;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: ClipRect(
        child: Align(
          widthFactor: _visibleWidth,
          heightFactor: _visibleHeight,
          child: Image.asset(
            AppAssets.logo,
            height: height / _visibleHeight,
            color: Colors.white,
            filterQuality: FilterQuality.high,
            semanticLabel: 'Coursy',
          ),
        ),
      ),
    );
  }
}
