import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/models/app_models.dart';
import '../../core/utils/app_toast.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_fonts.dart';

/// «ختم التذكرة»: بعد نجاح الحجز تظهر تذكرة الدورة، وينزل عليها ختم بنفسجي «تم الحجز» مع رجّة وهزّة خفيفة.
///
/// تحلّ مكان تنبيه النجاح العلوي، وتُغلق وحدها بعد [autoClose] (أو بضغطة)، ثم يكمل الحجز انتقاله كما كان.
/// مع «تقليل الحركة» يبقى التنبيه العلوي القديم بلا أي حركة.
class BookingStampDialog extends StatefulWidget {
  const BookingStampDialog({super.key, required this.course});

  final CourseModel course;

  static const autoClose = Duration(milliseconds: 2300);
  static const _motion = Duration(milliseconds: 950);

  /// يعرض التذكرة وينتظر إغلاقها. بلا سياق أو مع «تقليل الحركة»: التنبيه العلوي كما كان.
  static Future<void> show(CourseModel course) async {
    final context = Get.overlayContext ?? Get.context;
    if (context == null || MediaQuery.maybeDisableAnimationsOf(context) == true) {
      AppToast.show('booking_success_title'.tr, 'booking_success_msg'.tr, kind: ToastKind.success);
      return;
    }
    await Get.dialog<void>(
      BookingStampDialog(course: course),
      barrierColor: const Color(0x7314122B),
      barrierDismissible: true,
      transitionDuration: const Duration(milliseconds: 220),
    );
  }

  @override
  State<BookingStampDialog> createState() => _BookingStampDialogState();
}

class _BookingStampDialogState extends State<BookingStampDialog> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: BookingStampDialog._motion);
  Timer? _close;
  bool _impact = false;

  // مراحل الحركة (من 0 إلى 1 على 950ms).
  static const _drop = Interval(0.30, 0.55, curve: Curves.easeInCubic);
  static const _shake = Interval(0.55, 0.80);
  static const _ink = Interval(0.55, 0.95, curve: Curves.easeOut);
  static const _message = Interval(0.70, 1.0, curve: Curves.easeOut);

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      if (!_impact && _c.value >= _drop.end) {
        _impact = true;
        HapticFeedback.mediumImpact();
      }
    });
    _c.forward();
    _close = Timer(BookingStampDialog.autoClose, _dismiss);
  }

  void _dismiss() {
    _close?.cancel();
    if (mounted && ModalRoute.of(context)?.isCurrent == true) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _close?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = math.min(330.0, MediaQuery.sizeOf(context).width - 48);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _dismiss,
      child: Center(
        child: Material(
          type: MaterialType.transparency,
          child: Semantics(
            liveRegion: true,
            label: '${'booking_success_title'.tr}. ${'booking_success_msg'.tr}',
            excludeSemantics: true,
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final shake = _shake.transform(_c.value);
                final dx = shake <= 0 || shake >= 1 ? 0.0 : 5 * math.sin(shake * math.pi * 7) * (1 - shake);
                return Transform.translate(
                  offset: Offset(dx, dx.abs() * 0.4),
                  child: SizedBox(width: width, child: _ticket(context)),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _ticket(BuildContext context) {
    final course = widget.course;
    final drop = _drop.transform(_c.value);
    final ink = _ink.transform(_c.value);
    final msg = _message.transform(_c.value);
    final stampVisible = _c.value >= _drop.begin;
    return DecoratedBox(
      decoration: const BoxDecoration(
        boxShadow: [BoxShadow(color: Color(0x2E3C32A0), blurRadius: 30, offset: Offset(0, 14))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // الرأس البنفسجي: الدورة والمعهد.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [AppColors.primary, AppColors.primaryLight]),
              borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  course.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: AppTextSize.xl,
                    fontWeight: FontWeight.w800,
                    height: 1.35,
                  ),
                ),
                if (course.institute.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    course.institute,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: AppTextSize.sm),
                  ),
                ],
              ],
            ),
          ),
          // الخط المتقطع بقصّتين جانبيتين، ثم الجزء الأبيض وعليه الختم.
          SizedBox(
            height: 22,
            width: double.infinity,
            child: CustomPaint(painter: _PerforationPainter()),
          ),
          Container(
            width: double.infinity,
            height: 150,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(AppRadius.lg)),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (ink > 0 && ink < 1)
                  Transform.rotate(
                    angle: -11 * math.pi / 180,
                    child: Transform.scale(
                      scale: 1 + 0.35 * ink,
                      child: Container(
                        width: 190,
                        height: 76,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: AppColors.primary.withValues(alpha: 0.18 * (1 - ink)),
                        ),
                      ),
                    ),
                  ),
                if (stampVisible)
                  Positioned(
                    top: 18,
                    child: Opacity(
                      opacity: (drop * 2.2).clamp(0.0, 0.92),
                      child: Transform.rotate(
                        angle: lerpDouble(-26, -11, drop)! * math.pi / 180,
                        child: Transform.scale(scale: lerpDouble(2.4, 1, drop)!, child: const _Stamp()),
                      ),
                    ),
                  ),
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 16,
                  child: Opacity(
                    opacity: msg,
                    child: Transform.translate(
                      offset: Offset(0, 8 * (1 - msg)),
                      child: Text(
                        'booking_success_msg'.tr,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: AppTextSize.sm, color: AppColors.textSecondary, height: 1.45),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// الختم: إطار مزدوج بنفسجي و«تم الحجز ✓».
class _Stamp extends StatelessWidget {
  const _Stamp();

  static const _ink = Color(0xFF5A50F0);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        border: Border.all(color: _ink, width: 3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: _ink, width: 1.4),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'booking_success_title'.tr,
              style: const TextStyle(color: _ink, fontSize: AppTextSize.xxl, fontWeight: FontWeight.w800, height: 1.2),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.check_rounded, color: _ink, size: 24),
          ],
        ),
      ),
    );
  }
}

/// شريط أبيض بين الجزأين: قصّتان نصف دائريتين على الحافتين وخط متقطع بينهما.
class _PerforationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const r = 11.0;
    final mid = size.height / 2;
    final body = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, mid - r)
      ..arcToPoint(Offset(size.width, mid + r), radius: const Radius.circular(r), clockwise: false)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..lineTo(0, mid + r)
      ..arcToPoint(Offset(0, mid - r), radius: const Radius.circular(r), clockwise: false)
      ..close();
    canvas.drawPath(body, Paint()..color = Colors.white);
    final dash = Paint()
      ..color = const Color(0xFFDCD9EE)
      ..strokeWidth = 2;
    for (var x = r + 6; x < size.width - r - 6; x += 10) {
      canvas.drawLine(Offset(x, mid), Offset(x + 5, mid), dash);
    }
  }

  @override
  bool shouldRepaint(_PerforationPainter oldDelegate) => false;
}
