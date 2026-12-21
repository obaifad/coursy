import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// يحدّد «دفعة» دخول متتابع لقائمة: البطاقات التي تُبنى في أول [StaggerGroup.window] من عمر المجموعة
/// تدخل بالتتابع، وما يُبنى بعدها (تمرير، تحميل المزيد، رجوع بالتمرير لأعلى) يظهر مباشرة بلا حركة.
///
/// لإعادة الدخول (تغيير فلتر مثلاً) أعطِ المجموعة مفتاحاً جديداً فتُبنى من جديد.
class StaggerGroup extends StatefulWidget {
  const StaggerGroup({super.key, required this.child});

  final Widget child;

  /// بعد هذه المدة لا تتحرك البطاقات الجديدة.
  static const Duration window = Duration(milliseconds: 700);

  @override
  State<StaggerGroup> createState() => _StaggerGroupState();
}

class _StaggerGroupState extends State<StaggerGroup> {
  // وقت الإطار لا الساعة: يتبع الإطارات (وزمن الاختبارات المزيّف).
  late final Duration _born = SchedulerBinding.instance.currentFrameTimeStamp;

  bool get fresh => SchedulerBinding.instance.currentFrameTimeStamp - _born < StaggerGroup.window;

  @override
  void initState() {
    super.initState();
    _born;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// بطاقة تدخل من تحت بتلاشٍ، متأخرة حسب ترتيبها. خارج [StaggerGroup] أو بعد نافذتها أو مع «تقليل الحركة»
/// تظهر كما هي.
class StaggerEntrance extends StatefulWidget {
  const StaggerEntrance({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  /// أول هذا العدد فقط يتحرك؛ الباقي تحت الشاشة أصلاً.
  static const int maxAnimated = 8;
  static const Duration step = Duration(milliseconds: 55);
  static const Duration motion = Duration(milliseconds: 380);
  static const double rise = 20;

  @override
  State<StaggerEntrance> createState() => _StaggerEntranceState();
}

class _StaggerEntranceState extends State<StaggerEntrance> with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _curve;
  bool _decided = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decided) return;
    _decided = true;
    final group = context.findAncestorStateOfType<_StaggerGroupState>();
    final animate =
        group != null &&
        group.fresh &&
        widget.index < StaggerEntrance.maxAnimated &&
        !MediaQuery.disableAnimationsOf(context);
    if (!animate) return;
    final delay = StaggerEntrance.step * widget.index;
    final total = delay + StaggerEntrance.motion;
    final controller = AnimationController(vsync: this, duration: total);
    _controller = controller;
    _curve = CurvedAnimation(
      parent: controller,
      curve: Interval(delay.inMicroseconds / total.inMicroseconds, 1, curve: Curves.easeOutCubic),
    );
    // عند الانتهاء تُزال طبقة الشفافية فلا تبقى كلفة على البطاقة.
    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) setState(() {});
    });
    controller.forward();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = _curve;
    if (curve == null || _controller!.isCompleted) return widget.child;
    return AnimatedBuilder(
      animation: curve,
      builder: (context, child) {
        final v = curve.value;
        return Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, StaggerEntrance.rise * (1 - v)), child: child),
        );
      },
      child: widget.child,
    );
  }
}
