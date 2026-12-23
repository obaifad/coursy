import 'dart:math' as math;

import '../../../theme/app_fonts.dart';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_system_ui.dart';
import '../../../widgets/app_widgets.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/motion/liquid_pill.dart';
import '../../courses/views/courses_views.dart';
import '../../home/views/home_view.dart';
import '../../institutes/views/institutes_views.dart';
import '../../profile/views/my_courses_tab_view.dart';
import '../../profile/views/profile_views.dart';
import '../../../core/locale/locale_rebuild.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/storage/token_storage.dart';
import '../controllers/root_controller.dart';
import '../../../theme/app_motion.dart';
import '../../../widgets/clipped_text.dart';

class RootView extends GetView<RootController> {
  const RootView({super.key});

  @override
  Widget build(BuildContext context) {
    AppNavigation.ensureRootBinding();
    const screens = [CoursesView(), InstitutesView(), HomeView(), MyCoursesTabView(), ProfileView()];

    return Obx(
      () => PopScope(
        canPop: controller.currentIndex.value == 2,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && controller.currentIndex.value != 2) {
            controller.changeTab(2);
          }
        },
        // رؤوس بنفسجية تمتد تحت شريط الحالة: الدورات، المعاهد، دوراتي (للمسجّل) والملف الشخصي؛ الرئيسية فاتحة.
        child: AppStatusBar(
          lightIcons: _hasPurpleHeader(controller.currentIndex.value),
          child: Scaffold(
            extendBody: false,
            backgroundColor: AppColors.surface,
            body: PageStorage(
              bucket: controller.pageStorageBucket,
              child: _TabFade(
                index: controller.currentIndex.value,
                child: IndexedStack(index: controller.currentIndex.value, children: screens),
              ),
            ),
            // طبقة مستقلة: الشريط ثابت تحت كل التبويبات ولا يُعاد رسمه مع تمرير الصفحة ولا مع الانتقالات.
            bottomNavigationBar: RepaintBoundary(
              child: _RootBottomNav(currentIndex: controller.currentIndex.value, onChanged: controller.changeTab),
            ),
          ),
        ),
      ),
    );
  }
}

/// تلاشٍ قصير عند تبديل التبويب (بدل القطع المفاجئ). الحالة محفوظة: التبويبات تبقى في IndexedStack.
class _TabFade extends StatefulWidget {
  const _TabFade({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_TabFade> createState() => _TabFadeState();
}

class _TabFadeState extends State<_TabFade> with SingleTickerProviderStateMixin {
  /// تبدأ الصفحة الجديدة شبه ظاهرة (0.85) لا باهتة (كانت 0.35): الانتقال لمحة لا وميضاً، وبلا طبقة شفافة
  /// ثقيلة طويلة فوق شبكة فيها تمويه.
  static const double startOpacity = 0.85;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
    value: 1,
  );
  late final Animation<double> _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOut);

  @override
  void didUpdateWidget(covariant _TabFade old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index && !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: startOpacity);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: _opacity, child: widget.child);
}

bool _hasPurpleHeader(int tab) {
  if (tab == 3) return Get.find<TokenStorage>().isLoggedIn;
  return tab != 2;
}

class _RootBottomNav extends StatelessWidget {
  const _RootBottomNav({required this.currentIndex, required this.onChanged});

  static const double _centerSlotWidth = 52;

  final int currentIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final storage = Get.find<TokenStorage>();
    return Obx(() {
      final _ = localeRebuildToken;
      final profileLabel = storage.isLoggedIn ? 'nav_profile'.tr : 'nav_login'.tr;
      final profileIcon = storage.isLoggedIn ? Icons.person_outline_rounded : Icons.login_rounded;
      final profileActiveIcon = storage.isLoggedIn ? Icons.person_rounded : Icons.login_rounded;

      final items = [
        _NavItem(
          icon: Icons.menu_book_outlined,
          activeIcon: Icons.menu_book_rounded,
          label: 'nav_courses'.tr,
          index: 0,
        ),
        _NavItem(
          icon: Icons.apartment_outlined,
          activeIcon: Icons.apartment_rounded,
          label: 'nav_institutes'.tr,
          index: 1,
        ),
        _NavItem(
          icon: Icons.home_rounded,
          activeIcon: Icons.home_rounded,
          label: 'nav_home'.tr,
          index: 2,
          center: true,
        ),
        _NavItem(icon: Icons.school_outlined, activeIcon: Icons.school_rounded, label: 'nav_my_courses'.tr, index: 3),
        _NavItem(icon: profileIcon, activeIcon: profileActiveIcon, label: profileLabel, index: 4),
      ];

      // شريط سفلي صلب بحدود واضحة — المحتوى ينتهي فوقه (extendBody: false) ولا يمرّ خلفه.
      return ColoredBox(
        color: AppColors.surface,
        child: SafeArea(
          top: false,
          child: Align(
            heightFactor: 1,
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.06)),
                    boxShadow: const [
                      BoxShadow(color: AppColors.shadowPrimary, blurRadius: 16, offset: Offset(0, 6)),
                      BoxShadow(color: AppColors.shadowNeutralSoft, blurRadius: 4, offset: Offset(0, 1)),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        _LiquidNavRow(currentIndex: currentIndex, items: items, onChanged: onChanged),
                        _CenterNavButton(
                          selected: currentIndex == items[2].index,
                          icon: items[2].activeIcon,
                          label: 'nav_home'.tr,
                          onTap: () => onChanged(items[2].index),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _CenterNavButton extends StatelessWidget {
  const _CenterNavButton({required this.selected, required this.icon, required this.onTap, required this.label});

  static const double _size = 46;

  final bool selected;
  final IconData icon;
  final VoidCallback onTap;

  /// أيقونة بلا نص: قارئ الشاشة يحتاج اسمها وحالة تحديدها.
  final String label;

  @override
  Widget build(BuildContext context) {
    // الدائرة 46 ومساحة اللمس 48؛ AppTapTarget يعطي قارئ الشاشة اسمها وحالتها ونقرها (عنصر واحد).
    return AppTapTarget(
      label: label,
      selected: selected,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: AnimatedContainer(
            duration: AppMotion.fast,
            curve: Curves.easeOutCubic,
            width: _size,
            height: _size,
            decoration: BoxDecoration(
              gradient: selected ? AppGradients.primary : null,
              color: selected ? null : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: selected ? Colors.transparent : AppColors.primary.withValues(alpha: 0.14)),
              boxShadow: [
                BoxShadow(
                  color: selected ? AppColors.shadowPrimaryStrong : AppColors.shadowNeutral,
                  blurRadius: selected ? 16 : 10,
                  offset: Offset(0, selected ? 8 : 4),
                ),
              ],
            ),
            child: Icon(icon, color: selected ? Colors.white : AppColors.primary, size: 22),
          ),
        ),
      ),
    );
  }
}

class _SideNavButton extends StatelessWidget {
  const _SideNavButton({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlight,
    this.pop = 1,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// 0..1: مدى وصول الحبة السائلة تحت الأيقونة (يلوّنها أبيض). null = الحبة غير مرسومة، فالزر يرسم خلفيته.
  final double? highlight;

  /// تكبير الأيقونة لحظة وصول الحبة.
  final double pop;

  @override
  Widget build(BuildContext context) {
    final h = highlight ?? (selected ? 1.0 : 0.0);
    // يُقرأ «زر، محدد» كالزر الأوسط (كان يُقرأ نصاً فقط).
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: AppMotion.fast,
                  curve: Curves.easeOutCubic,
                  width: 40,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: highlight == null && selected ? AppGradients.primary : null,
                    color: highlight == null && selected ? null : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Transform.scale(
                    scale: pop,
                    child: Icon(icon, color: Color.lerp(AppColors.textSecondary, Colors.white, h), size: 19),
                  ),
                ),
                const SizedBox(height: 2),
                ClippedText(
                  label,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: AppFonts.tajawal(
                    fontSize: AppTextSize.xs,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? AppColors.primaryInk : AppColors.textSecondary,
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

/// صف الأزرار الجانبية مع حبة متدرجة واحدة «سائلة» تنزلق تحت التبويب المختار (تتمطّط في الطريق) والأيقونة
/// تنطّ لحظة وصولها. إلى الزر الأوسط تنكمش الحبة نحوه وتختفي تحت دائرته، ومنه تخرج. مع «تقليل الحركة» تقفز فوراً.
class _LiquidNavRow extends StatefulWidget {
  const _LiquidNavRow({required this.currentIndex, required this.items, required this.onChanged});

  final int currentIndex;
  final List<_NavItem> items;
  final ValueChanged<int> onChanged;

  @override
  State<_LiquidNavRow> createState() => _LiquidNavRowState();
}

class _LiquidNavRowState extends State<_LiquidNavRow> with SingleTickerProviderStateMixin {
  static const Duration _motion = Duration(milliseconds: 380);

  late final AnimationController _controller = AnimationController(vsync: this, duration: _motion, value: 1);
  late int _from = widget.currentIndex;
  late int _to = widget.currentIndex;

  @override
  void didUpdateWidget(covariant _LiquidNavRow old) {
    super.didUpdateWidget(old);
    if (old.currentIndex == widget.currentIndex) return;
    // من موضع الحبة الحالي إن كانت ما زالت تتحرك: الأقرب للنهاية.
    _from = _controller.value < 0.5 ? _from : _to;
    _to = widget.currentIndex;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static double _interval(double t, double begin, double end) => ((t - begin) / (end - begin)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final moving = _from != _to && t < 1;
        double highlight(int index) {
          if (!moving) return index == _to ? 1 : 0;
          if (index == _to) return Curves.easeOut.transform(_interval(t, 0.35, 0.85));
          if (index == _from) return 1 - _interval(t, 0, 0.35);
          return 0;
        }

        double pop(int index) {
          if (!moving || index != _to) return 1;
          return 1 + 0.18 * math.sin(math.pi * _interval(t, 0.3, 1));
        }

        Widget side(_NavItem item) {
          final selected = widget.currentIndex == item.index;
          return Expanded(
            child: _SideNavButton(
              selected: selected,
              icon: selected ? item.activeIcon : item.icon,
              label: item.label,
              onTap: () => widget.onChanged(item.index),
              highlight: highlight(item.index),
              pop: pop(item.index),
            ),
          );
        }

        final items = widget.items;
        return CustomPaint(
          painter: _NavPillPainter(from: _from, to: _to, t: moving ? t : 1, rtl: rtl),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              side(items[0]),
              side(items[1]),
              const SizedBox(width: _RootBottomNav._centerSlotWidth),
              side(items[3]),
              side(items[4]),
            ],
          ),
        );
      },
    );
  }
}

class _NavPillPainter extends CustomPainter {
  _NavPillPainter({required this.from, required this.to, required this.t, required this.rtl});

  final int from;
  final int to;
  final double t;
  final bool rtl;

  /// مستطيل خلفية الأيقونة (40×28، أعلى العمود بعد حشوة 2) للتبويب [index]؛ للأوسط نقطة في مركزه.
  Rect _slot(int index, Size size) {
    const center = _RootBottomNav._centerSlotWidth;
    final side = (size.width - center) / 4;
    final x = switch (index) {
      0 => side / 2,
      1 => side * 1.5,
      2 => side * 2 + center / 2,
      3 => side * 2 + center + side / 2,
      _ => side * 3 + center + side / 2,
    };
    final cx = rtl ? size.width - x : x;
    if (index == 2) return Rect.fromCenter(center: Offset(cx, 16), width: 0, height: 0);
    return Rect.fromCenter(center: Offset(cx, 16), width: 40, height: 28);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = liquidRect(_slot(from, size), _slot(to, size), t);
    LiquidPillPainter(rect: rect, gradient: AppGradients.primary, radius: AppRadius.sm).paint(canvas, size);
  }

  @override
  bool shouldRepaint(_NavPillPainter old) => old.from != from || old.to != to || old.t != t || old.rtl != rtl;
}

class _NavItem {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.index,
    this.center = false,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int index;
  final bool center;
}
