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

/// رأس صفحة المعهد: الغلاف كاملاً بلا شيء فوقه (فيه اسم المعهد وشعاره وأرقامه أصلاً)، وتحته ورقة بيضاء
/// فيها الشعار والاسم والمدينة وعدد الدورات وأزرار التواصل.
///
/// الارتفاع يُحسب من المحتوى نفسه ([expandedHeight]): SliverAppBar يحتاجه قبل البناء.
class InstituteDetailHero extends StatelessWidget {
  const InstituteDetailHero({super.key, required this.institute, required this.coursesCount});

  final InstituteModel institute;
  final int coursesCount;

  static const double logoSize = 64;

  /// ما يعلو الورقة من الشعار، والشريط الفارغ تحت الغلاف الذي يقع فيه: فلا يغطي الشعار آخر سطر في الغلاف.
  static const double _logoRise = 30;
  static const double _band = 34;
  static const double _side = 16;
  static const double _badge = 24;
  static const double _buttonHeight = 46;

  static double _scale(BuildContext context) => MediaQuery.textScalerOf(context).scale(1);

  /// الغلاف 16:9 بعرض الشاشة (بسقف للأجهزة اللوحية)؛ بلا غلاف: مكان شريط الأدوات فقط.
  static double _coverHeight(BuildContext context, InstituteModel institute) => institute.resolvedCoverImageUrl == null
      ? kToolbarHeight
      : math.min(MediaQuery.sizeOf(context).width * 9 / 16, 280);

  static TextStyle get _nameStyle => AppFonts.tajawal(
    color: AppColors.textPrimary,
    fontSize: AppTextSize.xxl,
    fontWeight: FontWeight.w900,
    height: 1.35,
  ).copyWith(letterSpacing: 0);

  static double _nameHeight(BuildContext context, InstituteModel institute) {
    final painter = TextPainter(
      text: TextSpan(text: institute.name, style: _nameStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 2,
    )..layout(maxWidth: MediaQuery.sizeOf(context).width - _side * 2 - (institute.isVerified ? _badge : 0));
    final height = painter.height.ceilToDouble();
    painter.dispose();
    return height;
  }

  static double _metaHeight(BuildContext context) => 22 * math.max(1, _scale(context));

  static double _actionsHeight(BuildContext context) => _buttonHeight * math.max(1, _scale(context) * 0.9);

  static double _sheetHeight(BuildContext context, InstituteModel institute) =>
      logoSize -
      _logoRise +
      8 +
      _nameHeight(context, institute) +
      4 +
      _metaHeight(context) +
      (_actions(institute).isEmpty ? 0 : 12 + _actionsHeight(context)) +
      14;

  /// ارتفاع SliverAppBar الممتد (دون شريط الحالة، وشريط التبويبات فيه).
  static double expandedHeight(BuildContext context, InstituteModel institute) =>
      _coverHeight(context, institute) + _band + _sheetHeight(context, institute) + AppDetailHero.tabBarHeight;

  /// حين يصل الشعار إلى شريط الأدوات: يصير الشريط أبيض ويظهر الاسم فيه، قبل أن يمرّ محتوى الورقة تحته.
  static double collapseOffset(BuildContext context, InstituteModel institute) =>
      math.max(8, _coverHeight(context, institute) + _band - _logoRise - kToolbarHeight);

  static List<({IconData icon, String label, VoidCallback onTap})> _actions(InstituteModel institute) {
    final coords = JsonHelpers.normalizeLatLng(institute.latitude, institute.longitude);
    return [
      if (institute.whatsapp != null)
        (
          icon: Icons.chat_bubble_outline_rounded,
          label: 'contact_whatsapp'.tr,
          onTap: () => ExternalLauncher.openWhatsApp(institute.whatsapp!),
        ),
      if (institute.phone != null)
        (
          icon: Icons.call_outlined,
          label: 'contact_call'.tr,
          onTap: () => ExternalLauncher.callOrCopy(institute.phone!),
        ),
      if (coords != null)
        (
          icon: Icons.map_outlined,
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
    final sheetTop = top + coverHeight + _band;
    final actions = _actions(institute);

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
              borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
              boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 20, offset: Offset(0, -6))],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(_side, logoSize - _logoRise + 8, _side, 14),
              child: Column(
                children: [
                  SizedBox(
                    height: _nameHeight(context, institute),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: ClippedText(
                            institute.name,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            style: _nameStyle,
                          ),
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
                  const SizedBox(height: 4),
                  SizedBox(
                    height: _metaHeight(context),
                    child: FittedBox(fit: BoxFit.scaleDown, child: _meta()),
                  ),
                  if (actions.isNotEmpty) ...[
                    const SizedBox(height: 12),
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
        Positioned(
          top: sheetTop - _logoRise,
          left: 0,
          right: 0,
          child: Center(child: _Logo(url: institute.resolvedLogoUrl)),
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
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppCorners.md,
        boxShadow: const [BoxShadow(color: Color(0x2E1A1A2E), blurRadius: 14, offset: Offset(0, 4))],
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

  final IconData icon;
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
                    Icon(icon, size: 19, color: color),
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
