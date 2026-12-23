import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';

/// ما داخل المربع: فقاعة رسالة (SMS)، ظرف (بريد)، قفل (كلمة المرور)، أو علامة النجاح.
enum VerificationGlyph { message, mail, lock, done }

/// رسمة شاشة التأكيد: مربع الهوية وفيه [glyph]، حوله مدارات خفيفة تدور عليها نقاط ببطء.
/// زخرفة فقط (بلا أثر لقارئ الشاشة)، وثابتة حين تكون الحركة معطّلة في النظام.
class VerificationOrbit extends StatefulWidget {
  const VerificationOrbit({super.key, required this.height, this.glyph = VerificationGlyph.message});

  final double height;
  final VerificationGlyph glyph;

  @override
  State<VerificationOrbit> createState() => _VerificationOrbitState();
}

class _VerificationOrbitState extends State<VerificationOrbit> with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(vsync: this, duration: const Duration(seconds: 40));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.stop();
    } else if (!_turn.isAnimating) {
      _turn.repeat();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = widget.height / 280;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: SizedBox(
          height: widget.height,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // طبقة مستقلة: النقاط وحدها يُعاد رسمها.
              Positioned.fill(
                child: RepaintBoundary(child: CustomPaint(painter: _OrbitPainter(_turn, scale))),
              ),
              Container(
                width: 104 * scale,
                height: 104 * scale,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.primaryLight, AppColors.primary, AppColors.primaryDark],
                    stops: [0, 0.45, 1],
                  ),
                  borderRadius: BorderRadius.circular(32 * scale),
                  boxShadow: const [
                    BoxShadow(color: AppColors.shadowPrimaryStrong, blurRadius: 26, offset: Offset(0, 12)),
                  ],
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: SizedBox.expand(
                    key: ValueKey(widget.glyph),
                    child: CustomPaint(painter: _GlyphPainter(widget.glyph, scale)),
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

class _OrbitPainter extends CustomPainter {
  _OrbitPainter(this.turn, this.scale) : super(repaint: turn);

  final Animation<double> turn;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    canvas.drawCircle(center, 82 * scale, Paint()..color = const Color(0xBFFFFFFF));
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final (radius, alpha) in const [(82.0, 0.35), (118.0, 0.24), (160.0, 0.15), (205.0, 0.09)]) {
      canvas.drawCircle(center, radius * scale, ring..color = AppColors.primary.withValues(alpha: alpha));
    }
    // (المدار، زاوية البداية، نصف قطر النقطة، اللون، عدد الدورات واتجاهها) — عدد صحيح فلا قفزة عند الإعادة.
    for (final (radius, angle, dot, color, turns) in const [
      (118.0, -0.73, 7.0, AppColors.ratingStar, 1),
      (118.0, 2.41, 4.0, AppColors.primaryStrong, 1),
      (160.0, -0.34, 5.0, Color(0xFFB5AEFF), -1),
      (160.0, 2.80, 3.5, AppColors.ratingStar, -1),
    ]) {
      final a = angle + turn.value * 2 * math.pi * turns;
      canvas.drawCircle(
        center + Offset(math.cos(a), math.sin(a)) * (radius * scale),
        dot * scale,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter old) => old.scale != scale || old.turn != turn;
}

/// خطوط بيضاء بلمسة ذهبية واحدة، بنفس السماكة في كل الرسوم.
class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.scale);

  final VerificationGlyph glyph;
  final double scale;

  static const _gold = Color(0xFFFFC94D);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    switch (glyph) {
      case VerificationGlyph.message:
        _message(canvas, line);
      case VerificationGlyph.mail:
        _mail(canvas, line);
      case VerificationGlyph.lock:
        canvas
          ..drawRRect(RRect.fromLTRBR(-18, -4, 18, 21, const Radius.circular(8)), line)
          ..drawPath(
            Path()
              ..moveTo(-11, -4)
              ..lineTo(-11, -10)
              ..arcTo(Rect.fromCircle(center: const Offset(0, -10), radius: 11), math.pi, math.pi, false)
              ..lineTo(11, -4),
            line,
          )
          ..drawCircle(const Offset(0, 8.5), 3.6, Paint()..color = _gold);
      case VerificationGlyph.done:
        canvas.drawPath(
          Path()
            ..moveTo(-17, 1)
            ..lineTo(-5, 13)
            ..lineTo(18, -12),
          line..strokeWidth = 5,
        );
    }
  }

  /// فقاعة رسالة بثلاث نقاط، الأخيرة ذهبية.
  void _message(Canvas canvas, Paint line) {
    final bubble = Path()
      ..moveTo(-12, -19)
      ..lineTo(12, -19)
      ..arcToPoint(const Offset(20, -11), radius: const Radius.circular(8))
      ..lineTo(20, 3)
      ..arcToPoint(const Offset(12, 11), radius: const Radius.circular(8))
      ..lineTo(-1, 11)
      ..lineTo(-9, 19)
      ..lineTo(-9, 11)
      ..lineTo(-12, 11)
      ..arcToPoint(const Offset(-20, 3), radius: const Radius.circular(8))
      ..lineTo(-20, -11)
      ..arcToPoint(const Offset(-12, -19), radius: const Radius.circular(8))
      ..close();
    canvas.drawPath(bubble, line);
    for (final (x, color) in const [(-9.0, Colors.white), (0.0, Colors.white), (9.0, _gold)]) {
      canvas.drawCircle(Offset(x, -4), 2.8, Paint()..color = color);
    }
  }

  /// ظرف مغلق، ونقطة ذهبية في زاويته: رسالة جديدة.
  void _mail(Canvas canvas, Paint line) {
    canvas
      ..drawRRect(RRect.fromLTRBR(-22, -15, 22, 17, const Radius.circular(8)), line)
      ..drawPath(
        Path()
          ..moveTo(-19, -10)
          ..lineTo(-3, 3)
          ..quadraticBezierTo(0, 5, 3, 3)
          ..lineTo(19, -10),
        line,
      )
      // حلقة بلون المربع تفصل النقطة عن حافة الظرف.
      ..drawCircle(const Offset(21, -15), 8.5, Paint()..color = AppColors.primary)
      ..drawCircle(const Offset(21, -15), 5.5, Paint()..color = _gold);
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.scale != scale || old.glyph != glyph;
}
