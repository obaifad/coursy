import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';

import '../app_widgets.dart' show AppNetworkImage;

/// «البوستر الطاير»: صورة الدورة تنتقل من البطاقة المضغوطة إلى رأس صفحة الدورة، وترجع عند الرجوع.
///
/// نفس الدورة قد تظهر في أكثر من قائمة بالشاشة نفسها (الرئيسية)، وFlutter يرفض بطلين بنفس الوسم في الشاشة.
/// لذلك وسم البطاقة لا يعمل إلا للبطاقة التي ضُغطت للتو ([active])، والباقي داخل [HeroMode] معطّل — الشجرة
/// لا تتغيّر (لا تُعاد تهيئة الصورة) بل يتبدّل التفعيل فقط.
class CoursePosterHero extends StatefulWidget {
  const CoursePosterHero({
    super.key,
    required this.courseId,
    required this.onTap,
    required this.builder,
    this.crossfade = false,
  });

  final int courseId;
  final VoidCallback? onTap;

  /// ما في البطاقة ليس الصورة نفسها (لوحة المادة): يتلاشى إلى الملصق أثناء الطيران بدل أن يُستبدل فجأة.
  final bool crossfade;

  /// يبني البطاقة: [onTap] بديل الضغط الأصلي، و[poster] يلفّ صورة البطاقة بالبطل.
  final Widget Function(BuildContext context, VoidCallback? onTap, Widget Function(Widget image, String? url) poster)
  builder;

  /// البطاقة صاحبة البطل الآن (آخر بطاقة ضُغطت).
  static final ValueNotifier<Object?> active = ValueNotifier<Object?>(null);

  static Object tagFor(int courseId) => _PosterTag(courseId);

  /// غلاف صفحة الدورة: هدف الطيران. [child] هو الغلاف نفسه (contain + تمويه).
  static Widget destination({required int courseId, required String? url, required Widget child}) {
    if (url == null) return child;
    return Hero(
      tag: tagFor(courseId),
      flightShuttleBuilder: _shuttle,
      child: _PosterUrl(url: url, child: child),
    );
  }

  @override
  State<CoursePosterHero> createState() => _CoursePosterHeroState();
}

class _CoursePosterHeroState extends State<CoursePosterHero> {
  void _tap() {
    final onTap = widget.onTap;
    if (onTap == null) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      onTap();
      return;
    }
    // يكفي التفعيل قبل الفتح مباشرة: Flutter يجمع الأبطال بعد أول إطار للصفحة الجديدة، والبطاقة تُبنى من
    // جديد في الإطار نفسه.
    CoursePosterHero.active.value = this;
    onTap();
  }

  @override
  void dispose() {
    if (identical(CoursePosterHero.active.value, this)) CoursePosterHero.active.value = null;
    super.dispose();
  }

  Widget _poster(Widget image, String? url) {
    if (url == null) return image;
    return ValueListenableBuilder<Object?>(
      valueListenable: CoursePosterHero.active,
      child: Hero(
        tag: CoursePosterHero.tagFor(widget.courseId),
        flightShuttleBuilder: _shuttle,
        child: _PosterUrl(url: url, crossfade: widget.crossfade, child: image),
      ),
      builder: (context, owner, hero) => HeroMode(enabled: identical(owner, this), child: hero!),
    );
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.onTap == null ? null : _tap, _poster);
}

@immutable
class _PosterTag {
  const _PosterTag(this.courseId);
  final int courseId;

  @override
  bool operator ==(Object other) => other is _PosterTag && other.courseId == courseId;

  @override
  int get hashCode => Object.hash(_PosterTag, courseId);
}

/// يحمل رابط الصورة لشكل الطيران (الصورة نفسها من الذاكرة المؤقتة: لا تحميل أثناء الحركة).
class _PosterUrl extends StatelessWidget {
  const _PosterUrl({required this.url, required this.child, this.crossfade = false});
  final String url;
  final bool crossfade;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// أثناء الطيران: الصورة تنتقل من «تملأ البطاقة» (cover) إلى «كاملة فوق نسخة مموّهة» (contain) كما في صفحة
/// الدورة، فلا قفزة عند الوصول. [animation] = 0 على البطاقة و1 على صفحة الدورة، بالاتجاهين.
Widget _shuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
) {
  String? urlOf(BuildContext c) {
    final child = (c.widget as Hero).child;
    return child is _PosterUrl ? child.url : null;
  }

  Widget? tileOf(BuildContext c) {
    final child = (c.widget as Hero).child;
    return child is _PosterUrl && child.crossfade ? child.child : null;
  }

  final tile = tileOf(fromHeroContext) ?? tileOf(toHeroContext);
  final url = urlOf(fromHeroContext) ?? urlOf(toHeroContext);
  if (url == null) return (toHeroContext.widget as Hero).child;
  return AnimatedBuilder(
    animation: animation,
    builder: (context, _) {
      final t = Curves.easeInOut.transform(animation.value.clamp(0.0, 1.0));
      return ClipRRect(
        borderRadius: BorderRadius.circular(lerpDouble(tile == null ? 12 : 0, 0, t)!),
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth, h = c.maxHeight;
            return Stack(
              fit: StackFit.expand,
              children: [
                Opacity(
                  opacity: t,
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 12, sigmaY: 12, tileMode: TileMode.decal),
                    child: AppNetworkImage(url: url, width: w, height: h, fit: BoxFit.cover, ignorePointer: true),
                  ),
                ),
                Opacity(
                  opacity: 1 - t,
                  child: tile ?? AppNetworkImage(url: url, width: w, height: h, fit: BoxFit.cover, ignorePointer: true),
                ),
                Opacity(
                  opacity: t,
                  child: AppNetworkImage(url: url, width: w, height: h, fit: BoxFit.contain, ignorePointer: true),
                ),
              ],
            );
          },
        ),
      );
    },
  );
}
