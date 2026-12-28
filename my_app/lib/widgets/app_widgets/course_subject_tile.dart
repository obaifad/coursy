part of '../app_widgets.dart';

/// لون المادة: تدرّج اللوحة من [light] إلى [dark]؛ [dark] يصلح نصاً على الأبيض (تباين ≥ 4.5).
({Color light, Color dark}) courseSubjectColors(CourseSubject subject) => switch (subject) {
  CourseSubject.math => (light: const Color(0xFF3B82F6), dark: const Color(0xFF1D4FB8)),
  CourseSubject.physics => (light: const Color(0xFF6C63FF), dark: const Color(0xFF4A3FC4)),
  CourseSubject.chemistry => (light: const Color(0xFF14A38B), dark: const Color(0xFF0B6E66)),
  CourseSubject.physicsChemistry => (light: const Color(0xFF6C63FF), dark: const Color(0xFF0B6E66)),
  CourseSubject.science => (light: const Color(0xFF4CAF6A), dark: const Color(0xFF26733F)),
  CourseSubject.arabic => (light: const Color(0xFFF2A33A), dark: const Color(0xFFA85508)),
  CourseSubject.english => (light: const Color(0xFFEC6A5E), dark: const Color(0xFFB83244)),
  CourseSubject.french => (light: const Color(0xFF5B8DEF), dark: const Color(0xFF3A3F9E)),
  CourseSubject.german => (light: const Color(0xFF6B7280), dark: const Color(0xFF2B2F3A)),
  CourseSubject.languages => (light: const Color(0xFFFB7185), dark: const Color(0xFF9D2F6B)),
  CourseSubject.religion => (light: const Color(0xFF2FA58A), dark: const Color(0xFF14594F)),
  CourseSubject.history => (light: const Color(0xFFB98050), dark: const Color(0xFF7A4522)),
  CourseSubject.geography => (light: const Color(0xFF22A6C9), dark: const Color(0xFF0B5F80)),
  CourseSubject.social => (light: const Color(0xFFD98A3D), dark: const Color(0xFF8F4A1C)),
  CourseSubject.civics => (light: const Color(0xFFDC5A5A), dark: const Color(0xFF8E2430)),
  CourseSubject.philosophy => (light: const Color(0xFFA66BD9), dark: const Color(0xFF6A329B)),
  CourseSubject.computer => (light: const Color(0xFF3E6A9E), dark: const Color(0xFF14304F)),
  CourseSubject.design => (light: const Color(0xFFEC4899), dark: const Color(0xFF9B2C86)),
  CourseSubject.business => (light: const Color(0xFF2B95C9), dark: const Color(0xFF1C4E86)),
  CourseSubject.medicine => (light: const Color(0xFFEF6A86), dark: const Color(0xFFAD2450)),
  CourseSubject.engineering => (light: const Color(0xFF5E8296), dark: const Color(0xFF2F4B5B)),
  CourseSubject.art => (light: const Color(0xFFF0803C), dark: const Color(0xFFAD3F1C)),
  CourseSubject.music => (light: const Color(0xFFC25BC9), dark: const Color(0xFF7A2C8C)),
  CourseSubject.sport => (light: const Color(0xFF5FA83A), dark: const Color(0xFF356B1C)),
  CourseSubject.skills => (light: const Color(0xFFE39A2D), dark: const Color(0xFF94560B)),
  // عرض كامل لا مادة: كحلي ورمز ذهبي، بعيداً عن بنفسجي الفيزياء والرأس.
  CourseSubject.all => (light: const Color(0xFF2C4480), dark: const Color(0xFF14213D)),
  CourseSubject.general => (light: AppColors.primaryLight, dark: AppColors.primaryInk),
};

/// خلفية رأس بلون المادة: من الغامق إلى أفتح منه قليلاً، ويبقى النص الأبيض مقروءاً فوقها في كل المواد.
LinearGradient courseSubjectHeaderGradient(CourseSubject subject) {
  final colors = courseSubjectColors(subject);
  return LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [colors.dark, Color.lerp(colors.dark, colors.light, 0.15)!],
  );
}

CourseSubject courseSubject(CourseModel course) =>
    courseSubjectOf(titleAr: course.titleAr, titleEn: course.titleEn, category: course.categoryName);

/// لوحة المادة في بطاقة الدورة: تدرّج بلونها ورمزها الأبيض. مرسومة في التطبيق — لا صورة ولا انتظار.
class CourseSubjectTile extends StatelessWidget {
  const CourseSubjectTile({super.key, required this.subject, this.category});

  final CourseSubject subject;

  /// لرمز المادة غير المعروفة.
  final String? category;

  /// ذهبي دورات «كامل المواد»: الرمز وخط رفيع على حافة اللوحة.
  static const Color gold = Color(0xFFF6C453);

  @override
  Widget build(BuildContext context) {
    // أثناء التحميل لا مادة بعد: لوحة محايدة بدل لون يتبدّل عند وصول الدورات.
    if (Skeletonizer.maybeOf(context)?.enabled ?? false) return const ColoredBox(color: CourseListCard.lavender);
    final colors = courseSubjectColors(subject);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors.light, colors.dark],
          ),
        ),
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              const PositionedDirectional(top: -44, end: -40, child: _SoftCircle(size: 110, alpha: 0.13)),
              const PositionedDirectional(bottom: -28, start: -22, child: _SoftCircle(size: 74, alpha: 0.12)),
              if (subject == CourseSubject.all)
                const PositionedDirectional(top: 0, bottom: 0, end: 0, width: 3, child: ColoredBox(color: gold)),
              Center(
                child: CourseSubjectSymbol(subject: subject, category: category),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// رمز المادة الأبيض (60×60): على لوحة الدورة، وباهتاً في رأس صفحة الأستاذ.
class CourseSubjectSymbol extends StatelessWidget {
  const CourseSubjectSymbol({super.key, required this.subject, this.category});

  final CourseSubject subject;

  /// لرمز المادة غير المعروفة.
  final String? category;

  @override
  Widget build(BuildContext context) => SizedBox(width: 60, height: 60, child: _symbol());

  Widget _symbol() {
    Widget icon(IconData data, [Color color = Colors.white]) => Icon(data, size: 46, color: color);
    Widget glyph(String text, {double size = 42}) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        textScaler: TextScaler.noScaling,
        style: AppFonts.tajawal(fontSize: size, fontWeight: FontWeight.w900, height: 1.2, color: Colors.white),
      ),
    );
    return switch (subject) {
      CourseSubject.math => const CustomPaint(painter: _RootPainter()),
      CourseSubject.physics || CourseSubject.physicsChemistry => const CustomPaint(painter: _AtomPainter()),
      CourseSubject.chemistry => icon(Icons.science_outlined),
      CourseSubject.science => icon(Icons.eco_outlined),
      CourseSubject.arabic => glyph('ض', size: 50),
      CourseSubject.english => glyph('Aa'),
      CourseSubject.french => glyph('Fr'),
      CourseSubject.german => glyph('De'),
      CourseSubject.languages => icon(Icons.translate_rounded),
      CourseSubject.religion => icon(Icons.auto_stories_outlined),
      CourseSubject.history => icon(Icons.history_edu_rounded),
      CourseSubject.geography => icon(Icons.public_rounded),
      CourseSubject.social => icon(Icons.map_outlined),
      CourseSubject.civics => icon(Icons.flag_outlined),
      CourseSubject.philosophy => icon(Icons.psychology_outlined),
      CourseSubject.computer => icon(Icons.code_rounded),
      CourseSubject.design => icon(Icons.palette_outlined),
      CourseSubject.business => icon(Icons.trending_up_rounded),
      CourseSubject.medicine => icon(Icons.medical_services_outlined),
      CourseSubject.engineering => icon(Icons.architecture_rounded),
      CourseSubject.art => icon(Icons.brush_outlined),
      CourseSubject.music => icon(Icons.music_note_rounded),
      CourseSubject.sport => icon(Icons.sports_soccer_rounded),
      CourseSubject.skills => icon(Icons.record_voice_over_outlined),
      CourseSubject.all => icon(Icons.library_books_outlined, CourseSubjectTile.gold),
      CourseSubject.general => icon(courseCategoryIcon(category, rounded: true)),
    };
  }
}

Paint _stroke(double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..color = Colors.white;

/// √x مرسومة: علامة الجذر ليست في خط التطبيق.
class _RootPainter extends CustomPainter {
  const _RootPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 60);
    canvas.drawPath(
      Path()
        ..moveTo(6, 34)
        ..lineTo(12, 31)
        ..lineTo(20, 47)
        ..lineTo(29, 14)
        ..lineTo(54, 14),
      _stroke(4.4),
    );
    canvas
      ..drawLine(const Offset(33, 27), const Offset(48, 46), _stroke(4.8))
      ..drawLine(const Offset(48, 27), const Offset(33, 46), _stroke(4.8));
  }

  @override
  bool shouldRepaint(_RootPainter oldDelegate) => false;
}

class _AtomPainter extends CustomPainter {
  const _AtomPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width / 60);
    final orbit = Rect.fromCenter(center: Offset.zero, width: 50, height: 20);
    for (var i = 0; i < 3; i++) {
      canvas
        ..drawOval(orbit, _stroke(2.8))
        ..rotate(3.14159265 / 3);
    }
    canvas.drawCircle(Offset.zero, 3.8, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_AtomPainter oldDelegate) => false;
}
