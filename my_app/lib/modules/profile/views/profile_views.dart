import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/data/repositories/auth_repository.dart';
import '../../../core/data/repositories/profile_repository.dart';
import '../../auth/widgets/change_email_sheet.dart';
import '../../../core/config/app_flags.dart';
import '../../../core/locale/locale_rebuild.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/session/session_refresh.dart';
import '../../../core/bindings/root_binding.dart';
import '../../../core/config/api_config.dart';
import '../../../core/config/app_debug_log.dart';
import '../../../core/utils/external_launcher.dart';
import '../controllers/my_courses_controller.dart';
import 'my_courses_tab_view.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../theme/app_system_ui.dart';

import '../../../modules/auth/widgets/register_form_widgets.dart';
import '../../../widgets/app_dialog.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/profile_avatar.dart';
import '../controllers/profile_controller.dart';

export 'edit_profile_view.dart';
export 'settings_view.dart';

class ProfileView extends StatelessWidget {
  const ProfileView({super.key});

  static const double _guestAvatarSize = 64;

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<MyCoursesController>()) {
      RootBinding().dependencies();
    }
    return Obx(() {
      final _ = localeRebuildToken;
      return _StatusBarAfterHeader(
        builder: (headerKey) => ListView(
          key: const PageStorageKey('profile_tab'),
          padding: EdgeInsets.zero,
          children: [
            Container(
              key: headerKey,
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: AppGradients.primary,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(AppRadius.lg)),
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Column(
                        children: [
                          Obx(() {
                            ProfileController.ensureRegistered();
                            final storage = Get.find<TokenStorage>();
                            final controller = Get.isRegistered<ProfileController>()
                                ? Get.find<ProfileController>()
                                : null;
                            // الزائر: رأس أقصر (صورة أصغر بلا صورة شخصية فعلية) فتظهر الروابط تحته دون تمرير.
                            return ProfileAvatar(
                              size: storage.isLoggedIn ? 88 : _guestAvatarSize,
                              imageUrl: controller?.displayAvatarUrl ?? storage.userAvatarUrl.value,
                              localPath: controller?.displayAvatarLocalPath,
                              onTap: storage.isLoggedIn
                                  ? () {
                                      ProfileController.ensureRegistered();
                                      Get.find<ProfileController>().pickAvatar();
                                    }
                                  : null,
                            );
                          }),
                          Obx(() => SizedBox(height: Get.find<TokenStorage>().isLoggedIn ? 14 : 8)),
                          Obx(() {
                            final storage = Get.find<TokenStorage>();
                            if (!storage.isLoggedIn) {
                              return Text(
                                'guest_user'.tr,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: AppTextSize.xxl,
                                  fontWeight: FontWeight.w800,
                                ),
                              );
                            }
                            return Text(
                              storage.userName.value ?? 'student'.tr,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: AppTextSize.xxl,
                                fontWeight: FontWeight.w800,
                              ),
                            );
                          }),
                          const SizedBox(height: 4),
                          Obx(() {
                            final storage = Get.find<TokenStorage>();
                            if (!storage.isLoggedIn) {
                              return Text(
                                'guest_mode_subtitle'.tr,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white70),
                              );
                            }
                            final phone = storage.userPhone.value;
                            return Text(
                              phone != null && phone.isNotEmpty ? phone : 'student'.tr,
                              style: const TextStyle(color: Colors.white70),
                            );
                          }),
                        ],
                      ),
                    ),
                    Obx(() => SizedBox(height: Get.find<TokenStorage>().isLoggedIn ? 18 : 14)),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(horizontal: AppLayout.readableInset(context), vertical: 16),
                      decoration: const BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
                        boxShadow: [BoxShadow(color: AppColors.shadowSoft, blurRadius: 16, offset: Offset(0, -4))],
                      ),
                      child: Obx(() {
                        if (!Get.find<TokenStorage>().isLoggedIn) {
                          return SizedBox(
                            width: double.infinity,
                            child: RegisterGradientButton(
                              label: 'login'.tr,
                              onPressed: () => Get.toNamed(AppRoutes.login),
                            ),
                          );
                        }
                        final mc = Get.find<MyCoursesController>();
                        return AppStatsRow(
                          items: [
                            AppStatItem(value: '${mc.confirmed.length}', label: 'stat_active'.tr),
                            AppStatItem(value: '${mc.completed.length}', label: 'stat_completed'.tr),
                            AppStatItem(value: '${mc.pending.length}', label: 'stat_review'.tr),
                          ],
                        );
                      }),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: AppLayout.readableInset(context), vertical: 16),
              child: Obx(() {
                final storage = Get.find<TokenStorage>();
                final settings = ProfileMenuTile(
                  title: 'settings'.tr,
                  icon: Icons.settings_outlined,
                  onTap: () => Get.toNamed(AppRoutes.settings),
                );
                if (!storage.isLoggedIn) {
                  // روابط الموقع نفسها في الإعدادات (ApiConfig) — للزائر هنا أيضاً دون فتح الإعدادات.
                  final lang = Get.locale?.languageCode == 'en' ? 'en' : 'ar';
                  const external = Icon(Icons.open_in_new_rounded, size: 18, color: AppColors.textSecondary);
                  return Column(
                    children: [
                      ProfileMenuTile(
                        title: 'register'.tr,
                        icon: Icons.person_add_alt_1_outlined,
                        onTap: () => Get.toNamed(AppRoutes.register),
                      ),
                      settings,
                      ProfileMenuTile(
                        title: 'contact_us'.tr,
                        icon: Icons.support_agent_rounded,
                        trailing: external,
                        onTap: () => ExternalLauncher.openWebPage(ApiConfig.contactUrl),
                      ),
                      ProfileMenuTile(
                        title: 'privacy_policy'.tr,
                        icon: Icons.privacy_tip_outlined,
                        trailing: external,
                        onTap: () => ExternalLauncher.openWebPage(ApiConfig.privacyUrl(lang)),
                      ),
                      ProfileMenuTile(
                        title: 'terms_of_use'.tr,
                        icon: Icons.description_outlined,
                        trailing: external,
                        onTap: () => ExternalLauncher.openWebPage(ApiConfig.termsUrl(lang)),
                      ),
                    ],
                  );
                }
                // يظهر فقط إن أكّد الخادم أن الرقم غير مُتحقَّق منه (null = غير معروف → لا نزعج المستخدم).
                // والخادم يفعّل الـ SMS أو يوقفه (`phone_verification_available`).
                final needsPhoneVerification =
                    storage.phoneVerificationAvailable.value && storage.phoneVerified.value == false;
                // البريد اختياري: بلا بريد «أضف بريداً»، غير مؤكد «أكّد بريدك»، مؤكد «تغيير البريد».
                final hasEmail = storage.hasEmail.value;
                final canAddEmail = AppFlags.emailVerificationEnabled && hasEmail == false;
                final needsEmailVerification =
                    AppFlags.emailVerificationEnabled && hasEmail != false && storage.emailVerified.value == false;
                // البريد غير المؤكد يُعدَّل من شاشة التأكيد نفسها؛ المؤكد من هنا.
                final canChangeEmail =
                    AppFlags.emailVerificationEnabled && hasEmail != false && storage.emailVerified.value == true;
                return Column(
                  children: [
                    if (canAddEmail)
                      ProfileMenuTile(
                        title: 'add_email'.tr,
                        icon: Icons.alternate_email_rounded,
                        onTap: () => _changeEmail(context, adding: true),
                      ),
                    if (needsEmailVerification)
                      ProfileMenuTile(
                        title: 'verify_email_title'.tr,
                        icon: Icons.mark_email_unread_outlined,
                        onTap: () => Get.toNamed(AppRoutes.emailVerification),
                      ),
                    if (needsPhoneVerification)
                      ProfileMenuTile(
                        title: 'verify_phone_title'.tr,
                        icon: Icons.verified_user_outlined,
                        onTap: () => Get.toNamed(AppRoutes.phoneVerification, arguments: storage.userPhone.value),
                      ),
                    ProfileMenuTile(
                      title: 'profile_edit'.tr,
                      icon: Icons.edit_outlined,
                      onTap: () => Get.toNamed(AppRoutes.editProfile),
                    ),
                    if (canChangeEmail)
                      ProfileMenuTile(
                        title: 'change_email'.tr,
                        icon: Icons.alternate_email_rounded,
                        onTap: () => _changeEmail(context),
                      ),
                    ProfileMenuTile(
                      title: 'favorites_title'.tr,
                      icon: Icons.favorite_rounded,
                      onTap: () => Get.toNamed(AppRoutes.favorites),
                    ),
                    ProfileMenuTile(
                      title: 'my_courses'.tr,
                      icon: Icons.menu_book_outlined,
                      onTap: () => AppNavigation.switchToTab(3),
                    ),
                    settings,
                    ProfileMenuTile(
                      title: 'logout'.tr,
                      icon: Icons.logout_rounded,
                      destructive: true,
                      trailing: const SizedBox.shrink(),
                      onTap: () => _confirmAndLogout(),
                    ),
                  ],
                );
              }),
            ),
            SizedBox(height: AppLayout.scrollBottomInset(context, rootTab: true)),
          ],
        ),
      );
    });
  }
}

/// الرأس البنفسجي يتمرّر مع الصفحة، فبعده تصير كتابة شريط الحالة داكنة فوق شريط بلون الصفحة —
/// كانت تبقى بيضاء فوق خلفية فاتحة فلا تُقرأ الساعة ولا البطارية.
class _StatusBarAfterHeader extends StatefulWidget {
  const _StatusBarAfterHeader({required this.builder});

  final Widget Function(Key headerKey) builder;

  @override
  State<_StatusBarAfterHeader> createState() => _StatusBarAfterHeaderState();
}

class _StatusBarAfterHeaderState extends State<_StatusBarAfterHeader> {
  final _header = GlobalKey();
  bool _past = false;

  bool _onMetrics(ScrollMetrics metrics) {
    // الرأس خرج من الشاشة وتخلّصت منه القائمة: نبقي الحالة كما هي.
    final height = _header.currentContext?.size?.height;
    if (metrics.axis != Axis.vertical || height == null) return false;
    final past = metrics.pixels > height - MediaQuery.paddingOf(context).top;
    if (past != _past) setState(() => _past = past);
    return false;
  }

  @override
  Widget build(BuildContext context) => AppStatusBar(
    lightIcons: !_past,
    child: Stack(
      children: [
        NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) => _onMetrics(n.metrics),
          child: widget.builder(_header),
        ),
        if (_past)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.paddingOf(context).top,
            child: const ColoredBox(key: ValueKey('profile_status_strip'), color: AppColors.surface),
          ),
      ],
    ),
  );
}

/// تغيير بريد مؤكد، أو إضافة بريد لحساب بلا بريد ([adding]): كلمة المرور الحالية، ثم يصبح البريد
/// الجديد غير مؤكد وتُفتح شاشة الرمز له.
Future<void> _changeEmail(BuildContext context, {bool adding = false}) async {
  ProfileController.ensureRegistered();
  final current = adding ? '' : Get.find<ProfileController>().currentEmail;
  var changedTo = '';
  final saved = await showChangeEmailSheet(
    context,
    initialEmail: current,
    title: adding ? 'add_email'.tr : null,
    onSubmit: (email, password) async {
      final next = email.trim();
      final invalid = ProfileRepository.emailChangeFieldErrors(next, password);
      if (next.toLowerCase() == current.toLowerCase() && invalid?['email'] == null) return null;
      final errors = await Get.find<ProfileRepository>().changeEmail(next, password);
      if (errors == null) changedTo = next;
      return errors;
    },
  );
  if (saved && changedTo.isNotEmpty) {
    unawaited(Get.toNamed(AppRoutes.emailVerification, arguments: {'email': changedTo, 'sendOnOpen': true}));
  }
}

Future<void> _confirmAndLogout() async {
  if (!await confirmLogoutDialog()) return;
  // فشل أي خطوة تنظيف لا يمنع الخروج: كان يُبقي التوكن محفوظاً والمستخدم في حسابه.
  try {
    await SessionRefresh.onLogout();
  } catch (e) {
    AppDebugLog.api('logout', 'local cleanup failed: $e');
  }
  try {
    await Get.find<AuthRepository>().logout();
  } finally {
    AppNavigation.enterAsGuest();
    SessionRefresh.reloadAsGuest();
  }
}

class MyCoursesView extends GetView<MyCoursesController> {
  const MyCoursesView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: MyCoursesTabView());
  }
}
