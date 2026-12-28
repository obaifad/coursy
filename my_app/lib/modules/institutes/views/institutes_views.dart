import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../theme/app_motion.dart';

import '../../../core/locale/plural.dart';

import '../../../core/locale/locale_rebuild.dart';
import '../../../core/models/app_models.dart';
import '../../../core/models/json_helpers.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/app_skeletons.dart';
import '../../../widgets/app_widgets.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/filter_chips.dart';
import '../../../theme/app_system_ui.dart';
import '../controllers/institutes_controller.dart';
import '../widgets/institute_detail_hero.dart';
import 'institute_reviews_tab.dart';
import '../../../widgets/clipped_text.dart';

/// رأس العلامة ينطوي مع التمرير وشريط المحافظات يلتصق تحته؛ المعاهد بطاقات صفّية مضغوطة.
class InstitutesView extends GetView<InstitutesController> {
  const InstitutesView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = localeRebuildToken;
      // لقطة واحدة لكل بناء يُحسب منها itemCount وتُقرأ منها العناصر: القائمة تُبنى لاحقاً أثناء التمرير،
      // وقراءة controller.institutes[i] بعد تغيّرها كانت ترمي RangeError (سجلّ نسخة الإصدار).
      final institutes = controller.institutes.toList(growable: false);
      final hasMore = controller.hasMore.value;
      final loadingMore = controller.isLoadingMore.value;
      final error = controller.errorMessage.value;
      final selectedCityId = controller.selectedCityId.value;
      final hPad = AppLayout.readableInset(context);
      return RefreshIndicator(
        onRefresh: controller.refreshAll,
        edgeOffset: MediaQuery.paddingOf(context).top + AppBrandSliverAppBar.toolbarHeight,
        child: CustomScrollView(
          key: const PageStorageKey('institutes_tab'),
          controller: controller.scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            AppBrandSliverAppBar(
              title: 'institutes_title'.tr,
              badge: institutes.isEmpty ? null : pluralTr('city_institutes_count', controller.displayCount),
            ),
            // أقل من مدينتين: لا فلاتر (HorizontalCityFilters يخفي نفسه) — ولا شريط فارغ ملتصق بحشوته.
            if (controller.cities.length >= 2)
              PinnedHeaderSliver(
                child: ColoredBox(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 8),
                    child: HorizontalCityFilters(
                      // نسخة تُقرأ داخل Obx: وصول المدن لاحقاً يعيد البناء.
                      cities: controller.cities.toList(growable: false),
                      selectedId: selectedCityId,
                      onSelected: controller.selectCity,
                    ),
                  ),
                ),
              ),
            if (selectedCityId != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: hPad),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: () {
                        final city = controller.cities.firstWhereOrNull((c) => c.id == selectedCityId);
                        if (city != null) {
                          Get.toNamed(AppRoutes.cityDetails, arguments: {'id': city.id, 'name': city.name});
                        }
                      },
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: Text('city_details_btn'.tr),
                    ),
                  ),
                ),
              ),
            if (controller.isLoading.value && institutes.isEmpty)
              AppSliverInstituteListSkeleton(padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 24))
            else if (institutes.isEmpty && error != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: AppLoadErrorState(message: error, onRetry: controller.loadInstitutes),
              )
            else if (institutes.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: AppEmptyState(message: 'no_institutes'.tr, icon: Icons.apartment_outlined),
              )
            else
              SliverPadding(
                padding: AppLayout.scrollPadding(context, rootTab: true, top: 4),
                sliver: StaggerGroup(
                  key: ValueKey(selectedCityId),
                  child: SliverList.separated(
                    itemCount: institutes.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      if (i == institutes.length) {
                        return AppLoadMoreFooter(
                          hasMore: hasMore,
                          isLoading: loadingMore,
                          failed: controller.loadMoreFailed.value,
                          onLoadMore: controller.loadMoreInstitutes,
                        );
                      }
                      final institute = institutes[i];
                      return StaggerEntrance(
                        index: i,
                        child: InstituteListCard(
                          institute: institute,
                          onTap: () => Get.toNamed(AppRoutes.instituteDetails, arguments: institute),
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }
}

class InstituteDetailsView extends GetView<InstituteDetailsController> {
  const InstituteDetailsView({super.key, required this.controllerTag});

  /// وسم متحكّم هذه الصفحة (انظر RouteScopedTag).
  final String controllerTag;

  @override
  String? get tag => controllerTag;

  @override
  Widget build(BuildContext context) {
    // لا يقرأ هذا الـ Obx بيانات المعهد نفسها (فقط: هل وصلت؟): كان كل تحديث لها (وصول التفاصيل، عدد
    // الدورات، إرسال تقييم) يعيد بناء الصفحة كلها — الرأس وشريط التبويبات وجسمها — ولو أثناء تبديل التبويب.
    // الرأس والعنوان يتابعانها بـ Obx خاص بهما، وكل تبويب يتابع ما يعرضه.
    return Obx(() {
      final _ = localeRebuildToken;
      final hasItem = controller.hasInstitute.value;
      if (controller.isLoading.value && !hasItem) {
        return const Scaffold(body: AppDetailSkeleton());
      }
      final detailsError = controller.detailsError.value;
      if (!hasItem && detailsError != null) {
        return Scaffold(
          appBar: AppBar(title: ClippedText('institute_details'.tr)),
          body: AppLoadErrorState(message: detailsError, onRetry: controller.loadDetails),
        );
      }
      return DefaultTabController(
        length: 4,
        // الضغط على تبويب ينقل فوراً: انزلاق 300ms كان يُبقي التبويب السابق ظاهراً وهو يخرج. السحب بالإصبع
        // يبقى كما هو.
        animationDuration: Duration.zero,
        child: Scaffold(
          body: Builder(
            builder: (context) => CollapsingHeroScope(
              collapseOffset: () {
                final item = controller.institute.value;
                return item == null ? 0 : InstituteDetailHero.collapseOffset(context, item);
              },
              // لا AppHeaderSnap: الرأس طويل ومحتواه يمرّ كاملاً تحت الشريط، فإكمال طيّه وحده كان يقفز بالصفحة.
              builder: (context, collapsed) => NestedScrollView(
                headerSliverBuilder: (context, inner) => [
                  // الجزء المثبّت (الشريط والتبويبات) يُحسب في كل تبويب ([AppNestedTabScrollView]).
                  SliverOverlapAbsorber(
                    handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
                    sliver: _InstituteHeaderBar(controller: controller, collapsed: collapsed),
                  ),
                ],
                // لكل تبويب موضع تمريره المحفوظ (يعود إليه حين يُبنى من جديد). لا keep-alive: NestedScrollView
                // يحرّك كل القوائم الموصولة به معاً، فتبويب حيّ مخفي كان يُمرَّر مع الظاهر.
                body: TabBarView(
                  children: [
                    KeyedSubtree(
                      key: const PageStorageKey('institute-info'),
                      child: _InfoTab(controller: controller),
                    ),
                    KeyedSubtree(
                      key: const PageStorageKey('institute-courses'),
                      child: _CoursesTab(controller: controller),
                    ),
                    KeyedSubtree(
                      key: const PageStorageKey('institute-instructors'),
                      child: _InstructorsTab(controller: controller),
                    ),
                    KeyedSubtree(
                      key: const PageStorageKey('institute-reviews'),
                      child: InstituteReviewsTab(controller: controller),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// الشريط العلوي الممتد وتبويباته. وصول بيانات المعهد يغيّر الرأس وارتفاعه، والتبويبات ([_tabs]) تبقى
/// الودجت نفسه فلا تُبنى من جديد معه.
class _InstituteHeaderBar extends StatefulWidget {
  const _InstituteHeaderBar({required this.controller, required this.collapsed});

  final InstituteDetailsController controller;
  final bool collapsed;

  @override
  State<_InstituteHeaderBar> createState() => _InstituteHeaderBarState();
}

class _InstituteHeaderBarState extends State<_InstituteHeaderBar> {
  late PreferredSizeWidget _tabs = _buildTabs();

  @override
  void didUpdateWidget(_InstituteHeaderBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _tabs = _buildTabs();
  }

  PreferredSizeWidget _buildTabs() => PreferredSize(
    preferredSize: const Size.fromHeight(AppDetailHero.tabBarHeight),
    child: ColoredBox(
      color: AppColors.surface,
      child: Builder(
        builder: (context) => Padding(
          padding: AppTabBarSection.padding,
          child: AppSegmentedTabBar(
            controller: DefaultTabController.of(context),
            tabs: [
              Tab(text: 'tab_info'.tr),
              Tab(text: 'tab_courses'.tr),
              Tab(text: 'tab_instructors'.tr),
              Tab(text: 'tab_reviews'.tr),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final collapsed = widget.collapsed;
    return Obx(() {
      final institute = widget.controller.institute.value;
      final coursesCount = widget.controller.displayedCoursesCount;
      return SliverAppBar(
        expandedHeight: institute == null ? null : InstituteDetailHero.expandedHeight(context, institute),
        pinned: true,
        backgroundColor: AppColors.surface,
        // الغلاف مفتّح خلف شريط الحالة دائماً: أيقونات داكنة قبل الطيّ وبعده.
        systemOverlayStyle: AppSystemUi.darkIcons,
        automaticallyImplyLeading: false,
        leading: (ModalRoute.of(context)?.canPop ?? false) ? const Center(child: AppBackButton()) : null,
        titleTextStyle: HeroAppBarStyle.title(true),
        // الاسم في الشريط بعد انطواء الغلاف فقط: قبله ظاهر في الورقة.
        title: ExcludeSemantics(
          excluding: !collapsed,
          child: AnimatedOpacity(
            opacity: collapsed ? 1 : 0,
            duration: AppMotion.fast,
            child: ClippedText(institute?.name ?? 'institute_details'.tr, maxLines: 1),
          ),
        ),
        flexibleSpace: Stack(
          fit: StackFit.expand,
          children: [
            FlexibleSpaceBar(
              collapseMode: CollapseMode.pin,
              background: institute == null
                  ? null
                  : InstituteDetailHero(institute: institute, coursesCount: coursesCount),
            ),
            // خلفية الشريط بعد الطيّ: يمرّ محتوى الورقة تحتها لا تحت العنوان.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: MediaQuery.paddingOf(context).top + kToolbarHeight,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: collapsed ? 1 : 0,
                  duration: AppMotion.fast,
                  child: const ColoredBox(color: AppColors.surface),
                ),
              ),
            ),
          ],
        ),
        bottom: _tabs,
      );
    });
  }
}

class _InfoTab extends StatelessWidget {
  const _InfoTab({required this.controller});
  final InstituteDetailsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = localeRebuildToken;
      final institute = controller.institute.value;
      final address = institute?.address?.trim();
      final showAddress = address != null && address.isNotEmpty && !JsonHelpers.looksLikeCoordinates(address);

      return AppNestedTabScrollView(
        slivers: [
          SliverPadding(
            padding: AppLayout.scrollPadding(context, top: 16),
            sliver: SliverList.list(
              children: [
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('about_institute'.tr, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 10),
                      Text(
                        institute?.description ?? 'institute_default_desc'.tr,
                        style: const TextStyle(color: AppColors.textSecondary, height: 1.45),
                      ),
                      // المدينة وعدد الدورات والتواصل والخريطة في رأس الصفحة.
                      if (showAddress) ...[
                        const Divider(height: 28, color: AppColors.borderNeutral),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.location_on_outlined, color: AppColors.primary, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                address,
                                style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                // الدورات في تبويبها فقط.
                if (institute != null && _InstituteLinksCard.hasLinks(institute)) ...[
                  const SizedBox(height: 14),
                  _InstituteLinksCard(institute: institute),
                ],
              ],
            ),
          ),
        ],
      );
    });
  }
}

/// روابط المعهد (الموقع وحسابات التواصل). الاتصال وواتساب والخريطة في رأس الصفحة.
class _InstituteLinksCard extends StatelessWidget {
  const _InstituteLinksCard({required this.institute});

  static bool hasLinks(InstituteModel institute) =>
      institute.website != null || institute.facebook != null || institute.instagram != null;

  final InstituteModel institute;

  @override
  Widget build(BuildContext context) {
    final actions = <({IconData icon, String label, VoidCallback onTap})>[
      if (institute.website != null)
        (
          icon: Icons.language_rounded,
          label: 'contact_website'.tr,
          onTap: () => ExternalLauncher.openWebPage(institute.website!),
        ),
      if (institute.facebook != null)
        (
          icon: Icons.facebook_rounded,
          label: 'contact_facebook'.tr,
          onTap: () => ExternalLauncher.openWebPage(institute.facebook!),
        ),
      if (institute.instagram != null)
        (
          icon: Icons.photo_camera_outlined,
          label: 'contact_instagram'.tr,
          onTap: () => ExternalLauncher.openWebPage(institute.instagram!),
        ),
    ];
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('institute_contact_title'.tr, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in actions)
                OutlinedButton.icon(
                  onPressed: a.onTap,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
                  ),
                  icon: Icon(a.icon, size: 18),
                  label: Text(a.label),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CoursesTab extends StatelessWidget {
  const _CoursesTab({required this.controller});
  final InstituteDetailsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = localeRebuildToken;
      // لقطة واحدة للعدد والعناصر (القائمة تُبنى أثناء التمرير وقد تتغير القائمة الأصلية بينهما).
      final courses = controller.courses.toList();
      final error = controller.coursesError.value;
      if (courses.isEmpty && error != null) {
        return AppNestedTabScrollView(
          slivers: [
            AppEmptyState.sliver(
              message: error,
              icon: Icons.cloud_off_outlined,
              action: FilledButton(onPressed: controller.loadDetails, child: Text('retry'.tr)),
            ),
          ],
        );
      }
      final padding = AppLayout.scrollPadding(context, top: 16);
      if (courses.isEmpty && controller.isLoading.value) {
        // هيكل البطاقات الصفّية بحشوة القائمة نفسها: لا قفزة عند وصول الدورات.
        return AppNestedTabScrollView(
          physics: const NeverScrollableScrollPhysics(),
          slivers: [AppSliverCourseListSkeleton(itemCount: 3, padding: padding, showInstitute: false)],
        );
      }
      if (courses.isEmpty) {
        return AppNestedTabScrollView(
          slivers: [AppEmptyState.sliver(message: 'no_courses_for_institute'.tr, icon: Icons.menu_book_outlined)],
        );
      }
      return AppNestedTabScrollView(
        slivers: [
          SliverPadding(
            padding: padding,
            sliver: SliverList.builder(
              itemCount: courses.length,
              itemBuilder: (_, i) {
                final c = courses[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: CourseListCard(
                    course: c,
                    // اسم المعهد في رأس الصفحة نفسها.
                    showInstitute: false,
                    onTap: () => Get.toNamed(AppRoutes.courseDetails, arguments: c),
                  ),
                );
              },
            ),
          ),
        ],
      );
    });
  }
}

class _InstructorsTab extends StatelessWidget {
  const _InstructorsTab({required this.controller});
  final InstituteDetailsController controller;

  /// شريط المواد (44) ومسافته، ناقص فرق حشوة القائمة تحته.
  static const double _filterHeight = 12 + 44 - 4;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = localeRebuildToken;
      final instructors = controller.instructors.toList();
      final error = controller.instructorsError.value;
      if (instructors.isEmpty && error != null) {
        return AppNestedTabScrollView(
          slivers: [
            AppEmptyState.sliver(
              message: error,
              icon: Icons.cloud_off_outlined,
              action: FilledButton(onPressed: controller.loadDetails, child: Text('retry'.tr)),
            ),
          ],
        );
      }
      final padding = AppLayout.scrollPadding(context, top: 16);
      if (instructors.isEmpty && controller.isLoading.value) {
        // بطاقة المدرّس الحقيقية ببيانات وهمية وبحشوة القائمة نفسها: لا قفزة عند وصول المدرّسين.
        return AppNestedTabScrollView(
          physics: const NeverScrollableScrollPhysics(),
          slivers: [
            // مكان شريط المواد محجوز.
            const SliverToBoxAdapter(child: SizedBox(height: _filterHeight)),
            AppSliverInstructorListSkeleton(itemCount: 5, padding: padding, atInstitute: true),
          ],
        );
      }
      if (instructors.isEmpty) {
        return AppNestedTabScrollView(
          slivers: [
            AppEmptyState.sliver(message: 'no_instructors_for_institute'.tr, icon: Icons.person_outline_rounded),
          ],
        );
      }
      final subjects = controller.instructorSubjects;
      final selected = controller.selectedInstructorSubject.value;
      final shown = controller.instructorsOfSubject(selected);
      final coursesOf = controller.coursesCountByInstructor;
      return AppNestedTabScrollView(
        slivers: [
          // معهد بمادة واحدة لا يحتاج فلتراً.
          if (subjects.length > 1)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: AppLabelChipsRow<String?>(
                  edgeInset: AppLayout.horizontalPage(context),
                  selected: subjects.any((s) => s.key == selected) ? selected : null,
                  onSelected: (key) => controller.selectedInstructorSubject.value = key,
                  options: [
                    (value: null, label: '${'filter_all'.tr} ${instructors.length}'),
                    for (final s in subjects) (value: s.key, label: '${s.label} ${s.count}'),
                  ],
                ),
              ),
            ),
          SliverPadding(
            padding: subjects.length > 1 ? AppLayout.scrollPadding(context, top: 12) : padding,
            sliver: SliverList.builder(
              itemCount: shown.length,
              itemBuilder: (_, i) {
                final ins = shown[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PrivateInstructorListCard(
                    instructor: ins,
                    coursesCount: coursesOf[ins.id],
                    onTap: () => Get.toNamed(AppRoutes.instructorDetails, arguments: ins),
                  ),
                );
              },
            ),
          ),
        ],
      );
    });
  }
}
