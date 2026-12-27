import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';

/// كتاب مفتوح يخرج منه ضوء وأدوات الدراسة — رأس شاشة الدخول.
///
/// مرسوم بالكود (لا صورة) فيبقى حاداً بأي مقاس. للزينة فقط، فلا يقرؤه قارئ الشاشة.
class StudyBookIllustration extends StatelessWidget {
  const StudyBookIllustration({super.key, required this.height});

  final double height;

  static const double aspectRatio = _StudyBookPainter.boxWidth / _StudyBookPainter.boxHeight;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(size: Size(height * aspectRatio, height), painter: const _StudyBookPainter()),
      ),
    );
  }
}

class _StudyBookPainter extends CustomPainter {
  const _StudyBookPainter();

  /// مساحة الرسم المرجعية؛ نقطة الأصل منتصف الكتاب.
  static const double boxWidth = 160;
  static const double boxHeight = 156;

  static const _gold = Color(0xFFFFC24B);
  static const _mint = Color(0xFF34D399);
  static const _ink = AppColors.authHeroTitle;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width / boxWidth, size.height / boxHeight);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(s);
    canvas.translate(0, 34);
    _light(canvas);
    _book(canvas);
    _at(canvas, -4, -84, -10, _cap);
    _at(canvas, -46, -40, 0, _atom);
    _at(canvas, 44, -36, 14, _flask);
    _at(canvas, 2, -30, 35, _pencil);
    canvas.restore();
  }

  void _at(Canvas canvas, double x, double y, double degrees, void Function(Canvas) draw) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(degrees * math.pi / 180);
    draw(canvas);
    canvas.restore();
  }

  Paint _fill(Color color) => Paint()..color = color;

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _light(Canvas canvas) {
    const rect = Rect.fromLTRB(-78, -108, 78, 4);
    canvas.drawPath(
      Path()
        ..moveTo(-46, 4)
        ..lineTo(-78, -108)
        ..lineTo(78, -108)
        ..lineTo(46, 4)
        ..close(),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color(0xBFFFE9A8), Color(0x00FFE9A8)],
        ).createShader(rect),
    );
  }

  void _book(Canvas canvas) {
    canvas.drawPath(
      Path()
        ..moveTo(0, 14)
        ..cubicTo(-18, 0, -44, -2, -66, 6)
        ..lineTo(-66, 34)
        ..cubicTo(-44, 26, -18, 28, 0, 42)
        ..cubicTo(18, 28, 44, 26, 66, 34)
        ..lineTo(66, 6)
        ..cubicTo(44, -2, 18, 0, 0, 14)
        ..close(),
      _fill(AppColors.accentPink),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, 8)
        ..cubicTo(-16, -6, -40, -8, -60, 0)
        ..lineTo(-60, 28)
        ..cubicTo(-40, 20, -16, 22, 0, 36)
        ..cubicTo(16, 22, 40, 20, 60, 28)
        ..lineTo(60, 0)
        ..cubicTo(40, -8, 16, -6, 0, 8)
        ..close(),
      _fill(Colors.white),
    );
    canvas.drawLine(const Offset(0, 9), const Offset(0, 35), _stroke(const Color(0xFFC9C4FF), 2));
    final line = _stroke(const Color(0xFFB9B2F5), 2);
    for (final side in const [-1.0, 1.0]) {
      for (final y in const [6.0, 14.0]) {
        canvas.drawPath(
          Path()
            ..moveTo(50 * side, y)
            ..quadraticBezierTo(30 * side, y - 6, 10 * side, y + 5),
          line,
        );
      }
    }
  }

  void _cap(Canvas canvas) {
    canvas.drawPath(
      Path()
        ..moveTo(-16, 7)
        ..lineTo(-16, 19)
        ..quadraticBezierTo(0, 28, 16, 19)
        ..lineTo(16, 7)
        ..lineTo(0, 14)
        ..close(),
      _fill(const Color(0xFF312C78)),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, -14)
        ..lineTo(30, 0)
        ..lineTo(0, 14)
        ..lineTo(-30, 0)
        ..close(),
      _fill(_ink),
    );
    canvas.drawLine(const Offset(26, 2), const Offset(26, 19), _stroke(_gold, 2.5));
    canvas.drawCircle(const Offset(26, 21), 3.5, _fill(_gold));
  }

  void _atom(Canvas canvas) {
    final orbit = _stroke(Colors.white, 2.2);
    for (var i = 0; i < 3; i++) {
      canvas.save();
      canvas.rotate(i * math.pi / 3);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 34, height: 13), orbit);
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, 3.5, _fill(_mint));
  }

  void _flask(Canvas canvas) {
    final glass = Path()
      ..moveTo(-3, -18)
      ..lineTo(-3, -6)
      ..lineTo(-13, 12)
      ..quadraticBezierTo(-14, 17, -9, 17)
      ..lineTo(9, 17)
      ..quadraticBezierTo(14, 17, 13, 12)
      ..lineTo(3, -6)
      ..lineTo(3, -18);
    canvas.drawPath(glass, _fill(const Color(0x33FFFFFF)));
    canvas.drawPath(
      Path()
        ..moveTo(-9, 6)
        ..lineTo(-12, 12)
        ..quadraticBezierTo(-13, 15, -9, 15)
        ..lineTo(9, 15)
        ..quadraticBezierTo(13, 15, 12, 12)
        ..lineTo(9, 6)
        ..close(),
      _fill(AppColors.accentPink),
    );
    final outline = _stroke(Colors.white, 2.2);
    canvas.drawPath(glass, outline);
    canvas.drawLine(const Offset(-5, -18), const Offset(5, -18), outline);
  }

  void _pencil(Canvas canvas) {
    canvas.drawRect(const Rect.fromLTWH(-4, -17, 8, 24), _fill(_gold));
    canvas.drawPath(
      Path()
        ..moveTo(-4, 7)
        ..lineTo(0, 17)
        ..lineTo(4, 7)
        ..close(),
      _fill(const Color(0xFFFFE9C9)),
    );
    canvas.drawRect(const Rect.fromLTWH(-4, -22, 8, 5), _fill(AppColors.accentPink));
  }

  @override
  bool shouldRepaint(covariant _StudyBookPainter oldDelegate) => false;
}
