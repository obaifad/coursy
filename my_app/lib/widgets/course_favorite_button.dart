import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import '../core/navigation/route_motion_builder.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../core/services/favorites_service.dart';
import '../core/storage/token_storage.dart';
import '../theme/app_colors.dart';

/// زر المفضلة الموحّد للدورات: دائرة زجاجية صغيرة على زاوية الصورة، وقلب ينبض عند الإضافة.
///
/// الحالة من [FavoritesService] مباشرة: تتغيّر فوراً في كل الشاشات مع الضغطة، والخدمة ترسل الطلب وتحفظ آخر
/// رغبة إن ضُغط ثانية أثناءه (لا تُهمل الضغطات). مساحة اللمس 48×48 مهما صغرت الدائرة. بلا [FavoritesService]
/// مسجّل (اختبارات البطاقة وحدها) لا يُرسم شيء.
class CourseFavoriteButton extends StatefulWidget {
  const CourseFavoriteButton({
    super.key,
    required this.courseId,
    this.diameter = 34,
    this.blurBackground = false,
    this.dark = false,
    this.plain = false,
    this.onPressed,
  });

  final int courseId;

  /// قطر الدائرة المرئية.
  final double diameter;

  /// تمويه ما خلف الدائرة (زجاج حقيقي). مكلف داخل الشبكات أثناء التمرير — لصفحة الدورة فقط.
  final bool blurBackground;

  /// دائرة زجاجية داكنة بحافة فاتحة وقلب أبيض (فوق الأغلفة الداكنة كبطاقة Aurora)؛ عند الإضافة تصبح
  /// بيضاء بقلب أحمر.
  final bool dark;

  /// قلب بلا دائرة (فوق بطاقة بيضاء): حدّ رمادي داكن، ويمتلئ بالأحمر عند الإضافة.
  final bool plain;

  /// بديل للتبديل الافتراضي (شاشة المفضلة: إزالة مع تلاشٍ وتراجع).
  final Future<void> Function()? onPressed;

  /// مساحة اللمس (أقل حد في إرشادات Android) مهما صغرت الدائرة.
  static const tapTarget = 48.0;

  @override
  State<CourseFavoriteButton> createState() => _CourseFavoriteButtonState();
}

class _CourseFavoriteButtonState extends State<CourseFavoriteButton> with SingleTickerProviderStateMixin {
  // يُنشأ في initState لا عند أول استعمال: بطاقة لم يُرسم قلبها بعد كانت تنشئه لأول مرة داخل dispose،
  // فيبحث الـ Ticker عن TickerMode في شجرة معطّلة (assertion «Looking up a deactivated widget's ancestor»).
  late final AnimationController _pulse;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    // 600ms: النبضة بأول 450 (كما كانت)، والنقاط تكمل حتى 600.
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _scale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.3).chain(CurveTween(curve: Curves.easeOut)), weight: 30),
      TweenSequenceItem(tween: Tween(begin: 1.3, end: 0.92).chain(CurveTween(curve: Curves.easeInOut)), weight: 22.5),
      TweenSequenceItem(tween: Tween(begin: 0.92, end: 1.0).chain(CurveTween(curve: Curves.easeOut)), weight: 22.5),
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 25),
    ]).animate(_pulse);
  }

  /// نافذة الدخول مفتوحة (للضيف): ضغطة ثانية لا تفتح نافذة أخرى.
  bool _awaitingLogin = false;

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _toggle(FavoritesService service) async {
    final loggedIn = Get.isRegistered<TokenStorage>() && Get.find<TokenStorage>().isLoggedIn;
    Future<void> run() => widget.onPressed != null ? widget.onPressed!() : service.toggleCourse(widget.courseId);

    if (!loggedIn) {
      // الضيف يرى نافذة الدخول أولاً — لا نقلب القلب قبلها؛ إن سجّل دخوله تقلبه الخدمة.
      if (_awaitingLogin) return;
      setState(() => _awaitingLogin = true);
      try {
        await run();
      } finally {
        if (mounted) setState(() => _awaitingLogin = false);
      }
      return;
    }

    if (service.isCourseFavorite(widget.courseId)) {
      HapticFeedback.selectionClick();
    } else {
      HapticFeedback.lightImpact();
      if (!MediaQuery.disableAnimationsOf(context)) _pulse.forward(from: 0);
    }
    // لا ننتظر الخادم: القلب تغيّر مع الضغطة، والفشل يرجعه برسالة من الخدمة.
    unawaited(run().catchError((Object _) {}));
  }

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<FavoritesService>()) return const SizedBox.shrink();
    final service = Get.find<FavoritesService>();
    return Obx(() {
      final isFavorite = service.isCourseFavorite(widget.courseId);
      final label = isFavorite ? 'favorite_remove'.tr : 'favorite_add'.tr;
      final iconSize = widget.diameter * 0.53;
      // عقدة مستقلة (container) لها نقرها: excludeSemantics يُسقط نقر GestureDetector، وبلا container يُدمج
      // اسم الزر في عنصر البطاقة فلا يُفعَّل من TalkBack إلا فتح الدورة.
      return Semantics(
        container: true,
        button: true,
        toggled: isFavorite,
        label: label,
        onTap: () => _toggle(service),
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _toggle(service),
            child: SizedBox.square(
              dimension: CourseFavoriteButton.tapTarget,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  // انفجار الإضافة: حلقة و8 نقاط حول القلب، تُرسم فقط أثناء الحركة (طبقة رسم مستقلة).
                  Positioned.fill(
                    child: IgnorePointer(child: CustomPaint(painter: _HeartBurstPainter(_pulse, widget.diameter))),
                  ),
                  ScaleTransition(
                    scale: _scale,
                    child: widget.plain
                        ? SizedBox.square(
                            dimension: widget.diameter,
                            child: Center(
                              child: Icon(
                                isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                size: widget.diameter * 0.78,
                                color: isFavorite ? AppColors.danger : AppColors.textSecondary,
                              ),
                            ),
                          )
                        : _GlassCircle(
                            diameter: widget.diameter,
                            blur: widget.blurBackground,
                            dark: widget.dark,
                            active: isFavorite,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                              child: Icon(
                                isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                key: ValueKey(isFavorite),
                                size: iconSize,
                                color: isFavorite
                                    ? AppColors.danger
                                    : (widget.dark ? Colors.white : AppColors.textPrimary),
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// دائرة بيضاء نصف شفافة بحافة لامعة وظل خفيف — تبقى مقروءة فوق الصور الفاتحة والداكنة.
class _GlassCircle extends StatelessWidget {
  const _GlassCircle({
    required this.diameter,
    required this.blur,
    required this.child,
    this.dark = false,
    this.active = false,
  });

  final double diameter;
  final bool blur;
  final Widget child;
  final bool dark;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final fill = dark
        ? AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? Colors.white : const Color(0xFF0F0C28).withValues(alpha: 0.45),
              border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
            ),
            child: Center(child: child),
          )
        : DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [
                  Colors.white.withValues(alpha: blur ? 0.78 : 0.92),
                  Colors.white.withValues(alpha: blur ? 0.58 : 0.8),
                ],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 1),
            ),
            child: Center(child: child),
          );
    return DecoratedBox(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: SizedBox.square(
        dimension: diameter,
        // التمويه الحقيقي يُوقَف أثناء حركة الانتقال (فوق غلاف يتلاشى مع الصفحة كان يُرسم في كل إطار).
        child: blur
            ? RouteMotionBuilder(
                builder: (context, inMotion) => inMotion
                    ? fill
                    : ClipOval(
                        child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10), child: fill),
                      ),
              )
            : fill,
      ),
    );
  }
}

/// حلقة بنفسجية تتّسع وتختفي، و8 نقاط بنفسجية ووردية تطير للخارج وتصغر. لا شيء خارج الحركة.
class _HeartBurstPainter extends CustomPainter {
  _HeartBurstPainter(this.animation, this.diameter) : super(repaint: animation);

  final Animation<double> animation;
  final double diameter;

  static const _violet = Color(0xFF6C63FF);
  static const _pink = Color(0xFFFF5C8A);

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    if (t <= 0 || t >= 1 || animation.status == AnimationStatus.reverse) return;
    final c = size.center(Offset.zero);
    final d = diameter;

    final ring = (t / 0.5).clamp(0.0, 1.0);
    if (ring < 1) {
      final e = Curves.easeOut.transform(ring);
      canvas.drawCircle(
        c,
        d * (0.35 + 0.5 * e),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = d * 0.2 * (1 - e)
          ..color = _violet.withValues(alpha: 0.9 * (1 - ring)),
      );
    }

    final dots = ((t - 0.12) / 0.78).clamp(0.0, 1.0);
    if (dots > 0 && dots < 1) {
      final e = Curves.easeOut.transform(dots);
      final paint = Paint();
      for (var k = 0; k < 8; k++) {
        final a = k * math.pi / 4 + math.pi / 8;
        final r = d * (0.45 + 0.42 * e);
        paint.color = (k.isEven ? _violet : _pink).withValues(alpha: 1 - dots * 0.4);
        canvas.drawCircle(c + Offset(math.cos(a) * r, math.sin(a) * r), d * 0.09 * (1 - dots) + 0.4, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_HeartBurstPainter old) => old.diameter != diameter || old.animation != animation;
}
