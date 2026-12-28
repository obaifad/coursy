import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../../core/config/api_config.dart';
import '../../../core/locale/locale_rebuild.dart';
import '../../../core/models/app_models.dart';
import '../../../core/models/json_helpers.dart';
import '../../../core/utils/course_registration_guard.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../core/utils/instructor_subject.dart';
import '../../../core/utils/language_label.dart';
import '../../../core/utils/session_length.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/app_skeletons.dart';
import '../../../widgets/app_widgets.dart';
import '../../../widgets/course_favorite_button.dart';
import '../../../widgets/motion/course_poster_hero.dart';
import '../../../modules/auth/widgets/register_form_widgets.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/registration_closed_dialog.dart';
import '../../../widgets/review_card.dart';
import '../../../widgets/review_report.dart';
import '../../../widgets/review_widgets.dart';
import '../controllers/course_details_controller.dart';
import '../../../core/locale/plural.dart';
import '../../../theme/app_motion.dart';

import '../../../theme/app_fonts.dart';
import '../../../widgets/clipped_text.dart';
import '../../../widgets/contact_icons.dart';
part 'course_details/header_widgets.dart';
part 'course_details/info_tabs.dart';
part 'course_details/reviews_tab.dart';
part 'course_details/enroll_bar.dart';

class CourseDetailsView extends GetView<CourseDetailsController> {
  const CourseDetailsView({super.key, required this.controllerTag});

  /// وسم متحكّم هذه الصفحة (انظر RouteScopedTag).
  final String controllerTag;

  @override
  String? get tag => controllerTag;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final item = controller.course.value;
      if (item == null) {
        if (controller.loadFailed.value) {
          return Scaffold(
            backgroundColor: AppColors.surface,
            appBar: AppBar(backgroundColor: AppColors.surface, surfaceTintColor: Colors.transparent),
            body: AppEmptyState(
              message: 'course_load_failed'.tr,
              icon: Icons.cloud_off_outlined,
              action: controller.isLoading.value
                  ? const CircularProgressIndicator()
                  : OutlinedButton(onPressed: controller.retryLoad, child: Text('retry_action'.tr)),
            ),
          );
        }
        return const Scaffold(body: CourseDetailsSkeleton());
      }
      return _CourseDetailsShell(key: ValueKey(item.id), item: item, detailsController: controller);
    });
  }
}

class _CourseDetailsShell extends StatefulWidget {
  const _CourseDetailsShell({super.key, required this.item, required this.detailsController});

  final CourseModel item;
  final CourseDetailsController detailsController;

  @override
  State<_CourseDetailsShell> createState() => _CourseDetailsShellState();
}

class _CourseDetailsShellState extends State<_CourseDetailsShell> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final ScrollController _scrollController;
  final GlobalKey _sheetKey = GlobalKey();
  int _lastTabIndex = 0;
  bool _showTitleInBar = false;

  /// موضع يجب أن يبقى بلوغه ممكناً بعد فتح تبويب أقصر (الغلاف مطويّ والتبويبات في مكانها)؛ null = لا شيء.
  double? _heldOffset;

  CourseModel get item => widget.item;
  CourseDetailsController get controller => widget.detailsController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _scrollController = ScrollController()..addListener(_onScroll);
    _lastTabIndex = _tabController.index;
    _tabController.addListener(_handleTabSelection);
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabSelection);
    _tabController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    // العنوان في الورقة البيضاء تحت الصورة: يظهر في الشريط بعد أن يُطوى الغلاف ويمرّ العنوان تحته.
    final offset = _scrollController.offset;
    final show = offset > _CourseHero.collapseExtent(context) + math.min(_CourseHero.titleBottom, _sheetHeight - 4);
    // عاد إلى الأعلى: لا حاجة للمسافة المضافة أسفل التبويب القصير.
    final release = _heldOffset != null && offset <= 0.5;
    if (show == _showTitleInBar && !release) return;
    setState(() {
      _showTitleInBar = show;
      if (release) _heldOffset = null;
    });
  }

  double get _sheetHeight => _sheetKey.currentContext?.size?.height ?? _CourseHero.titleBottom;

  /// سحب أفقي للتنقل بين التبويبات (يراعي اتجاه RTL: السحب لليمين = التبويب التالي).
  void _onHorizontalSwipe(DragEndDetails details) {
    final v = details.primaryVelocity ?? 0;
    if (v.abs() < 300) return;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final forward = rtl ? v > 0 : v < 0;
    final target = (_tabController.index + (forward ? 1 : -1)).clamp(0, _tabController.length - 1);
    if (target != _tabController.index) _tabController.animateTo(target);
  }

  /// التبويب الجديد يبدأ من أوله والتبويبات ملتصقة تحت الشريط. كان الموضع يُقصّ إلى طول التبويب الأقصر،
  /// فيبقى الشريط فارغاً والعنوان نصف ظاهر تحته.
  ///
  /// يُستدعى فور تغيّر الرقم (قبل بناء المحتوى الجديد)، والموضع ما زال موضع التبويب السابق.
  void _handleTabSelection() {
    if (_tabController.index == _lastTabIndex) return;
    _lastTabIndex = _tabController.index;
    if (!_scrollController.hasClients) return;
    final collapse = _CourseHero.collapseExtent(context);
    final offset = _scrollController.offset;
    // الغلاف ظاهر: يبقى كما هو.
    final held = offset < collapse - 0.5 ? null : math.min(offset, collapse + _sheetHeight);
    if (held != _heldOffset) setState(() => _heldOffset = held);
    if (held != null && offset > held) _scrollController.jumpTo(held);
  }

  Future<void> _openBooking() async {
    await CourseRegistrationGuard.openBooking(item);
    await controller.refreshEnrollment();
  }

  void _onRegistrationClosedTap() {
    RegistrationClosedDialog.show(item);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = localeRebuildToken;
      return Scaffold(
        backgroundColor: AppColors.surface,
        resizeToAvoidBottomInset: false,
        // CustomScrollView واحد بدل NestedScrollView+TabBarView: نهاية التمرير = نهاية المحتوى الفعلي،
        // فلا يبقى فراغ كبير ولا يتمرّر المحتوى القصير "زيادة" بعد انطواء الغلاف.
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: _onHorizontalSwipe,
          child: RefreshIndicator(
            color: AppColors.primary,
            // أسفل الشريط المثبّت لا خلفه.
            edgeOffset: MediaQuery.paddingOf(context).top + kToolbarHeight,
            onRefresh: controller.refreshDetails,
            // محتوى أقصر بعد التحديث يعيد الصفحة إلى أعلاها بلا إشعار تمرير: كان العنوان يبقى فوق الغلاف.
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: (n) {
                if (n.depth == 0) _onScroll();
                return false;
              },
              child: AppHeaderSnap(
                child: CustomScrollView(
                  controller: _scrollController,
                  // AlwaysScrollable: صفحة قصيرة لا تتمرّر عادةً فلا يعمل السحب للتحديث.
                  physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                  slivers: [
                    _buildCourseHeroSliver(context: context, item: item, showTitleInBar: _showTitleInBar),
                    SliverToBoxAdapter(
                      child: _CourseHeaderSheet(key: _sheetKey, item: item),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _CourseTabBarHeaderDelegate(tabController: _tabController),
                    ),
                    SliverPadding(
                      // الصفحة لا تتقلّص مع لوحة المفاتيح (resizeToAvoidBottomInset: false)، فنضيف ارتفاعها
                      // أسفل المحتوى ليبقى مربع تعليق التقييم قابلاً للتمرير فوقها.
                      padding: EdgeInsets.fromLTRB(
                        AppLayout.readableInset(context),
                        12,
                        AppLayout.readableInset(context),
                        24 + MediaQuery.viewInsetsOf(context).bottom,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: ListenableBuilder(
                          listenable: _tabController,
                          builder: (context, _) => AnimatedSwitcher(
                            duration: AppMotion.fast,
                            layoutBuilder: (current, previous) => Stack(
                              alignment: Alignment.topCenter,
                              children: [...previous, if (current != null) current],
                            ),
                            child: KeyedSubtree(
                              key: ValueKey<int>(_tabController.index),
                              child: Obx(
                                () => Skeletonizer(
                                  enabled: controller.isLoading.value,
                                  child: switch (_tabController.index) {
                                    0 => _OverviewTab(item: item),
                                    1 => _ScheduleTab(item: item, controller: controller),
                                    2 => _InstructorTab(item: item, controller: controller),
                                    _ => _ReviewsTab(controller: controller),
                                  },
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // محتوى أطول من الشاشة بقليل (نظرة عامة قصيرة): كان الغلاف يتوقف نصف مطويّ والعنوان مقطوعاً.
                    AppCollapseRunway(collapseExtent: _CourseHero.collapseExtent(context), heldOffset: _heldOffset),
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: Obx(
          () => _StickyEnrollBar(
            item: item,
            hasRegisteredEnrollment: controller.hasCourseEnrollment.value,
            enrollmentResolved: controller.enrollmentResolved.value,
            onBook: _openBooking,
            onRegistrationClosed: _onRegistrationClosedTap,
          ),
        ),
      );
    });
  }
}

abstract final class _CourseHero {
  /// الغلاف صورة فقط (العنوان والمعهد في الورقة البيضاء تحته)، فلا يكبر مع حجم الخط.
  static double expandedHeight(BuildContext context) =>
      (MediaQuery.sizeOf(context).width * 0.72).clamp(240.0, 340.0).toDouble();

  /// مسافة طيّ الغلاف حتى شريط الأدوات المثبّت.
  static double collapseExtent(BuildContext context) => expandedHeight(context) - kToolbarHeight;

  /// حافة الورقة البيضاء المدوّرة التي تبدأ فوق أسفل الصورة.
  static const double sheetLip = 14;

  /// تقريباً أسفل العنوان داخل الورقة (لإظهار العنوان في الشريط بعد مروره).
  static const double titleBottom = 64;
}

/// يجب إرجاع [SliverAppBar] مباشرة داخل [headerSliverBuilder] وليس داخل Widget عادي.
SliverAppBar _buildCourseHeroSliver({
  required BuildContext context,
  required CourseModel item,
  required bool showTitleInBar,
}) {
  final expandedHeight = _CourseHero.expandedHeight(context);
  return SliverAppBar(
    expandedHeight: expandedHeight,
    pinned: true,
    backgroundColor: AppColors.surface,
    surfaceTintColor: Colors.transparent,
    forceElevated: showTitleInBar,
    // شريط التبويبات المثبّت تحته يرسم الظل — لا ظلّين متتاليين.
    scrolledUnderElevation: 0,
    iconTheme: HeroAppBarStyle.icons(showTitleInBar),
    actionsIconTheme: HeroAppBarStyle.icons(showTitleInBar),
    titleTextStyle: HeroAppBarStyle.title(showTitleInBar),
    // أيقونات شريط الحالة داكنة: الغلاف بلا تعتيم الآن، وكثير من الأغلفة فاتحة.
    systemOverlayStyle: HeroAppBarStyle.overlay(true),
    // زر الرجوع دائرة بيضاء مثل زر المفضلة؛ السهم يتبع اتجاه اللغة (→ بالعربية).
    automaticallyImplyLeading: false,
    leading: Navigator.of(context).canPop() ? const Center(child: AppBackButton()) : null,
    title: AnimatedOpacity(
      opacity: showTitleInBar ? 1 : 0,
      duration: AppMotion.fast,
      child: ClippedText(item.title, maxLines: 1),
    ),
    actions: [
      // نفس زر بطاقات الدورات (دائرة زجاجية + نبضة)، بتمويه حقيقي هنا فوق صورة الغلاف.
      CourseFavoriteButton(courseId: item.id, diameter: 38, blurBackground: true),
      // مساحة اللمس 48 حول دائرة 38: الفراغ 4 يُبقي الدائرة في مكانها.
      const SizedBox(width: 4),
    ],
    flexibleSpace: FlexibleSpaceBar(
      background: Stack(
        fit: StackFit.expand,
        children: [
          // شريط الحالة على خلفية بيضاء ثابتة: الساعة والبطارية لا تقعان فوق نص الملصق أبداً.
          const ColoredBox(color: Colors.white),
          // الصورة تبدأ تحت شريط الحالة وتنتهي فوق حافة الورقة البيضاء، فلا يُقصّ أسفل الملصق.
          Positioned(
            top: MediaQuery.paddingOf(context).top,
            left: 0,
            right: 0,
            bottom: _CourseHero.sheetLip,
            child: CoursePosterHero.destination(
              courseId: item.id,
              url: ApiConfig.resolveMediaUrl(item.imageUrl),
              child: _CourseHeroImage(imagePath: item.imageUrl),
            ),
          ),
          // بداية الورقة البيضاء: حافة مدوّرة تعلو أسفل الصورة قليلاً.
          const Positioned(
            left: 0,
            right: 0,
            bottom: -1,
            height: _CourseHero.sheetLip + 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _CourseTabBarHeaderDelegate extends SliverPersistentHeaderDelegate {
  _CourseTabBarHeaderDelegate({required this.tabController});

  final TabController tabController;

  static const double _height = AppTabBarSection.sectionHeight;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Material(
      color: AppColors.surface,
      elevation: overlapsContent ? 1.5 : 0,
      shadowColor: AppColors.primary.withValues(alpha: 0.15),
      child: SizedBox(
        height: AppTabBarSection.sectionHeight,
        child: Padding(
          padding: AppTabBarSection.padding,
          child: AppSegmentedTabBar(
            controller: tabController,
            tabs: [
              Tab(text: 'tab_overview'.tr),
              Tab(text: 'tab_schedule'.tr),
              Tab(text: 'tab_instructor'.tr),
              Tab(text: 'tab_reviews'.tr),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _CourseTabBarHeaderDelegate oldDelegate) => oldDelegate.tabController != tabController;
}

class _CourseTabScrollBody extends StatelessWidget {
  const _CourseTabScrollBody({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}
