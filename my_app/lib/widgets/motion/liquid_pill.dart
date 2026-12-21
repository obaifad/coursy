import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

/// المستطيل بين [from] و[to] عند [t] (0..1) بحركة «سائلة»: الحافة الأمامية تسبق والخلفية تلحق، فتتمطّط
/// الحبة في منتصف الطريق وتنضغط قليلاً عمودياً ثم تستقر بحجم الهدف.
Rect liquidRect(Rect from, Rect to, double t) {
  final p = t.clamp(0.0, 1.0);
  final lead = Curves.easeOutCubic.transform(p);
  final trail = Curves.easeInOutCubic.transform(((p - 0.12) / 0.88).clamp(0.0, 1.0));
  final towardRight = to.center.dx >= from.center.dx;
  final left = lerpDouble(from.left, to.left, towardRight ? trail : lead)!;
  final right = lerpDouble(from.right, to.right, towardRight ? lead : trail)!;
  final top = lerpDouble(from.top, to.top, lead)!;
  final bottom = lerpDouble(from.bottom, to.bottom, lead)!;
  final restWidth = lerpDouble(from.width, to.width, lead)!;
  final squish = math.min(((right - left) - restWidth).abs() * 0.06, (bottom - top) * 0.12);
  return Rect.fromLTRB(left, top + squish, right, bottom - squish);
}

/// يرسم الحبة المتحركة (لون أو تدرج) بزوايا [radius]؛ نصف الارتفاع على الأكثر.
class LiquidPillPainter extends CustomPainter {
  LiquidPillPainter({required this.rect, this.color, this.gradient, required this.radius});

  final Rect? rect;
  final Color? color;
  final Gradient? gradient;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final r = rect;
    if (r == null || r.width < 1 || r.height < 1) return;
    final paint = Paint()..isAntiAlias = true;
    if (gradient != null) {
      paint.shader = gradient!.createShader(r);
    } else {
      paint.color = color ?? const Color(0xFF6C63FF);
    }
    canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(math.min(radius, r.height / 2))), paint);
  }

  @override
  bool shouldRepaint(LiquidPillPainter old) =>
      old.rect != rect || old.color != color || old.gradient != gradient || old.radius != radius;
}
