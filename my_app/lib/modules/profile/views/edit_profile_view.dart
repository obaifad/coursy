import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/config/app_flags.dart';
import '../../../core/locale/locale_rebuild.dart';
import '../../../core/locale/plural.dart';
import '../../../core/models/app_models.dart';
import '../../../core/responsive/responsive.dart';
import '../../../core/storage/token_storage.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../theme/app_motion.dart';
import '../../../theme/app_system_ui.dart';
import '../../../widgets/app_selection_sheet.dart';
import '../../../widgets/birth_date_field.dart';
import '../../../widgets/clipped_text.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/gender_picker.dart';
import '../../../widgets/interest_picker_sheet.dart';
import '../../../widgets/profile_avatar.dart';
import '../../auth/widgets/login_hero_header.dart';
import '../../auth/widgets/register_form_widgets.dart';
import '../controllers/profile_controller.dart';

/// تعديل الملف الشخصي: كل معلومة سطر (أيقونة، اسمها، قيمتها)، والضغط عليه يفتح ورقة لتعديلها.
/// التعديلات تبقى محلية حتى «حفظ التغييرات»، ويظهر زره فقط حين يوجد ما يُحفظ.
class EditProfileView extends GetView<ProfileController> {
  const EditProfileView({super.key});

  /// الرجوع (زر النظام أو السهم) وفيه تغييرات غير محفوظة: يُسأل المستخدم بدل أن تضيع بصمت.
  Future<void> _confirmLeave(BuildContext context) async {
    final discard = await Get.dialog<bool>(
      AlertDialog(
        title: Text('unsaved_leave_title'.tr),
        content: Text('unsaved_leave_message'.tr),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: Text('keep_editing'.tr)),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 46), backgroundColor: AppColors.danger),
            onPressed: () => Get.back(result: true),
            child: Text('discard_changes'.tr),
          ),
        ],
      ),
    );
    if (discard != true) return;
    await controller.discardChanges();
    Get.back<void>();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => PopScope(
        canPop: !controller.hasChanges.value || controller.isSaving.value,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _confirmLeave(context);
        },
        child: _buildPage(context),
      ),
    );
  }

  Widget _buildPage(BuildContext context) {
    // يُقرأ خارج Scaffold: داخله تختفي الحافة السفلية لوجود شريط الحفظ.
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    return AppStatusBar(
      lightIcons: true,
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: Obx(() {
          final _ = localeRebuildToken;
          return Column(
            children: [
              const _TopBar(),
              Expanded(
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.only(bottom: 24 + bottomInset),
                  child: Column(
                    children: [
                      const _ProfileHeader(),
                      AppMaxWidth(
                        maxWidth: ResponsiveModals.dialogMaxWidth(context),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _LoadFailedBanner(),
                              _PersonalRows(),
                              _StudyRows(),
                              InterestsNotifyHint(),
                              _AccountRows(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }),
        bottomNavigationBar: const _SaveBar(),
      ),
    );
  }
}

/// زر الرجوع والعنوان: ثابتان فوق المحتوى، وخلفهما شريط الحالة.
class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: LoginHeroHeader.topColor,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, MediaQuery.paddingOf(context).top + 4, 12, 4),
        child: Row(
          children: [
            IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => Navigator.of(context).maybePop(),
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.textPrimary,
                fixedSize: const Size.square(40),
              ),
              icon: const Icon(Icons.arrow_back_rounded, size: 22),
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: ClippedText(
                  'profile_edit'.tr,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: AppFonts.tajawal(fontSize: AppTextSize.xl, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ),
            const SizedBox(width: 48),
          ],
        ),
      ),
    );
  }
}

/// الصورة والاسم فوق خلفية بنفسجية تنزل تحت أول بطاقة.
class _ProfileHeader extends GetView<ProfileController> {
  const _ProfileHeader();

  static const double _cardOverlap = 32;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _HeaderPainter(_cardOverlap),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              Obx(
                () => ProfileAvatar(
                  size: 76,
                  imageUrl: controller.displayAvatarUrl,
                  localPath: controller.displayAvatarLocalPath,
                  onTap: controller.pickAvatar,
                  showCameraBadge: true,
                  badgeColor: AppColors.accentPink,
                ),
              ),
              const SizedBox(height: 8),
              ListenableBuilder(
                listenable: Listenable.merge([controller.firstNameController, controller.lastNameController]),
                builder: (context, _) {
                  final name = _fullName(controller);
                  return Text(
                    name.isEmpty ? 'student'.tr : name,
                    textAlign: TextAlign.center,
                    style: AppFonts.tajawal(
                      fontSize: AppTextSize.xxl,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.3,
                    ),
                  );
                },
              ),
              const SizedBox(height: 2),
              Obx(() {
                final details = [
                  if (controller.selectedEducationLevel.value case final level?) controller.educationLevelLabel(level),
                  if (controller.showsUniversityFields) ?_universityName(controller),
                ];
                return Text(
                  details.isEmpty ? 'tap_to_change_photo'.tr : details.join(' · '),
                  textAlign: TextAlign.center,
                  style: AppFonts.tajawal(fontSize: AppTextSize.sm, color: const Color(0xFFECEBFF), height: 1.4),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderPainter extends CustomPainter {
  const _HeaderPainter(this.overlap);

  final double overlap;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & Size(size.width, size.height + overlap);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        rect,
        bottomLeft: const Radius.circular(AppRadius.lg),
        bottomRight: const Radius.circular(AppRadius.lg),
      ),
      Paint()
        ..shader = const LinearGradient(
          colors: [LoginHeroHeader.topColor, AppColors.primaryStrong],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _HeaderPainter oldDelegate) => oldDelegate.overlap != overlap;
}

String _fullName(ProfileController c) =>
    [c.firstNameController.text.trim(), c.lastNameController.text.trim()].where((part) => part.isNotEmpty).join(' ');

String? _universityName(ProfileController c) =>
    c.universities.firstWhereOrNull((u) => u.id == c.selectedUniversityId.value)?.name;

class _PersonalRows extends GetView<ProfileController> {
  const _PersonalRows();

  void _editGender(BuildContext context) {
    showAppFloatingSheet(
      context: context,
      builder: (sheetContext) => AppFloatingSheetFrame(
        title: 'gender'.tr,
        titleIcon: Icons.wc_rounded,
        child: Obx(
          // بلا مسح: القيمة الفارغة لا تُرسَل إلى الخادم، فيبقى المحفوظ بعد الحفظ.
          () => GenderPicker(
            showCaption: false,
            value: controller.selectedGender.value,
            onChanged: (gender) {
              controller.setGender(gender);
              Navigator.of(sheetContext).pop();
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final gender = controller.selectedGender.value;
      final birth = controller.birthDate.value;
      final now = DateTime.now();
      return _RowsCard(
        children: [
          ListenableBuilder(
            listenable: Listenable.merge([controller.firstNameController, controller.lastNameController]),
            builder: (context, _) {
              final name = _fullName(controller);
              return _InfoRow(
                icon: Icons.person_outline_rounded,
                label: 'name_label'.tr,
                value: name.isEmpty ? null : name,
                hint: 'enter_first_name'.tr,
                onTap: () => showAppFloatingSheet(context: context, builder: (_) => _NameSheet(controller)),
              );
            },
          ),
          _InfoRow(
            icon: Icons.wc_rounded,
            label: 'gender'.tr,
            value: gender == null || gender.isEmpty ? null : gender.tr,
            hint: 'row_pick'.tr,
            onTap: () => _editGender(context),
          ),
          _InfoRow(
            icon: Icons.cake_outlined,
            label: 'birth_date'.tr,
            value: birth == null ? null : BirthDateFormat.full(birth),
            hint: 'row_pick'.tr,
            onTap: () => showBirthDateSheet(
              context: context,
              initial: birth ?? DateTime(now.year - 18),
              firstDate: DateTime(1950),
              lastDate: DateTime(now.year, now.month, now.day),
              onConfirm: (date) => controller.birthDate.value = date,
            ),
          ),
          // لا مدن في الخادم: السطر يفتح قائمة فارغة — نخفيه كما في إنشاء الحساب.
          if (controller.cities.isNotEmpty)
            _ChoiceRow<int>(
              icon: Icons.location_city_rounded,
              label: 'city'.tr,
              value: controller.selectedCityId.value,
              options: [
                for (final c in controller.cities)
                  AppSheetOption(value: c.id, label: c.name, icon: Icons.location_city_rounded),
              ],
              onChanged: (id) => controller.selectedCityId.value = id,
            ),
        ],
      );
    });
  }
}

class _StudyRows extends GetView<ProfileController> {
  const _StudyRows();

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => _RowsCard(
        title: 'my_study'.tr,
        children: [
          _ChoiceRow<String>(
            icon: Icons.school_outlined,
            label: 'education_level_label'.tr,
            value: controller.selectedEducationLevel.value,
            options: [
              for (final level in ProfileController.educationLevels)
                AppSheetOption(value: level, label: controller.educationLevelLabel(level), icon: Icons.school_outlined),
            ],
            onChanged: controller.setEducationLevel,
          ),
          if (controller.showsUniversityFields) ...[
            _ChoiceRow<int>(
              icon: Icons.account_balance_rounded,
              label: 'university_label'.tr,
              value: controller.selectedUniversityId.value,
              options: [
                for (final u in controller.universities)
                  AppSheetOption(value: u.id, label: u.name, icon: Icons.account_balance_rounded),
              ],
              onChanged: (id) => controller.selectedUniversityId.value = id,
            ),
            _ChoiceRow<int>(
              icon: Icons.workspace_premium_outlined,
              label: 'specialization_label'.tr,
              value: controller.selectedSpecializationId.value,
              options: [
                for (final s in controller.specializations)
                  AppSheetOption(value: s.id, label: s.name, icon: Icons.workspace_premium_outlined),
              ],
              onChanged: (id) => controller.selectedSpecializationId.value = id,
            ),
          ],
          _interestsRow(context),
        ],
      ),
    );
  }

  Widget _interestsRow(BuildContext context) {
    final categories = controller.categories.toList(growable: false);
    final selectedIds = controller.selectedCategoryIds.toList(growable: false);
    final loading = controller.listsLoading.value;
    final canPick = categories.isNotEmpty && !loading;
    return _InfoRow(
      icon: Icons.favorite_outline_rounded,
      label: 'interests_short'.tr,
      value: selectedIds.isEmpty || categories.isEmpty ? null : _interestsValue(categories, selectedIds),
      hint: categories.isEmpty && !loading ? 'reload_interests'.tr : 'row_pick'.tr,
      loading: loading,
      onTap: loading
          ? null
          : canPick
          ? () => showInterestPickerSheet(
              context: context,
              categories: categories,
              initialSelected: selectedIds.toSet(),
              onApply: (ids) => controller.setCategoryIds(ids.toList()),
            )
          : () => controller.loadLists(force: true),
    );
  }

  /// «البرمجة +2»: أول اهتمام وعدد الباقي.
  static String _interestsValue(List<CategoryModel> categories, List<int> ids) {
    final first = categories.firstWhereOrNull((c) => ids.contains(c.id));
    if (first == null) return pluralTr('interests_selected_count', ids.length);
    // العدد معزول الاتجاه، وإلا ظهر «1+» داخل النص العربي.
    return ids.length == 1 ? first.name : '${first.name} \u2066+${ids.length - 1}\u2069';
  }
}

/// الهاتف والبريد (للقراءة فقط) بشارة التحقق؛ «تحقّق الآن» حين يؤكد الخادم أنهما غير موثّقين.
class _AccountRows extends GetView<ProfileController> {
  const _AccountRows();

  @override
  Widget build(BuildContext context) {
    final storage = Get.find<TokenStorage>();
    return Obx(() {
      final phoneVerified = storage.phoneVerified.value;
      final canVerifyPhone = storage.phoneVerificationAvailable.value && phoneVerified == false;
      final email = controller.email.value;
      final emailVerified = email == null ? null : storage.emailVerified.value;
      final canVerifyEmail = AppFlags.emailVerificationEnabled && emailVerified == false;
      return _RowsCard(
        title: 'my_account'.tr,
        children: [
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller.phoneController,
            builder: (context, phone, _) {
              final number = phone.text.trim();
              final verify = canVerifyPhone
                  ? () => Get.toNamed<void>(AppRoutes.phoneVerification, arguments: storage.userPhone.value)
                  : null;
              return _InfoRow(
                icon: Icons.phone_android_rounded,
                label: 'phone_short'.tr,
                value: number.isEmpty ? '—' : number,
                ltrValue: true,
                badge: phoneVerified == null ? null : _VerificationBadge(verified: phoneVerified, onVerify: verify),
              );
            },
          ),
          _InfoRow(
            icon: Icons.mail_outline_rounded,
            label: 'email_short'.tr,
            value: email,
            hint: 'email_not_set'.tr,
            ltrValue: true,
            badge: emailVerified == null
                ? null
                : _VerificationBadge(
                    verified: emailVerified,
                    onVerify: canVerifyEmail ? () => Get.toNamed<void>(AppRoutes.emailVerification) : null,
                  ),
          ),
        ],
      );
    });
  }
}

/// بطاقة بيضاء فيها أسطر بينها خط رفيع، وفوقها عنوان اختياري.
class _RowsCard extends StatelessWidget {
  const _RowsCard({required this.children, this.title});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(6, 18, 6, 8),
            child: Semantics(header: true, child: Text(title!, style: AppTypography.sectionTitle())),
          ),
        Material(
          color: AppColors.card,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(
            borderRadius: AppCorners.md,
            side: BorderSide(color: AppColors.borderNeutral),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, child) in children.indexed) ...[
                if (i > 0) const Divider(height: 1, thickness: 1, indent: 14, endIndent: 14, color: AppColors.surface),
                child,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// سطر معلومة: أيقونة واسم وقيمة. إن لم يتسع السطر (قيمة طويلة أو خط كبير) تنزل القيمة تحت الاسم كاملة.
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.hint = '',
    this.onTap,
    this.badge,
    this.ltrValue = false,
    this.loading = false,
  });

  final IconData icon;
  final String label;

  /// null = لا قيمة بعد، فيظهر [hint].
  final String? value;
  final String hint;
  final VoidCallback? onTap;
  final Widget? badge;

  /// رقم هاتف أو بريد: يُعرض من اليسار لليمين حتى داخل الواجهة العربية.
  final bool ltrValue;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null;
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 10, 8),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(AppRadius.xs),
                    ),
                    child: Icon(icon, color: AppColors.primaryInk, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 2,
                      children: [
                        Text(
                          label,
                          style: AppFonts.tajawal(fontSize: AppTextSize.sm, color: AppColors.textSecondary),
                        ),
                        Text(
                          value ?? hint,
                          textDirection: hasValue && ltrValue ? TextDirection.ltr : null,
                          style: AppFonts.tajawal(
                            fontSize: AppTextSize.md,
                            fontWeight: hasValue ? FontWeight.w700 : FontWeight.w500,
                            color: hasValue ? AppColors.textPrimary : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (badge != null) ...[const SizedBox(width: 8), badge!],
                  if (loading)
                    const Padding(padding: EdgeInsetsDirectional.only(start: 8), child: AppInlineLoader(size: 20))
                  else if (onTap != null) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right_rounded, color: AppColors.primary, size: 22),
                  ] else
                    const SizedBox(width: 4),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// سطر قيمته من قائمة: الضغط يفتح ورقة الاختيار الموحّدة.
class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final T? value;
  final List<AppSheetOption<T>> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return _InfoRow(
      icon: icon,
      label: label,
      value: options.firstWhereOrNull((o) => o.value == value)?.label,
      hint: 'row_pick'.tr,
      onTap: options.isEmpty
          ? null
          : () => showAppSelectionSheet<T>(
              context: context,
              title: label,
              titleIcon: icon,
              options: options,
              selected: value,
              onSelected: onChanged,
            ),
    );
  }
}

class _VerificationBadge extends StatelessWidget {
  const _VerificationBadge({required this.verified, this.onVerify});

  final bool verified;

  /// التحقق متاح: الشارة نفسها زر «تحقّق الآن».
  final VoidCallback? onVerify;

  @override
  Widget build(BuildContext context) {
    final color = verified ? AppColors.successText : AppColors.warningText;
    final fill = verified ? AppColors.successSoft : AppColors.warningFill;
    if (onVerify != null) {
      return TextButton(
        onPressed: onVerify,
        style: TextButton.styleFrom(
          foregroundColor: color,
          backgroundColor: fill,
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: const StadiumBorder(),
        ),
        child: Text('verify_now'.tr, style: AppTypography.caption(color: color)),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(color: fill, borderRadius: AppCorners.full),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(verified ? Icons.verified_rounded : Icons.error_outline_rounded, size: 14, color: color),
            const SizedBox(width: 4),
            Text(verified ? 'verified_badge'.tr : 'not_verified_badge'.tr, style: AppTypography.caption(color: color)),
          ],
        ),
      ),
    );
  }
}

/// ورقة الاسم: الاسم الأول والعائلة، ولا يصلان إلى الملف إلا بـ«تم».
class _NameSheet extends StatefulWidget {
  const _NameSheet(this.controller);

  final ProfileController controller;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final _first = TextEditingController(text: widget.controller.firstNameController.text);
  late final _last = TextEditingController(text: widget.controller.lastNameController.text);
  bool _submitted = false;

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    super.dispose();
  }

  void _apply() {
    final first = _first.text.trim();
    final last = _last.text.trim();
    // الاسم الفارغ لا يُرسَل إلى الخادم، فكان يعود كما كان بعد «تم الحفظ».
    if (first.isEmpty || last.isEmpty) {
      setState(() => _submitted = true);
      return;
    }
    Navigator.of(context).pop();
    if (widget.controller.firstNameController.text != first) widget.controller.firstNameController.text = first;
    if (widget.controller.lastNameController.text != last) widget.controller.lastNameController.text = last;
  }

  String? _error(TextEditingController field, String key) => _submitted && field.text.trim().isEmpty ? key.tr : null;

  @override
  Widget build(BuildContext context) {
    return AppFloatingSheetFrame(
      title: 'name_label'.tr,
      titleIcon: Icons.person_outline_rounded,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RegisterFloatingField(
              controller: _first,
              label: 'first_name_label'.tr,
              errorText: _error(_first, 'enter_first_name'),
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            RegisterFloatingField(
              controller: _last,
              label: 'last_name_label'.tr,
              errorText: _error(_last, 'enter_last_name'),
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _apply(),
            ),
            const SizedBox(height: 16),
            RegisterGradientButton(label: 'done'.tr, onPressed: _apply),
          ],
        ),
      ),
    );
  }
}

/// زر الحفظ: يظهر حين يوجد تغيير غير محفوظ، ويختفي بعد حفظه.
class _SaveBar extends GetView<ProfileController> {
  const _SaveBar();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = localeRebuildToken;
      final count = controller.pendingChangesCount.value;
      final saving = controller.isSaving.value;
      return AnimatedSize(
        duration: AppMotion.fast,
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        child: count == 0 && !saving
            ? const SizedBox(width: double.infinity)
            : DecoratedBox(
                decoration: const BoxDecoration(
                  color: AppColors.card,
                  border: Border(top: BorderSide(color: AppColors.borderNeutral)),
                ),
                child: SafeArea(
                  top: false,
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: ResponsiveModals.dialogMaxWidth(context)),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              pluralTr('unsaved_changes', count),
                              textAlign: TextAlign.center,
                              style: AppFonts.tajawal(
                                fontSize: AppTextSize.sm,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            RegisterGradientButton(
                              label: 'save_changes'.tr,
                              loading: saving,
                              onPressed: saving
                                  ? null
                                  : () {
                                      HapticFeedback.selectionClick();
                                      controller.saveProfile();
                                    },
                            ),
                          ],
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

/// تعذّر جلب بيانات الملف: النموذج معبأ مما في الجهاز، وقد لا يكون الأحدث. إعادة المحاولة هنا.
class _LoadFailedBanner extends GetView<ProfileController> {
  const _LoadFailedBanner();

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => controller.profileLoadFailed.value
          ? Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 10, 10),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.cloud_off_outlined, color: AppColors.primary, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'profile_load_failed'.tr,
                        style: const TextStyle(
                          fontSize: AppTextSize.sm,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textBody,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: controller.refreshForEdit,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryInk,
                        side: BorderSide(color: AppColors.primary.withValues(alpha: 0.5)),
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
                      ),
                      child: Text(
                        'retry_action'.tr,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppTextSize.sm),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}
