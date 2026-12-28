import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/config/api_config.dart';
import '../../../core/locale/locale_controller.dart';
import '../../../core/locale/locale_rebuild.dart';
import '../../../core/responsive/responsive.dart';
import '../../../core/services/push_notification_service.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../theme/app_system_ui.dart';
import '../../../widgets/design_system.dart';
import '../widgets/profile_page_parts.dart';

/// الإعدادات: الإشعارات واللغة أولاً، ثم الأمان، ثم المساعدة؛ وحذف الحساب وحده في آخر الصفحة.
class SettingsView extends GetView<LocaleController> {
  const SettingsView({super.key});

  /// ما تنزله الخلفية البنفسجية خلف أول بطاقة.
  static const double _cardOverlap = 48;

  @override
  Widget build(BuildContext context) {
    return AppStatusBar(
      lightIcons: true,
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: Obx(() {
          final _ = localeRebuildToken;
          final loggedIn = Get.find<TokenStorage>().isLoggedIn;
          return Column(
            children: [
              ProfileTopBar(title: 'settings'.tr),
              Expanded(
                child: CustomScrollView(
                  physics: const ClampingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: CustomPaint(
                        painter: const ProfileBackdropPainter(_cardOverlap),
                        child: _constrained(
                          context,
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 8),
                              const ProfileRowsCard(children: [_NotificationsRow(), _LanguageRow()]),
                              if (loggedIn)
                                ProfileRowsCard(
                                  title: 'settings_security'.tr,
                                  children: [
                                    _LinkRow(
                                      icon: Icons.lock_reset_rounded,
                                      label: 'change_password'.tr,
                                      onTap: () => Get.toNamed(AppRoutes.changePassword),
                                    ),
                                  ],
                                ),
                              ProfileRowsCard(
                                title: 'settings_help'.tr,
                                children: [
                                  _LinkRow(
                                    icon: Icons.support_agent_rounded,
                                    label: 'contact_us'.tr,
                                    external: true,
                                    onTap: () => ExternalLauncher.openWebPage(ApiConfig.contactUrl),
                                  ),
                                  _LinkRow(
                                    icon: Icons.info_outline_rounded,
                                    label: 'about_app'.tr,
                                    onTap: () => Get.to(
                                      () => _SettingsDocumentView(title: 'about_app'.tr, body: 'about_app_body'.tr),
                                    ),
                                  ),
                                  _LinkRow(
                                    icon: Icons.privacy_tip_outlined,
                                    label: 'privacy_policy'.tr,
                                    external: true,
                                    onTap: () =>
                                        ExternalLauncher.openWebPage(ApiConfig.privacyUrl(controller.code.value)),
                                  ),
                                  _LinkRow(
                                    icon: Icons.description_outlined,
                                    label: 'terms_of_use'.tr,
                                    external: true,
                                    onTap: () =>
                                        ExternalLauncher.openWebPage(ApiConfig.termsUrl(controller.code.value)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // في أسفل الشاشة حين تتسع، وتحت البطاقات حين يطول المحتوى.
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16, 20, 16, AppLayout.scrollBottomInset(context)),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (loggedIn)
                              TextButton.icon(
                                onPressed: () => Get.toNamed(AppRoutes.deleteAccount),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.danger,
                                  minimumSize: const Size(48, 48),
                                  textStyle: AppFonts.tajawal(fontSize: AppTextSize.md, fontWeight: FontWeight.w700),
                                ),
                                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                                label: Text('delete_account'.tr),
                              ),
                            const _VersionLine(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _constrained(BuildContext context, Widget child) => AppMaxWidth(
    maxWidth: ResponsiveModals.dialogMaxWidth(context),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: child),
  );
}

class _NotificationsRow extends StatelessWidget {
  const _NotificationsRow();

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return _SwitchRow(subtitle: 'notifications_web_unavailable'.tr, value: false, onChanged: null);
    }
    return Obx(() {
      final push = Get.find<PushNotificationService>();
      final enabled = push.notificationsEnabled.value;
      final permitted = push.notificationsPermissionGranted.value;
      return _SwitchRow(
        subtitle: !enabled
            ? 'notifications_setting_off'.tr
            : permitted
            ? 'notifications_setting_on'.tr
            : 'notifications_permission_denied'.tr,
        value: enabled && permitted,
        onChanged: push.isToggling.value ? null : push.setNotificationsEnabled,
      );
    });
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.subtitle, required this.value, required this.onChanged});

  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: _RowBody(
          icon: value ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
          label: 'notifications_setting'.tr,
          subtitle: subtitle,
          // شغّال = بنفسجي، ومطفأ = رمادي فاتح: كان الشغّال رمادياً غامقاً يُظن مطفأ.
          trailing: Switch(
            value: value,
            onChanged: onChanged,
            thumbColor: const WidgetStatePropertyAll(Colors.white),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
            trackColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected) ? AppColors.primaryStrong : AppColors.borderStrong,
            ),
          ),
        ),
      ),
    );
  }
}

/// العربية | English: ضغطة واحدة تبدّل اللغة.
class _LanguageRow extends GetView<LocaleController> {
  const _LanguageRow();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final code = controller.code.value;
      return _RowBody(
        icon: Icons.language_rounded,
        label: 'language'.tr,
        // شاشة ضيقة مع خط كبير: الزرّان تحت الاسم بدل كسر كلمته.
        stacked: MediaQuery.sizeOf(context).width / CourseCardMetrics.textScaleOf(context) < 280,
        trailing: DecoratedBox(
          decoration: const BoxDecoration(color: AppColors.surfaceVariant, borderRadius: AppCorners.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (value, label) in [('ar', 'lang_arabic'.tr), ('en', 'lang_english'.tr)])
                  _LanguageSegment(
                    label: label,
                    selected: code == value,
                    onTap: () {
                      if (code == value) return;
                      HapticFeedback.selectionClick();
                      controller.setLocale(value);
                    },
                  ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _LanguageSegment extends StatelessWidget {
  const _LanguageSegment({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // مساحة لمس 48 حول شكل أقصر.
        child: SizedBox(
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: selected ? AppColors.primaryStrong : AppColors.primaryStrong.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
              child: Text(
                label,
                style: AppFonts.tajawal(
                  fontSize: AppTextSize.sm,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                  color: selected ? Colors.white : AppColors.textMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// سطر يفتح شاشة (سهم) أو صفحة في المتصفح ([external]).
class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.icon, required this.label, required this.onTap, this.external = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool external;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: _RowBody(
          icon: icon,
          label: label,
          trailing: SizedBox(
            width: 24,
            child: external
                ? const Icon(Icons.open_in_new_rounded, size: 18, color: AppColors.textHint)
                : const Icon(Icons.chevron_right_rounded, size: 22, color: AppColors.primary),
          ),
        ),
      ),
    );
  }
}

class _RowBody extends StatelessWidget {
  const _RowBody({
    required this.icon,
    required this.label,
    required this.trailing,
    this.subtitle,
    this.stacked = false,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final Widget trailing;

  /// [trailing] تحت الاسم بدل جانبه.
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 12, 8),
        child: Row(
          children: [
            ProfileRowIcon(icon),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppFonts.tajawal(
                      fontSize: AppTextSize.md,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: AppFonts.tajawal(fontSize: AppTextSize.xs, height: 1.4, color: AppColors.textSecondary),
                    ),
                  if (stacked) trailing,
                ],
              ),
            ),
            if (!stacked) ...[const SizedBox(width: 8), trailing],
          ],
        ),
      ),
    );
  }
}

/// «كورسي · الإصدار 1.0.4»: ليعرف الطالب نسخته حين يبلّغ عن مشكلة.
class _VersionLine extends StatefulWidget {
  const _VersionLine();

  @override
  State<_VersionLine> createState() => _VersionLineState();
}

class _VersionLineState extends State<_VersionLine> {
  String? _version;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final version = (await PackageInfo.fromPlatform()).version;
      if (mounted && version.isNotEmpty) setState(() => _version = version);
    } catch (_) {
      // بلا رقم إصدار: السطر لا يظهر.
    }
  }

  @override
  Widget build(BuildContext context) {
    final version = _version;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        version == null ? '' : 'app_version_line'.trParams({'version': version}),
        textAlign: TextAlign.center,
        style: AppFonts.tajawal(fontSize: AppTextSize.xs, color: AppColors.textSecondary, height: 1.4),
      ),
    );
  }
}

class _SettingsDocumentView extends StatelessWidget {
  const _SettingsDocumentView({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return ProfileHeaderPage(
      title: title,
      children: [
        SoftCard(
          padding: const EdgeInsets.all(20),
          child: Text(
            body,
            style: AppFonts.tajawal(fontSize: AppTextSize.lg, height: 1.65, color: AppColors.textPrimary),
          ),
        ),
        const SizedBox(height: 12),
        const _VersionLine(),
      ],
    );
  }
}
