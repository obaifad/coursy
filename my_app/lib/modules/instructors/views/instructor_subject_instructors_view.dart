import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/utils/course_subject.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_system_ui.dart';
import '../../../widgets/app_skeletons.dart';
import '../../../widgets/design_system.dart';
import '../controllers/instructor_subject_instructors_controller.dart';
import '../../../core/locale/plural.dart';

class InstructorSubjectInstructorsView extends GetView<InstructorSubjectInstructorsController> {
  const InstructorSubjectInstructorsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isLoading = controller.isLoading.value;
      // لقطة واحدة للعدد والعناصر (القائمة تُبنى أثناء التمرير).
      final instructors = controller.instructors.toList();
      final title = controller.title.value;
      final count = controller.instructorsCount.value;
      final error = controller.errorMessage.value;

      final Widget content;
      if (isLoading) {
        // بطاقة المدرّس الحقيقية ببيانات وهمية وبحشوة القائمة نفسها: لا قفزة عند وصول البيانات.
        content = AppSliverInstructorListSkeleton(itemCount: 4, padding: AppLayout.scrollPadding(context, top: 16));
      } else if (error != null && instructors.isEmpty) {
        // كان نصاً فقط بلا «إعادة المحاولة».
        content = SliverFillRemaining(
          hasScrollBody: false,
          child: AppLoadErrorState(message: error, onRetry: controller.loadInstructors),
        );
      } else if (instructors.isEmpty) {
        content = SliverFillRemaining(
          hasScrollBody: false,
          child: AppEmptyState(message: 'no_instructors_in_subject'.tr, icon: Icons.person_search_outlined),
        );
      } else {
        content = SliverPadding(
          padding: AppLayout.scrollPadding(context, top: 16),
          sliver: SliverList.separated(
            itemCount: instructors.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) {
              final item = instructors[i];
              return PrivateInstructorListCard(
                instructor: item,
                onTap: () => Get.toNamed(AppRoutes.instructorDetails, arguments: item),
              );
            },
          ),
        );
      }

      // الرأس البنفسجي يمتد تحت شريط الحالة (ظاهر أثناء التحميل أيضاً) ويختفي عند النزول.
      return AppStatusBar(
        lightIcons: true,
        child: Scaffold(
          backgroundColor: AppColors.surface,
          body: AppScrollAwayHeaderView(
            onRefresh: controller.loadInstructors,
            header: AppHeroHeader(
              title: title,
              subtitle: count > 0 ? pluralTr('private_instructor_count', count) : 'instructor_subject_subtitle'.tr,
              subject: courseSubjectOf(titleAr: title),
              onBack: Get.back,
            ),
            slivers: [
              content,
              if (!isLoading && instructors.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: AppLayout.scrollBottomInset(context)),
                    child: Obx(
                      () => AppLoadMoreFooter(
                        hasMore: controller.hasMore.value,
                        isLoading: controller.isLoadingMore.value,
                        failed: false,
                        onLoadMore: controller.loadMore,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }
}
