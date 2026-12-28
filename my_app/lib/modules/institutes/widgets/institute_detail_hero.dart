import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/locale/plural.dart';
import '../../../core/models/app_models.dart';
import '../../../core/models/json_helpers.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../widgets/app_widgets.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/clipped_text.dart';
import '../../../widgets/contact_icons.dart';

/// رأس صفحة المعهد: الغلاف كاملاً بلا شيء فوق ما كُتب فيه (اسم المعهد وشعاره وأرقامه)، وتلتصق به ورقة بيضاء
/// فيها الشعار بجانب الاسم والمدينة وعدد الدورات، ثم أزرار التواصل.
///
/// الارتفاع يُحسب من المحتوى نفسه ([expandedHeight]): SliverAppBar يحتاجه قبل البناء.
class InstituteDetailHero extends StatelessWidget {
  const InstituteDetailHero({super.key, required this.institute, required this.coursesCount});

  final InstituteModel institute;
  final int coursesCount;

  static const double logoSize = 60;

  /// ما تغطيه زاويتا الورقة من أسفل الغلاف: هامش فارغ فيه (آخر سطر في الأغلفة الحالية ينتهي عند 92% منها).
  static const double _overlap = 12;

  /// بلا غلاف: مسافة بين زر الرجوع والورقة.
  static const double _noCoverGap = 12;
  static const double _sheetTopPadding = 16;
  static const double _logoGap = 12;
  static const double _side = 16;
  static const double _badge = 22;
  static const double _buttonHeight = 46;

  static double _scale(BuildContext context) => MediaQuery.textScalerOf(context).scale(1);

  /// الغلاف 16:9 بعرض الشاشة (بسقف للأجهزة اللوحية)؛ بلا غلاف: مكان شريط الأدوات فقط.
  static double _coverHeight(BuildContext context, InstituteModel institute) => institute.resolvedCoverImageUrl == null
      ? kToolbarHeight
      : math.min(MediaQuery.sizeOf(context).width * 9 / 16, 280);

  /// أعلى الورقة تحت شريط الحالة.
  static double _sheetTop(BuildContext context, InstituteModel institute) =>
      _coverHeight(context, institute) + (institute.resolvedCoverImageUrl == null ? _noCoverGap : -_overlap);

  static TextStyle _nameStyle(double size) => AppFonts.tajawal(
    color: AppColors.textPrimary,
    fontSize: size,
    fontWeight: FontWeight.w800,
    height: 1.35,
  ).copyWith(letterSpacing: 0);

  /// الاسم بجانب الشعار: سطر واحد ما أمكن (ولو بدرجة خط أصغر)، وإلا سطران بالحجم الكامل.
  static ({double size, double height}) _nameLayout(BuildContext context, InstituteModel institute) {
    final maxWidth =
        MediaQuery.sizeOf(context).width - _side * 2 - logoSize - _logoGap - (institute.isVerified ? _badge : 0);
    ({int lines, double height}) measure(double size) {
      final painter = TextPainter(
        text: TextSpan(text: institute.name, style: _nameStyle(size)),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 2,
      )..layout(maxWidth: maxWidth);
      final result = (lines: painter.computeLineMetrics().length, height: painter.height.ceilToDouble());
      painter.dispose();
      return result;
    }

    final full = measure(AppTextSize.xl);
    if (full.lines > 1) {
      final small = measure(AppTextSize.lg);
      if (small.lines == 1) return (size: AppTextSize.lg, height: small.height);
    }
    return (size: AppTextSize.xl, height: full.height);
  }

  static bool _hasMeta(InstituteModel institute, int coursesCount) =>
      institute.city.trim().isNotEmpty || coursesCount > 0;

  /// صف الشعار والاسم: الأعلى منهما.
  static double _identityHeight(BuildContext context, InstituteModel institute) =>
      math.max(logoSize, _nameLayout(context, institute).height + 4 + _metaHeight(context));

  static double _metaHeight(BuildContext context) => 22 * math.max(1, _scale(context));

  static double _actionsHeight(BuildContext context) => _buttonHeight * math.max(1, _scale(context) * 0.9);

  static double _sheetHeight(BuildContext context, InstituteModel institute) =>
      _sheetTopPadding +
      _identityHeight(context, institute) +
      (_actions(institute).isEmpty ? 0 : 14 + _actionsHeight(context)) +
      14;

  /// ارتفاع SliverAppBar الممتد (دون شريط الحالة، وشريط التبويبات فيه).
  static double expandedHeight(BuildContext context, InstituteModel institute) =>
      _sheetTop(context, institute) + _sheetHeight(context, institute) + AppDetailHero.tabBarHeight;

  /// حين يصل الشعار إلى شريط الأدوات: يصير الشريط أبيض ويظهر الاسم فيه، قبل أن يمرّ محتوى الورقة تحته.
  static double collapseOffset(BuildContext context, InstituteModel institute) =>
      math.max(8, _sheetTop(context, institute) + _sheetTopPadding - kToolbarHeight);

  static List<({Widget icon, String label, VoidCallback onTap})> _actions(InstituteModel institute) {
    final coords = JsonHelpers.normalizeLatLng(institute.latitude, institute.longitude);
    return [
      if (institute.whatsapp != null)
        (
          icon: const WhatsAppIcon(),
          label: 'contact_whatsapp'.tr,
          onTap: () => ExternalLauncher.openWhatsApp(institute.whatsapp!),
        ),
      if (institute.phone != null)
        (icon: const CallIcon(), label: 'contact_call'.tr, onTap: () => ExternalLauncher.callOrCopy(institute.phone!)),
      if (coords != null)
        (
          icon: const Icon(Icons.map_outlined),
          label: 'contact_map'.tr,
          onTap: () => ExternalLauncher.openMaps(lat: coords.lat, lng: coords.lng),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final coverUrl = institute.resolvedCoverImageUrl;
    final coverHeight = _coverHeight(context, institute);
    final sheetTop = top + _sheetTop(context, institute);
    final actions = _actions(institute);
    final name = _nameLayout(context, institute);

    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: sheetTop + 28,
          child: _Backdrop(url: coverUrl),
        ),
        if (coverUrl != null)
          Positioned(
            top: top,
            left: 0,
            right: 0,
            height: coverHeight,
            child: AppNetworkImage(url: coverUrl, fit: BoxFit.contain, placeholder: const SizedBox.shrink()),
          ),
        Positioned(
          top: sheetTop,
          left: 0,
          right: 0,
          height: _sheetHeight(context, institute),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.md)),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(_side, _sheetTopPadding, _side, 14),
              child: Column(
                children: [
                  SizedBox(
                    height: _identityHeight(context, institute),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Logo(url: institute.resolvedLogoUrl),
                        const SizedBox(width: _logoGap),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                height: name.height,
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: ClippedText(institute.name, maxLines: 2, style: _nameStyle(name.size)),
                                    ),
                                    if (institute.isVerified)
                                      SizedBox(
                                        width: _badge,
                                        child: Align(
                                          alignment: AlignmentDirectional.centerEnd,
                                          child: Icon(
                                            Icons.verified_rounded,
                                            size: 18,
                                            color: AppColors.primary,
                                            semanticLabel: 'verified_badge'.tr,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (_hasMeta(institute, coursesCount)) ...[
                                const SizedBox(height: 4),
                                SizedBox(
                                  height: _metaHeight(context),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.centerStart,
                                    child: _meta(),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (actions.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      height: _actionsHeight(context),
                      child: Row(
                        children: [
                          for (final (i, a) in actions.indexed) ...[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(
                              child: _ActionButton(icon: a.icon, label: a.label, onTap: a.onTap, primary: i == 0),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _meta() {
    Widget item(IconData icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.primary),
        const SizedBox(width: 5),
        Text(
          text,
          style: const TextStyle(
            fontSize: AppTextSize.sm,
            fontWeight: FontWeight.w600,
            height: 1.4,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
    final city = institute.city.trim();
    final items = [
      if (city.isNotEmpty) item(Icons.location_on_outlined, city),
      if (coursesCount > 0) item(Icons.menu_book_outlined, pluralTr('instructor_courses_count', coursesCount)),
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, w) in items.indexed) ...[
          if (i > 0)
            Container(
              width: 4,
              height: 4,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              decoration: const BoxDecoration(color: AppColors.borderNeutral, shape: BoxShape.circle),
            ),
          w,
        ],
      ],
    );
  }
}

/// ما حول الغلاف (شريط الحالة والشريط تحته): الغلاف نفسه مموّهاً ومفتّحاً، فيمتدّ لونه مهما كان، وتبقى
/// أيقونات شريط الحالة الداكنة مقروءة.
class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    if (url == null) return const ColoredBox(color: AppColors.indicatorFill);
    return RepaintBoundary(
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: AppColors.indicatorFill),
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24, tileMode: TileMode.clamp),
              child: AppNetworkImage(url: url, placeholder: const SizedBox.shrink()),
            ),
            const ColoredBox(color: Color(0xA6FFFFFF)),
          ],
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    const size = InstituteDetailHero.logoSize;
    const fallback = Icon(Icons.apartment_rounded, color: AppColors.primary, size: 30);
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppCorners.md,
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.14)),
      ),
      child: url == null
          ? fallback
          : ClipRRect(
              borderRadius: AppCorners.sm,
              child: AppNetworkImage(
                url: url!,
                width: size - 10,
                height: size - 10,
                fit: BoxFit.contain,
                placeholder: const SizedBox.shrink(),
                errorWidget: fallback,
              ),
            ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.label, required this.onTap, required this.primary});

  final Widget icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final color = primary ? Colors.white : AppColors.primaryInk;
    return Semantics(
      button: true,
      child: Material(
        color: primary ? AppColors.primaryStrong : AppColors.indicatorFill,
        borderRadius: AppCorners.sm,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconTheme.merge(
                      data: IconThemeData(size: 19, color: color),
                      child: icon,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      label,
                      style: TextStyle(color: color, fontSize: AppTextSize.md, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
