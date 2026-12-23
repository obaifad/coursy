import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../../core/models/app_models.dart';
import '../../../core/models/json_helpers.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../widgets/app_widgets.dart';
import '../../../widgets/clipped_text.dart';

/// بانر الدورات المميزة في الرئيسية: ملصق الدورة كاملاً بلا شيء فوقه سوى الخصم (إن وُجد)، وعلى حافته السفلى
/// كبسولة بيضاء فيها التاريخ الأهم ([courseBannerDate]) وزر «التفاصيل». البطاقات الجانبية أصغر (92%) وباهتة
/// ويظهر طرفاها. تمرير تلقائي كل [interval] يتوقف عند اللمس، ومؤشر كبسولة تنزلق بين النقاط.
class FeaturedCourseCarousel extends StatefulWidget {
  const FeaturedCourseCarousel({
    super.key,
    required this.courses,
    this.onOpenCourse,
    this.interval = const Duration(seconds: 5),
  });

  final List<CourseModel> courses;

  /// يُستدعى عند الضغط على البطاقة أو زرّها. الافتراضي: صفحة تفاصيل الدورة.
  final ValueChanged<CourseModel>? onOpenCourse;
  final Duration interval;

  static const _transition = Duration(milliseconds: 700);
  static const _viewportFraction = 0.84;

  /// ملصقات الدورات 16:10. على الأجهزة اللوحية يُحدّ الارتفاع حتى لا يملأ البانر الشاشة.
  static const _posterRatio = 1.6;
  static const _posterMaxHeight = 300.0;

  /// الكبسولة: ارتفاعها، والجزء النازل منها تحت الملصق.
  static const _capsuleHeight = 48.0;
  static const _capsuleOverhang = 38.0;
  static const _maxTextScale = 1.2;

  /// فراغ 8px بين البطاقات (4 من كل جهة)، ومساحة فوقها وتحتها لظلّها.
  static const _pagePadH = 4.0;
  static const _pagePadTop = 10.0;
  static const _pagePadBottom = 16.0;

  static double _textScaleOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1).clamp(1.0, _maxTextScale);

  static double _overhangOf(BuildContext context) => _capsuleOverhang * _textScaleOf(context);

  /// ارتفاع الشريحة: الملصق والجزء النازل من الكبسولة.
  static double _cardHeightOf(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width * _viewportFraction - _pagePadH * 2;
    return (width / _posterRatio).clamp(0.0, _posterMaxHeight) + _overhangOf(context);
  }

  /// البطاقات الجانبية: حجمها وشفافيتها عند ابتعادها شريحة كاملة عن المنتصف.
  static const _sideScale = 0.92;
  static const _sideOpacity = 0.55;

  /// الفراغ تحت الشرائح ومؤشرها قبل عنوان القسم التالي. كان 22 كغيره من الأقسام، ومع هامش المؤشر وأعلى
  /// العنوان صار ~37 بين النقاط و«التصنيفات» — المؤشر نفسه فاصل.
  static const double gapBelow = 8;

  /// الفراغ تحت بطاقة البانر (الزائر أو الافتراضية) — كباقي الأقسام.
  static const double gapBelowCard = 22;

  @override
  State<FeaturedCourseCarousel> createState() => _FeaturedCourseCarouselState();
}

class _FeaturedCourseCarouselState extends State<FeaturedCourseCarousel> {
  late PageController _controller;
  final _index = ValueNotifier<int>(0);
  Timer? _timer;

  bool _held = false;
  bool _tickerEnabled = true;
  bool _reduceMotion = false;

  int get _count => widget.courses.length;

  /// أكثر من شريحة = قائمة لا نهائية (الصفحة الحالية % العدد) فينتقل التمرير التلقائي للأمام دائماً
  /// حتى من الأخيرة إلى الأولى، بدل الرجوع عبر كل الشرائح.
  int get _startPage => _count > 1 ? _count * 1000 : 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: FeaturedCourseCarousel._viewportFraction, initialPage: _startPage);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // الرئيسية داخل IndexedStack/تحت صفحات أخرى: TickerMode يتعطّل حين لا تكون ظاهرة، فلا نحرّك شيئاً حينها.
    // ignore: deprecated_member_use -- TickerMode.valuesOf exists only from Flutter 3.35; the project supports 3.32.
    _tickerEnabled = TickerMode.of(context);
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _restartTimer();
  }

  @override
  void didUpdateWidget(covariant FeaturedCourseCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.courses.length != _count) {
      _index.value = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.hasClients) _controller.jumpToPage(_startPage);
      });
    }
    if (oldWidget.interval != widget.interval || oldWidget.courses.length != _count) _restartTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    _index.dispose();
    super.dispose();
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = null;
    if (_count < 2 || _held || !_tickerEnabled || _reduceMotion) return;
    _timer = Timer.periodic(widget.interval, (_) => _advance());
  }

  int get _currentPage => (_controller.page ?? _controller.initialPage.toDouble()).round();

  void _advance() {
    if (!mounted || _held || !_controller.hasClients) return;
    _controller.animateToPage(
      _currentPage + 1,
      duration: FeaturedCourseCarousel._transition,
      curve: Curves.easeInOutCubic,
    );
  }

  /// نقطة المؤشر: أقصر طريق إلى تلك الشريحة من الصفحة الحالية (القائمة لا نهائية).
  void _goTo(int index) {
    if (!_controller.hasClients) return;
    final current = _currentPage;
    final delta = index - current % _count;
    _controller.animateToPage(
      current + delta,
      duration: FeaturedCourseCarousel._transition,
      curve: Curves.easeInOutCubic,
    );
    _restartTimer();
  }

  void _hold() {
    _held = true;
    _timer?.cancel();
    _timer = null;
  }

  void _release() {
    _held = false;
    // مهلة كاملة بعد رفع الإصبع قبل الانتقال التالي.
    _restartTimer();
  }

  void _open(CourseModel course) {
    final callback = widget.onOpenCourse;
    if (callback != null) {
      callback(course);
    } else {
      Get.toNamed(AppRoutes.courseDetails, arguments: course);
    }
  }

  @override
  Widget build(BuildContext context) {
    final courses = widget.courses;
    if (courses.isEmpty) return const SizedBox.shrink();

    final cardHeight = FeaturedCourseCarousel._cardHeightOf(context);
    final pageHeight = cardHeight + FeaturedCourseCarousel._pagePadTop + FeaturedCourseCarousel._pagePadBottom;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: pageHeight,
          // Listener لا يدخل في تنافس الإيماءات: يرى اللمس دون أن يعطّل التمرير أو الضغط.
          child: Listener(
            onPointerDown: (_) => _hold(),
            onPointerUp: (_) => _release(),
            onPointerCancel: (_) => _release(),
            child: PageView.builder(
              controller: _controller,
              itemCount: _count > 1 ? null : 1,
              clipBehavior: Clip.none,
              onPageChanged: (page) => _index.value = page % _count,
              itemBuilder: (context, page) {
                final course = courses[page % _count];
                return _SideSlide(
                  controller: _controller,
                  page: page,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      FeaturedCourseCarousel._pagePadH,
                      FeaturedCourseCarousel._pagePadTop,
                      FeaturedCourseCarousel._pagePadH,
                      FeaturedCourseCarousel._pagePadBottom,
                    ),
                    child: _FloatingCard(key: ValueKey<int>(course.id), course: course, onOpen: () => _open(course)),
                  ),
                );
              },
            ),
          ),
        ),
        if (_count > 1) _PillIndicator(count: _count, index: _index, onSelect: _goTo),
      ],
    );
  }
}

/// لون الشريحة من تصنيف الدورة (خريطة صغيرة في التطبيق — بلا تغيير في الخادم).
Color _slideColor(CourseModel course) {
  final name = (course.categoryName ?? '').toLowerCase();
  bool has(List<String> words) => words.any(name.contains);
  if (has(['تصم', 'design'])) return const Color(0xFFEC4899);
  if (has(['أعمال', 'business', 'تسويق', 'marketing'])) return const Color(0xFF0EA5E9);
  if (has(['لغ', 'language'])) return const Color(0xFF14B8A6);
  if (has(['مال', 'financ', 'account'])) return const Color(0xFFF59E0B);
  if (has(['عمار', 'هندس', 'architect', 'engineer'])) return const Color(0xFFF97316);
  return AppColors.primaryStrong;
}

/// يصغّر البطاقة ويبهتها كلما ابتعدت عن المنتصف (92% و55% عند شريحة كاملة)، من موضع التمرير نفسه.
class _SideSlide extends StatelessWidget {
  const _SideSlide({required this.controller, required this.page, required this.child});

  final PageController controller;
  final int page;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // البطاقة نفسها طبقة مخزّنة: التمرير يغيّر الشفافية والمقياس فقط فوقها بلا إعادة رسمها (صورة وظلال).
    return AnimatedBuilder(
      animation: controller,
      child: RepaintBoundary(child: child),
      builder: (context, child) {
        final position = controller.hasClients && controller.position.haveDimensions
            ? controller.page ?? page.toDouble()
            : controller.initialPage.toDouble();
        final t = (position - page).abs().clamp(0.0, 1.0);
        return Opacity(
          opacity: 1 - (1 - FeaturedCourseCarousel._sideOpacity) * t,
          child: Transform.scale(scale: 1 - (1 - FeaturedCourseCarousel._sideScale) * t, child: child),
        );
      },
    );
  }
}

/// التاريخ الأهم في كبسولة البانر: مفتاح نصه والتاريخ. null = لا تاريخ يُعرض.
///
/// 1. جلسة واحدة: «موعد الجلسة».
/// 2. للتسجيل موعد انتهاء لم يمضِ: «ينتهي التسجيل».
/// 3. غير ذلك: «تبدأ في»، أو «بدأت في» إن مضى يوم البدء.
@visibleForTesting
({String labelKey, DateTime date})? courseBannerDate(CourseModel course, {DateTime? now}) {
  final clock = now ?? DateTime.now();
  final today = DateTime(clock.year, clock.month, clock.day);
  final start = JsonHelpers.tryParseDateOnly(course.startDate);
  if (start != null && (course.sessionsCount == 1 || course.isSingleDay)) {
    return (labelKey: 'banner_session_date', date: start);
  }
  final deadline = JsonHelpers.tryParseDateOnly(course.registrationDeadline);
  if (deadline != null && !deadline.isBefore(today)) return (labelKey: 'banner_registration_ends', date: deadline);
  if (start == null) return null;
  return (labelKey: start.isBefore(today) ? 'banner_started_on' : 'starts_on', date: start);
}

String _shortDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

class _FloatingCard extends StatelessWidget {
  const _FloatingCard({super.key, required this.course, required this.onOpen});

  final CourseModel course;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.lg);
    final percent = course.discountPercent;

    return Stack(
      children: [
        Positioned.fill(
          bottom: FeaturedCourseCarousel._overhangOf(context),
          child: Semantics(
            button: true,
            label: course.title,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: const [
                  BoxShadow(color: Color(0x73111827), blurRadius: 20, spreadRadius: -10, offset: Offset(0, 14)),
                  BoxShadow(color: Color(0x14111827), blurRadius: 6, offset: Offset(0, 2)),
                ],
              ),
              child: ClipRRect(
                borderRadius: radius,
                child: Material(
                  color: AppColors.card,
                  child: InkWell(
                    onTap: onOpen,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _Cover(course: course),
                        if (percent != null)
                          PositionedDirectional(top: 11, end: 11, child: _DiscountPill(percent: percent)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 4,
          right: 4,
          bottom: 0,
          height: FeaturedCourseCarousel._capsuleHeight * FeaturedCourseCarousel._textScaleOf(context),
          // نص أطول من عرض البطاقة (شاشة ضيقة أو الإنكليزية): تصغر الكبسولة كلها بدل قصّ التاريخ.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _DateCapsule(course: course, onOpen: onOpen),
          ),
        ),
      ],
    );
  }
}

/// ملصق الدورة كاملاً بلا قصّ، وخلفه نسخة مموّهة منه تملأ جانبي الملصق الطولي بألوانه.
/// بلا صورة: تدرّج بلون التصنيف وأيقونته وعنوان الدورة.
class _Cover extends StatelessWidget {
  const _Cover({required this.course});

  final CourseModel course;

  @override
  Widget build(BuildContext context) {
    final imageUrl = course.resolvedImageUrl ?? course.instructor?.resolvedImageUrl;
    final fallback = _CoverFallback(course: course);
    if (imageUrl == null) return RepaintBoundary(child: fallback);
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // نسخة مصغّرة جداً تُفكّ وتُموّه: رخيصة على الهواتف الضعيفة، والتفاصيل تضيع في التمويه أصلاً.
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 14, sigmaY: 14, tileMode: TileMode.clamp),
            child: FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: AppNetworkImage(url: imageUrl, width: 64, height: 40, ignorePointer: true),
            ),
          ),
          AppNetworkImage(
            url: imageUrl,
            fit: BoxFit.contain,
            ignorePointer: true,
            placeholder: const SizedBox.shrink(),
            errorWidget: fallback,
          ),
        ],
      ),
    );
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback({required this.course});

  final CourseModel course;

  @override
  Widget build(BuildContext context) {
    final color = _slideColor(course);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [color, Color.lerp(color, AppColors.primaryStrong, 0.55)!],
        ),
      ),
      child: Padding(
        // الأسفل: مكان الكبسولة.
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(courseCategoryIcon(course.categoryName, rounded: true), color: Colors.white, size: 44),
            const SizedBox(height: 8),
            Flexible(
              child: ClippedText(
                course.title,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: AppFonts.tajawal(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: AppTextSize.lg,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DiscountPill extends StatelessWidget {
  const _DiscountPill({required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFFFE9E4),
        borderRadius: BorderRadius.circular(AppRadius.full),
        boxShadow: const [BoxShadow(color: Color(0x40F2574A), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          'banner_discount'.trParams({'percent': '$percent'}),
          maxLines: 1,
          style: AppFonts.tajawal(
            color: const Color(0xFFD93A2C),
            fontWeight: FontWeight.w800,
            fontSize: AppTextSize.sm,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}

/// الكبسولة العائمة على حافة الملصق: التاريخ الأهم وزر «التفاصيل». كلها منطقة لمس واحدة.
class _DateCapsule extends StatelessWidget {
  const _DateCapsule({required this.course, required this.onOpen});

  final CourseModel course;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final date = courseBannerDate(course);
    const radius = BorderRadius.all(Radius.circular(AppRadius.full));
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: FeaturedCourseCarousel._maxTextScale,
      child: Container(
        height: FeaturedCourseCarousel._capsuleHeight * FeaturedCourseCarousel._textScaleOf(context),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: radius,
          // حدّ رفيع كظلّ لا كـ border: الحدّ يأكل 2px من مساحة اللمس (48).
          boxShadow: const [
            BoxShadow(color: Color(0xFFE7E6F2), spreadRadius: 1),
            BoxShadow(color: Color(0x40111827), blurRadius: 16, spreadRadius: -4, offset: Offset(0, 6)),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onOpen,
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(date == null ? 4 : 12, 4, 4, 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (date != null) ...[
                    const Icon(Icons.calendar_today_rounded, size: 14, color: AppColors.textSecondary),
                    const SizedBox(width: 5),
                    Text(
                      // عزل اتجاه التاريخ: يبقى يوم/شهر/سنة داخل النص العربي.
                      '${date.labelKey.tr} \u2066${_shortDate(date.date)}\u2069',
                      maxLines: 1,
                      style: AppFonts.tajawal(
                        color: AppColors.textBody,
                        fontWeight: FontWeight.w700,
                        fontSize: AppTextSize.xs,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  DecoratedBox(
                    decoration: const BoxDecoration(color: AppColors.primaryStrong, borderRadius: radius),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(11, 0, 8, 0),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'banner_details'.tr,
                            maxLines: 1,
                            style: AppFonts.tajawal(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: AppTextSize.sm,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(width: 4),
                          // arrow_forward ينعكس تلقائياً في العربية فيشير لليسار.
                          const SizedBox(
                            height: double.infinity,
                            child: Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 17),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// نقاط رمادية وكبسولة بنفسجية تنزلق فوق النقطة الحالية (بارتداد خفيف)، وتنعكس في العربية.
/// كل نقطة تنقل إلى شريحتها، بمساحة لمس أوسع من النقطة نفسها.
class _PillIndicator extends StatelessWidget {
  const _PillIndicator({required this.count, required this.index, required this.onSelect});

  final int count;
  final ValueNotifier<int> index;
  final ValueChanged<int> onSelect;

  static const _dot = 8.0;
  static const _gap = 14.0;
  static const _pill = 22.0;
  static const _pitch = _dot + _gap;

  /// حول كل نقطة: مساحة اللمس 24×24 حولها (8 من كل جهة).
  static const _touchInset = 8.0;

  /// الارتفاع الكلي (النقاط + 4 فوقها وتحتها) — كما كان.
  static const _height = _dot + 8;

  @override
  Widget build(BuildContext context) {
    final width = count * _dot + (count - 1) * _gap;
    // الصندوق يشمل مساحات اللمس كلها: كانت النقاط داخل صندوق بارتفاع 8 والمساحة حولها خارجه، فلا يصلها
    // اللمس (Flutter يختبر اللمس داخل حدود الأب فقط) — عملياً 8px فقط. نفس المكان والشكل.
    // قارئ الشاشة: عنصر واحد قابل للضبط (اسحب للأعلى/للأسفل) بدل ثلاث نقاط صغيرة.
    return ValueListenableBuilder<int>(
      valueListenable: index,
      builder: (context, current, _) => Semantics(
        container: true,
        value: '${current + 1} / $count',
        increasedValue: current + 1 < count ? '${current + 2} / $count' : null,
        decreasedValue: current > 0 ? '$current / $count' : null,
        onIncrease: current + 1 < count ? () => onSelect(current + 1) : null,
        onDecrease: current > 0 ? () => onSelect(current - 1) : null,
        child: ExcludeSemantics(
          child: SizedBox(
            width: width + 2 * _touchInset,
            height: _height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < count; i++)
                  PositionedDirectional(
                    key: ValueKey('carousel-dot-$i'),
                    start: i * _pitch,
                    top: (_height - _dot) / 2 - _touchInset,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelect(i),
                      child: const Padding(
                        padding: EdgeInsets.all(_touchInset),
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: Color(0x2E111827), shape: BoxShape.circle),
                          child: SizedBox.square(dimension: _dot),
                        ),
                      ),
                    ),
                  ),
                AnimatedPositionedDirectional(
                  key: const ValueKey('carousel-pill'),
                  duration: const Duration(milliseconds: 400),
                  curve: const Cubic(0.34, 1.3, 0.5, 1),
                  start: _touchInset + current * _pitch - (_pill - _dot) / 2,
                  top: (_height - _dot) / 2,
                  width: _pill,
                  height: _dot,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.primaryStrong,
                        borderRadius: BorderRadius.circular(AppRadius.full),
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
  }
}

/// مكان البانر أثناء التحميل: نفس مقاس البطاقات العائمة (الحالية في المنتصف والجانبيتان أصغر وباهتتان)
/// ومؤشرها، بوميض هادئ — فلا تظهر بطاقة بديلة ثم تُستبدل.
/// [shimmer] = false حين يكون داخل هيكل صفحة يضيف الوميض بنفسه ([AppHomeSkeleton]).
class FeaturedCourseCarouselPlaceholder extends StatelessWidget {
  const FeaturedCourseCarouselPlaceholder({super.key, this.shimmer = true});

  final bool shimmer;

  /// الارتفاع الكلي (الشرائح + المؤشر) — مطابق لـ [FeaturedCourseCarousel] بعدة شرائح.
  static double heightOf(BuildContext context) {
    return FeaturedCourseCarousel._cardHeightOf(context) +
        FeaturedCourseCarousel._pagePadTop +
        FeaturedCourseCarousel._pagePadBottom +
        _PillIndicator._dot +
        8;
  }

  @override
  Widget build(BuildContext context) {
    final cardHeight = FeaturedCourseCarousel._cardHeightOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final page = width * FeaturedCourseCarousel._viewportFraction;
    final cardWidth = page - FeaturedCourseCarousel._pagePadH * 2;
    final radius = BorderRadius.circular(AppRadius.lg);

    Widget card(double scale, double opacity) => Opacity(
      opacity: opacity,
      child: Transform.scale(
        scale: scale,
        child: Container(
          width: cardWidth,
          height: cardHeight - FeaturedCourseCarousel._overhangOf(context),
          margin: EdgeInsets.only(bottom: FeaturedCourseCarousel._overhangOf(context)),
          decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.12), borderRadius: radius),
        ),
      ),
    );

    final content = SizedBox(
      height: heightOf(context),
      child: Column(
        children: [
          SizedBox(
            height: cardHeight + FeaturedCourseCarousel._pagePadTop + FeaturedCourseCarousel._pagePadBottom,
            child: Padding(
              padding: const EdgeInsets.only(
                top: FeaturedCourseCarousel._pagePadTop,
                bottom: FeaturedCourseCarousel._pagePadBottom,
              ),
              // الحالية في المنتصف، وحافتا الجارتين ظاهرتان كما في الشرائح الحقيقية.
              child: OverflowBox(
                maxWidth: double.infinity,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    card(FeaturedCourseCarousel._sideScale, FeaturedCourseCarousel._sideOpacity),
                    const SizedBox(width: FeaturedCourseCarousel._pagePadH * 2),
                    card(1, 1),
                    const SizedBox(width: FeaturedCourseCarousel._pagePadH * 2),
                    card(FeaturedCourseCarousel._sideScale, FeaturedCourseCarousel._sideOpacity),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: _PillIndicator._gap),
                  Container(
                    width: i == 0 ? _PillIndicator._pill : _PillIndicator._dot,
                    height: _PillIndicator._dot,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    return ExcludeSemantics(child: shimmer ? Skeletonizer(enabled: true, child: content) : content);
  }
}
