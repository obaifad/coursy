import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

/// «رسم بالطبشورة» للشاشات الفاضية: الرسمة تنرسم خطاً بخط بيد مرسومة مرة واحدة عند ظهور الشاشة.
///
/// المفضلة (قلب) والبحث (عدسة وعلامة استفهام) لهما رسمتهما؛ باقي الأيقونات تُحاط بدائرة مرسومة باليد ثم
/// تظهر الأيقونة داخلها. مع «تقليل الحركة» تظهر الرسمة كاملة فوراً.
class ChalkSketch extends StatefulWidget {
  const ChalkSketch({
    super.key,
    required this.icon,
    required this.size,
    required this.color,
    required this.background,
    this.iconSize,
  });

  final IconData icon;
  final double size;
  final Color color;
  final Color background;
  final double? iconSize;

  static const duration = Duration(milliseconds: 1500);

  @override
  State<ChalkSketch> createState() => _ChalkSketchState();
}

enum _Kind { heart, search, generic }

class _ChalkSketchState extends State<ChalkSketch> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: ChalkSketch.duration);
  bool _started = false;

  _Kind get _kind {
    final i = widget.icon;
    if (i == Icons.favorite_border_rounded || i == Icons.favorite_rounded || i == Icons.favorite_outline) {
      return _Kind.heart;
    }
    if (i == Icons.search_off_rounded || i == Icons.search_rounded || i == Icons.manage_search_rounded) {
      return _Kind.search;
    }
    return _Kind.generic;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kind = _kind;
    final s = widget.size;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: s,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              final bg = Curves.easeOut.transform((t / 0.3).clamp(0.0, 1.0));
              final icon = Curves.easeOutBack.transform(((t - 0.5) / 0.35).clamp(0.0, 1.0));
              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Transform.scale(
                    scale: 0.85 + 0.15 * bg,
                    child: Opacity(
                      opacity: bg,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: widget.background, shape: BoxShape.circle),
                        child: SizedBox.square(dimension: s),
                      ),
                    ),
                  ),
                  if (kind == _Kind.generic)
                    Opacity(
                      opacity: icon.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.6 + 0.4 * icon,
                        child: Icon(widget.icon, size: widget.iconSize ?? s * 0.5, color: widget.color),
                      ),
                    ),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _ChalkPainter(kind: kind, t: t, color: widget.color),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// خط مرسوم باليد: [path] بوحدات 0..100 يُرسم من [start] حتى [end] من وقت الحركة.
class _Stroke {
  const _Stroke(this.path, this.start, this.end, this.width, {this.opacity = 1});
  final Path path;
  final double start;
  final double end;
  final double width;
  final double opacity;
}

class _ChalkPainter extends CustomPainter {
  _ChalkPainter({required this.kind, required this.t, required this.color});

  final _Kind kind;
  final double t;
  final Color color;

  static Path _line(double x1, double y1, double x2, double y2) => Path()
    ..moveTo(x1, y1)
    ..lineTo(x2, y2);

  /// دائرة غير كاملة الاستدارة تتجاوز بدايتها قليلاً، كما تُرسم باليد.
  static Path _handCircle(double cx, double cy, double r) {
    final p = Path();
    const steps = 72;
    for (var i = 0; i <= steps; i++) {
      final a = -1.9 + i / steps * (2 * math.pi + 0.45);
      final rr = r * (1 + 0.035 * math.sin(3 * a + 0.6) + 0.012 * i / steps);
      final pt = Offset(cx + math.cos(a) * rr, cy + math.sin(a) * rr);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p;
  }

  List<_Stroke> get _strokes {
    switch (kind) {
      case _Kind.heart:
        return [
          _Stroke(
            Path()
              ..moveTo(50, 80)
              ..cubicTo(31, 67, 15, 55, 17, 37)
              ..cubicTo(19, 23, 37, 18, 50, 33)
              ..cubicTo(63, 18, 81, 23, 83, 37)
              ..cubicTo(85, 55, 69, 67, 50, 80)
              ..close(),
            0.12,
            0.72,
            3.4,
          ),
          _Stroke(
            Path()
              ..moveTo(51.5, 77)
              ..cubicTo(34, 65, 20, 54, 21, 38)
              ..cubicTo(22.5, 27, 37, 23, 49, 35.5),
            0.4,
            0.82,
            1.5,
            opacity: 0.45,
          ),
          _Stroke(
            Path()
              ..moveTo(31, 41)
              ..cubicTo(32, 34, 36.5, 30.5, 42, 30.5),
            0.72,
            0.84,
            2.8,
          ),
          _Stroke(_line(84, 16, 90, 10), 0.82, 0.9, 2.8),
          _Stroke(_line(88, 23, 96, 22), 0.86, 0.94, 2.8),
          _Stroke(_line(77, 12, 78, 4), 0.9, 0.98, 2.8),
        ];
      case _Kind.search:
        return [
          _Stroke(_handCircle(45, 44, 24), 0.12, 0.6, 3.4),
          _Stroke(_line(62, 62, 82, 82), 0.58, 0.72, 6),
          _Stroke(
            Path()
              ..moveTo(37.5, 37)
              ..cubicTo(37.5, 28, 52.5, 28, 52.5, 37)
              ..cubicTo(52.5, 43.5, 45, 43.5, 45, 50),
            0.7,
            0.9,
            3.2,
          ),
          _Stroke(_line(45, 56.5, 45, 57), 0.92, 0.96, 5),
        ];
      case _Kind.generic:
        return [_Stroke(_handCircle(50, 50, 44), 0.08, 0.62, 2.6)];
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final k = size.width / 100;
    canvas.save();
    canvas.scale(k);
    for (final s in _strokes) {
      final p = ((t - s.start) / (s.end - s.start)).clamp(0.0, 1.0);
      if (p <= 0) continue;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = s.width
        ..color = color.withValues(alpha: color.a * s.opacity);
      final e = Curves.easeInOut.transform(p);
      if (e >= 1) {
        canvas.drawPath(s.path, paint);
        continue;
      }
      for (final PathMetric m in s.path.computeMetrics()) {
        canvas.drawPath(m.extractPath(0, m.length * e), paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ChalkPainter old) => old.t != t || old.kind != kind || old.color != color;
}
