import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../theme/app_fonts.dart';
import '../../../core/data/repositories/auth_repository.dart';
import '../../../core/data/repositories/profile_repository.dart';
import '../../auth/widgets/change_email_sheet.dart';
import '../../../core/config/app_flags.dart';
import '../../../core/locale/locale_controller.dart';
import '../../../core/locale/locale_rebuild.dart';
import '../../../core/responsive/responsive.dart';
import '../../../core/services/push_notification_service.dart';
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

import '../../../modules/auth/widgets/register_form_widgets.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/profile_avatar.dart';
import '../controllers/profile_controller.dart';
import '../../../widgets/clipped_text.dart';

export 'edit_profile_view.dart';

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
      return ListView(
        key: const PageStorageKey('profile_tab'),
        padding: EdgeInsets.zero,
        children: [
          Container(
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
                    onTap: () => _confirmAndLogout(context),
                  ),
                ],
              );
            }),
          ),
          SizedBox(height: AppLayout.scrollBottomInset(context, rootTab: true)),
        ],
      );
    });
  }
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

Future<void> _confirmAndLogout(BuildContext context) async {
  final confirmed = await Get.dialog<bool>(
    AlertDialog(
      title: Text('logout_confirm_title'.tr),
      content: Text('logout_confirm_message'.tr),
      actions: [
        TextButton(onPressed: () => Get.back(result: false), child: Text('cancel'.tr)),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(96, 46)),
          onPressed: () => Get.back(result: true),
          child: Text('confirm'.tr),
        ),
      ],
    ),
    barrierDismissible: false,
  );
  if (confirmed != true) return;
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

class SettingsView extends GetView<LocaleController> {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = localeRebuildToken;
      return Scaffold(
        appBar: AppBar(title: ClippedText('settings'.tr)),
        body: AppMaxWidth(
          child: ListView(
            // آخر صف («حذف الحساب») لا يختفي خلف شريط التنقّل (Android 15+ يرسم التطبيق حتى حافة الشاشة).
            padding: EdgeInsets.fromLTRB(16, 16, 16, AppLayout.scrollBottomInset(context)),
            children: [
              SoftCard(
                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                child: Column(
                  children: [
                    const AppLogo(height: 52, alignment: Alignment.center),
                    const SizedBox(height: 10),
                    Text('app_tagline'.tr, style: AppTypography.pageSubtitle(), textAlign: TextAlign.center),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SoftCard(
                child: kIsWeb
                    ? SwitchListTile(
                        value: false,
                        onChanged: null,
                        title: Text('notifications_setting'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('notifications_web_unavailable'.tr),
                      )
                    : Obx(() {
                        final push = Get.find<PushNotificationService>();
                        final enabled = push.notificationsEnabled.value;
                        final permitted = push.notificationsPermissionGranted.value;
                        String subtitle;
                        if (!enabled) {
                          subtitle = 'notifications_setting_off'.tr;
                        } else if (!permitted) {
                          subtitle = 'notifications_permission_denied'.tr;
                        } else {
                          subtitle = 'notifications_setting_on'.tr;
                        }
                        return SwitchListTile(
                          value: enabled && permitted,
                          onChanged: push.isToggling.value ? null : push.setNotificationsEnabled,
                          title: Text('notifications_setting'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(subtitle),
                        );
                      }),
              ),
              const SizedBox(height: 12),
              SoftCard(
                child: Column(
                  children: [
                    Obx(
                      () => ListTile(
                        leading: const Icon(Icons.language_rounded, color: AppColors.primary),
                        title: Text('language'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
                        trailing: Text(
                          controller.languageLabel,
                          style: const TextStyle(color: AppColors.textSecondary),
                        ),
                        onTap: () => controller.showLanguagePicker(context),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.privacy_tip_outlined, color: AppColors.primary),
                      title: Text('privacy_policy'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
                      trailing: const Icon(Icons.open_in_new_rounded, size: 18, color: AppColors.textSecondary),
                      onTap: () => ExternalLauncher.openWebPage(ApiConfig.privacyUrl(controller.code.value)),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.description_outlined, color: AppColors.primary),
                      title: Text('terms_of_use'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
                      trailing: const Icon(Icons.open_in_new_rounded, size: 18, color: AppColors.textSecondary),
                      onTap: () => ExternalLauncher.openWebPage(ApiConfig.termsUrl(controller.code.value)),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.support_agent_rounded, color: AppColors.primary),
                      title: Text('contact_us'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
                      trailing: const Icon(Icons.open_in_new_rounded, size: 18, color: AppColors.textSecondary),
                      onTap: () => ExternalLauncher.openWebPage(ApiConfig.contactUrl),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.info_outline_rounded, color: AppColors.primary),
                      title: Text('about_app'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
                      onTap: () =>
                          Get.to(() => _SettingsDocumentView(title: 'about_app'.tr, body: 'about_app_body'.tr)),
                    ),
                  ],
                ),
              ),
              if (Get.find<TokenStorage>().isLoggedIn) ...[
                const SizedBox(height: 12),
                SoftCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    shape: SoftCard.shape,
                    leading: const Icon(Icons.lock_reset_rounded, color: AppColors.primary),
                    title: Text('change_password'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
                    trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                    onTap: () => Get.toNamed(AppRoutes.changePassword),
                  ),
                ),
                const SizedBox(height: 12),
                SoftCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    shape: SoftCard.shape,
                    leading: const Icon(Icons.delete_forever_rounded, color: AppColors.danger),
                    title: Text(
                      'delete_account'.tr,
                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.danger),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                    onTap: () => Get.toNamed(AppRoutes.deleteAccount),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    });
  }
}

class _SettingsDocumentView extends StatelessWidget {
  const _SettingsDocumentView({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: ClippedText(title)),
      body: AppMaxWidth(
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 20, 20, AppLayout.scrollBottomInset(context)),
          children: [
            SoftCard(
              padding: const EdgeInsets.all(20),
              child: Text(
                body,
                style: AppFonts.tajawal(fontSize: AppTextSize.lg, height: 1.65, color: AppColors.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
