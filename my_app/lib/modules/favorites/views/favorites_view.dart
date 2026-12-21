import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/locale/locale_rebuild.dart';
import '../../../core/locale/plural.dart';
import '../../../core/models/app_models.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/navigation/route_settle.dart';
import '../../../modules/auth/widgets/register_form_widgets.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_system_ui.dart';
import '../../../widgets/app_skeletons.dart';
import '../../../widgets/skeleton_switch.dart';
import '../../../widgets/app_widgets.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/guest_access.dart';
import '../controllers/favorites_controller.dart';

/// صفحة المفضلة: رأس العلامة ينطوي مع التمرير، والدورات بطاقات صفّية مضغوطة بزر قلب لإزالتها.
class FavoritesView extends GetView<FavoritesController> {
  const FavoritesView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = localeRebuildToken;
      final count = controller.courses.length;
      // رأس العلامة يمتد تحت شريط الحالة ويبقى مثبّتاً مطوياً.
      return AppStatusBar(
        lightIcons: true,
        child: Scaffold(
          backgroundColor: AppColors.surface,
          body: NestedScrollView(
            headerSliverBuilder: (context, _) => [
              AppBrandSliverAppBar(
                title: 'favorites_title'.tr,
                badge: count > 0 ? pluralTr('category_courses_count', count) : null,
                onBack: Navigator.canPop(context) ? Get.back : null,
              ),
            ],
            body: _OnOpen(
              onOpen: controller.onPageOpened,
              child: GuestGate(
                message: 'guest_favorites_hint'.tr,
                exploreCta: 'favorites_explore'.tr,
                onExplore: () {
                  AppNavigation.switchToTab(0);
                  Get.back();
                },
                child: _FavoritesBody(controller: controller),
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// يستدعي [onOpen] مرة عند كل فتح للصفحة (المتحكّم يعيش أطول من الصفحة، فلا يكفي onInit).
class _OnOpen extends StatefulWidget {
  const _OnOpen({required this.onOpen, required this.child});

  final VoidCallback onOpen;
  final Widget child;

  @override
  State<_OnOpen> createState() => _OnOpenState();
}

class _OnOpenState extends State<_OnOpen> {
  @override
  void initState() {
    super.initState();
    // بعد انتهاء حركة الفتح، وليس إن أُغلقت الصفحة قبلها (المتحكّم باقٍ، فلا isClosed تحميه).
    RouteSettle.run(() {
      if (mounted) widget.onOpen();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _FavoritesBody extends StatelessWidget {
  const _FavoritesBody({required this.controller});

  final FavoritesController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final hPad = AppLayout.readableInset(context);
      // لقطة واحدة لكل بناء: القائمة تبني عناصرها لاحقاً، وقراءة القائمة الحية بعد تغيّرها ترمي RangeError.
      final courses = controller.courses.toList(growable: false);
      // قراءة تفاعلية هنا (داخل Obx): contentBuilder يُستدعى لاحقاً خارج تتبّعها.
      final error = controller.errorMessage.value;

      return AppSkeletonSwitch(
        loading: controller.isLoading.value,
        skeleton: CustomScrollView(
          physics: const NeverScrollableScrollPhysics(),
          slivers: [AppSliverCourseListSkeleton(padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 8))],
        ),
        contentBuilder: (context) => _loaded(context, hPad, courses, error),
      );
    });
  }

  Widget _loaded(BuildContext context, double hPad, List<CourseModel> courses, String? error) {
    if (courses.isEmpty && error != null) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: controller.loadFavorites,
        child: AppEmptyState.scrollable(
          context: context,
          message: error,
          icon: Icons.cloud_off_outlined,
          action: FilledButton(onPressed: controller.loadFavorites, child: Text('retry'.tr)),
        ),
      );
    }

    if (courses.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: controller.loadFavorites,
        child: LayoutBuilder(
          builder: (context, constraints) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              SizedBox(
                height: constraints.maxHeight,
                child: Center(
                  child: SingleChildScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.symmetric(horizontal: AppLayout.readableInset(context, min: 24)),
                    child: AppEmptyState(
                      message: 'favorites_empty_title'.tr,
                      subtitle: 'favorites_empty'.tr,
                      icon: Icons.favorite_border_rounded,
                      iconSize: 52,
                      circleSize: 112,
                      action: SizedBox(
                        width: 220,
                        child: RegisterGradientButton(
                          label: 'favorites_explore'.tr,
                          onPressed: () {
                            AppNavigation.switchToTab(0);
                            if (Get.currentRoute == AppRoutes.favorites) Get.back();
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: controller.loadFavorites,
      // نفس بطاقة «كل الدورات» البيضاء الأفقية، بطاقة في كل صف.
      child: StaggerGroup(
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(hPad, 16, hPad, AppLayout.scrollBottomInset(context)),
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemCount: courses.length,
          itemBuilder: (_, i) {
            final course = courses[i];
            return StaggerEntrance(
              key: ValueKey(course.id),
              index: i,
              child: _FavoriteItem(course: course, controller: controller),
            );
          },
        ),
      ),
    );
  }
}

/// بطاقة الدورة الموحّدة (البيضاء الأفقية)؛ قلبها هنا يزيل الدورة (مع تلاشٍ وتراجع).
class _FavoriteItem extends StatefulWidget {
  const _FavoriteItem({required this.course, required this.controller});

  final CourseModel course;
  final FavoritesController controller;

  @override
  State<_FavoriteItem> createState() => _FavoriteItemState();
}

class _FavoriteItemState extends State<_FavoriteItem> {
  bool _leaving = false;

  /// مدة «أُزيلت من المفضلة» مع «تراجع» من لحظة ظهوره؛ نغلقه نحن في موعده بالضبط (لا ننتظر مهلة Flutter).
  @visibleForTesting
  static const snackDuration = Duration(seconds: 3);

  /// مع خدمة وصول تتنقّل بين العناصر (Switch Access، TalkBack) لا يغلق Flutter إشعاراً فيه زر أبداً، ويحتاج
  /// المستخدم وقتاً ليصل إلى «تراجع» بالتنقّل — فمدة أطول.
  @visibleForTesting
  static const accessibleSnackDuration = Duration(seconds: 6);

  /// «تراجع» ضُغط قبل أن يبدأ طلب الإزالة (أثناء التلاشي): لا يُرسل شيء.
  bool _undone = false;

  Future<void> _remove() async {
    if (_leaving) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final accessible = MediaQuery.accessibleNavigationOf(context);
    final course = widget.course;
    final controller = widget.controller;
    var removalStarted = false;
    _undone = false;
    HapticFeedback.selectionClick();
    setState(() => _leaving = true);

    // الإشعار يظهر فوراً مع التلاشي (كان ينتظر رد الخادم ثانية أو أكثر).
    var closed = true;
    if (messenger != null && messenger.mounted) {
      final duration = accessible ? accessibleSnackDuration : snackDuration;
      messenger.hideCurrentSnackBar();
      final shown = messenger.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: duration,
          content: Text('favorite_removed'.tr),
          action: SnackBarAction(
            label: 'undo'.tr,
            onPressed: () {
              if (removalStarted) {
                unawaited(controller.addCourse(course));
              } else if (mounted) {
                _undone = true;
                setState(() => _leaving = false);
              }
            },
          ),
        ),
      );
      closed = false;
      shown.closed.whenComplete(() => closed = true);
      // كل إشعار هنا يُغلق السابق قبل ظهوره، فإن بقي إشعارنا مفتوحاً فهو الظاهر الآن.
      Timer(duration, () {
        if (!closed && messenger.mounted) messenger.hideCurrentSnackBar(reason: SnackBarClosedReason.timeout);
      });
    }

    // ندع التلاشي يظهر قبل حذف العنصر من القائمة.
    await Future<void>.delayed(const Duration(milliseconds: 240));
    if (_undone) return;
    removalStarted = true;
    final removed = await controller.removeCourse(course);
    if (!removed) {
      // فشلت الإزالة (الخدمة أظهرت رسالة الخطأ) أو تراجع المستخدم: الإشعار يختفي والبطاقة ترجع كما كانت.
      if (!closed && messenger != null && messenger.mounted) {
        messenger.hideCurrentSnackBar(reason: SnackBarClosedReason.hide);
      }
      if (mounted) setState(() => _leaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    return AnimatedOpacity(
      opacity: _leaving ? 0 : 1,
      duration: const Duration(milliseconds: 220),
      child: AnimatedScale(
        scale: _leaving ? 0.92 : 1,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeIn,
        child: CourseListCard(
          course: course,
          onTap: () => Get.toNamed(AppRoutes.courseDetails, arguments: course),
          // دائماً [_remove] (يتجاهل الضغطة أثناء التلاشي): null كان يرجع إلى التبديل العادي أثناءه.
          onFavoritePressed: _remove,
        ),
      ),
    );
  }
}
