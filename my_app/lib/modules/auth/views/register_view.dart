import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../../theme/app_fonts.dart';
import '../../../core/config/api_config.dart';
import '../../../core/locale/locale_rebuild.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../core/utils/reset_identifier.dart';
import '../../../core/responsive/responsive.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_system_ui.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_phone_page.dart';
import '../widgets/auth_split_layout.dart';
import '../widgets/login_hero_header.dart';
import '../widgets/login_page_metrics.dart';
import '../widgets/register_form_widgets.dart';
import '../../../widgets/app_select_field.dart';
import '../../../widgets/app_selection_sheet.dart';
import '../../../widgets/birth_date_field.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/gender_picker.dart';
import '../../../theme/app_motion.dart';

/// خانة الموافقة على شروط الاستخدام وسياسة الخصوصية (روابط صفحات الموقع بلغة التطبيق).
class _TermsAgreement extends GetView<AuthController> {
  const _TermsAgreement();

  @override
  Widget build(BuildContext context) {
    final lang = Get.locale?.languageCode == 'en' ? 'en' : 'ar';
    const linkStyle = TextStyle(
      color: AppColors.primaryInk,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.underline,
      decorationColor: AppColors.primaryInk,
    );
    return Obx(() {
      final error = controller.registerFieldErrors['terms'];
      final row = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: controller.acceptedTerms.value,
            isError: error != null,
            onChanged: (value) => controller.setAcceptedTerms(value ?? false),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Wrap(
                children: [
                  Text('${'terms_agree_prefix'.tr} '),
                  InkWell(
                    onTap: () => ExternalLauncher.openWebPage(ApiConfig.termsUrl(lang)),
                    child: Text('terms_of_use'.tr, style: linkStyle),
                  ),
                  Text(' ${'and_word'.tr} '),
                  InkWell(
                    onTap: () => ExternalLauncher.openWebPage(ApiConfig.privacyUrl(lang)),
                    child: Text('privacy_policy'.tr, style: linkStyle),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
      if (error == null) return row;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row,
          Padding(padding: const EdgeInsetsDirectional.only(start: 12), child: _FieldErrorText(error)),
        ],
      );
    });
  }
}

/// خطأ تحت حقل ليس له InputDecorator (الجنس، خانة الشروط، قائمة لم تُحمَّل).
class _FieldErrorText extends StatelessWidget {
  const _FieldErrorText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Text(
    message,
    style: AppFonts.tajawal(color: AppColors.dangerText, fontSize: AppTextSize.xs, height: 1.4),
  );
}

/// حد الخادم لطول الاسم والبريد (`max:255`).
final List<TextInputFormatter> _maxLengthFormatters = [LengthLimitingTextInputFormatter(255)];

final List<TextInputFormatter> _phoneInputFormatters = [
  const AsciiDigitsFormatter(),
  FilteringTextInputFormatter.digitsOnly,
  LengthLimitingTextInputFormatter(10),
];

class RegisterView extends StatefulWidget {
  const RegisterView({super.key});

  @override
  State<RegisterView> createState() => _RegisterViewState();
}

class _RegisterViewState extends State<RegisterView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!Get.isRegistered<AuthController>()) return;
      Get.find<AuthController>().prepareRegisterReferenceData();
    });
  }

  AuthController get controller => Get.find<AuthController>();

  @override
  Widget build(BuildContext context) {
    final metrics = LoginPageMetrics.of(context);

    return AppStatusBar(
      lightIcons: !metrics.useSplitLayout,
      child: Theme(
        data: Theme.of(context).copyWith(textTheme: AppFonts.tajawalTextTheme(Theme.of(context).textTheme)),
        child: Scaffold(
          backgroundColor: metrics.useSplitLayout ? Colors.white : const Color(0xFFF3F1FF),
          resizeToAvoidBottomInset: true,
          body: _StepBackScope(
            child: Obx(() {
              final _ = localeRebuildToken;
              final stepLabel = 'register_step'.trParams({'step': '${controller.registerStep.value + 1}'});
              final form = _RegisterFormBody(metrics: metrics);

              if (metrics.useSplitLayout) {
                return SafeArea(
                  child: AuthSplitLayout(
                    metrics: metrics,
                    heroVariant: AuthSplitHeroVariant.register,
                    bottomInset: context.keyboardInset,
                    form: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppLogo(height: metrics.logoHeight, alignment: AlignmentDirectional.centerStart),
                        SizedBox(height: metrics.sectionGap),
                        _RegisterSplitTitle(stepLabel: stepLabel),
                        SizedBox(height: metrics.sectionGap),
                        form,
                      ],
                    ),
                  ),
                );
              }

              return AuthPhonePage(
                metrics: metrics,
                header: LoginHeroHeader(metrics: metrics, title: 'register_title'.tr, subtitle: stepLabel, short: true),
                child: form,
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// رجوع الهاتف في الخطوة 2 أو 3 يعيد خطوة، ولا يغلق الشاشة ويضيّع ما كُتب.
class _StepBackScope extends GetView<AuthController> {
  const _StepBackScope({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => PopScope(
        canPop: controller.registerStep.value == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || controller.isAdvancingStep.value || controller.isSubmittingRegister.value) return;
          controller.previousRegisterStep();
        },
        child: child,
      ),
    );
  }
}

/// عنوان الشاشة على التابلت؛ على الهاتف هو في الرأس.
class _RegisterSplitTitle extends StatelessWidget {
  const _RegisterSplitTitle({required this.stepLabel});

  final String stepLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('register_title'.tr, style: RegisterDecor.heading(context)),
        const SizedBox(height: 2),
        Text(stepLabel, style: RegisterDecor.subheading(context)),
      ],
    );
  }
}

/// الخطوات والحقول وأزرار التنقل في بطاقة واحدة، وتحتها «لدي حساب» و«زيارة كضيف».
class _RegisterFormBody extends GetView<AuthController> {
  const _RegisterFormBody({required this.metrics});

  final LoginPageMetrics metrics;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final step = controller.registerStep.value;
      final loading = controller.isAdvancingStep.value || controller.isSubmittingRegister.value;
      final error = controller.registerStepError.value;

      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RegisterFloatingCard(
            elevated: !metrics.useSplitLayout,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RegisterSegmentedProgress(currentStep: step),
                const SizedBox(height: 14),
                if (error != null && error.isNotEmpty) ...[
                  _ErrorBanner(message: error),
                  SizedBox(height: metrics.fieldGap),
                ],
                AnimatedSwitcher(
                  duration: AppMotion.normal,
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(begin: const Offset(0.04, 0), end: Offset.zero).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey<int>(step),
                    child: _RegisterStepBody(
                      step: step,
                      fieldGap: metrics.fieldGap,
                      nameFieldsInRow: MediaQuery.sizeOf(context).width >= AppBreakpoints.desktop,
                    ),
                  ),
                ),
                if (step == 2) const _TermsAgreement(),
                SizedBox(height: metrics.fieldGap),
                Row(
                  children: [
                    if (step > 0) ...[
                      Expanded(
                        child: RegisterGhostButton(
                          label: 'previous'.tr,
                          compact: true,
                          onPressed: loading ? null : controller.previousRegisterStep,
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      flex: step > 0 ? 2 : 1,
                      child: RegisterGradientButton(
                        label: loading
                            ? (step < 2 ? 'validating'.tr : 'saving'.tr)
                            : step < 2
                            ? 'next'.tr
                            : 'create_account'.tr,
                        loading: loading,
                        onPressed: loading
                            ? null
                            : () {
                                if (step < 2) {
                                  controller.nextRegisterStep();
                                } else {
                                  controller.submitRegister();
                                }
                              },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AuthButtonPair(
            first: RegisterGhostButton(
              label: 'have_account_short'.tr,
              filled: true,
              compact: true,
              onPressed: () => Get.offNamed(AppRoutes.login),
            ),
            second: RegisterGhostButton(
              label: 'guest_visit_short'.tr,
              primaryText: true,
              compact: true,
              onPressed: AppNavigation.leaveAuthAsGuest,
            ),
          ),
        ],
      );
    });
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.danger.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppFirstLineIcon(
              Icons.error_outline_rounded,
              color: AppColors.dangerText,
              textStyle: AppFonts.tajawal(fontWeight: FontWeight.w700, height: 1.35),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: AppFonts.tajawal(color: AppColors.dangerText, fontWeight: FontWeight.w700, height: 1.35),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RegisterStepBody extends GetView<AuthController> {
  const _RegisterStepBody({required this.step, required this.fieldGap, this.nameFieldsInRow = false});
  final int step;
  final double fieldGap;
  final bool nameFieldsInRow;

  String? _fieldError(String key) => controller.registerFieldErrors[key];

  @override
  Widget build(BuildContext context) {
    switch (step) {
      case 0:
        return Column(
          children: [
            _RegisterNameFields(fieldGap: fieldGap, nameFieldsInRow: nameFieldsInRow),
            SizedBox(height: fieldGap),
            Obx(
              () => RegisterFloatingField(
                controller: controller.phoneController,
                label: 'phone_required'.tr,
                hint: 'phone_hint'.tr,
                keyboardType: TextInputType.phone,
                inputFormatters: _phoneInputFormatters,
                textInputAction: TextInputAction.next,
                prefixIcon: Icons.phone_android_rounded,
                errorText: _fieldError('phone'),
              ),
            ),
            SizedBox(height: fieldGap),
            Obx(
              () => RegisterFloatingField(
                controller: controller.emailController,
                label: 'email_optional'.tr,
                keyboardType: TextInputType.emailAddress,
                inputFormatters: _maxLengthFormatters,
                textInputAction: TextInputAction.done,
                prefixIcon: Icons.email_outlined,
                errorText: _fieldError('email'),
              ),
            ),
          ],
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Obx(
              () => RegisterFloatingField(
                controller: controller.registerPasswordController,
                label: 'password_required'.tr,
                obscureText: controller.hideRegisterPassword.value,
                textInputAction: TextInputAction.next,
                prefixIcon: Icons.lock_outline_rounded,
                errorText: _fieldError('password'),
                suffixIcon: IconButton(
                  tooltip: 'toggle_password_visibility'.tr,
                  onPressed: () => controller.hideRegisterPassword.toggle(),
                  icon: Icon(
                    controller.hideRegisterPassword.value ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'password_hint_min_6'.tr,
              style: AppFonts.tajawal(fontSize: AppTextSize.xs, color: AppColors.textSecondary, height: 1.3),
            ),
            const SizedBox(height: 14),
            Obx(
              () => RegisterFloatingField(
                controller: controller.confirmPasswordController,
                label: '${'confirm_password'.tr} *',
                obscureText: controller.hideConfirmPassword.value,
                textInputAction: TextInputAction.done,
                prefixIcon: Icons.lock_reset_rounded,
                errorText: _fieldError('confirmPassword'),
                suffixIcon: IconButton(
                  tooltip: 'toggle_password_visibility'.tr,
                  onPressed: () => controller.hideConfirmPassword.toggle(),
                  icon: Icon(
                    controller.hideConfirmPassword.value ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Obx(
              () => GenderPicker(
                value: controller.selectedGender.value,
                onChanged: controller.setGender,
                optional: true,
                canClear: true,
                errorText: _fieldError('gender'),
              ),
            ),
            const SizedBox(height: 16),
            Obx(() {
              final now = DateTime.now();
              return BirthDateField(
                value: controller.birthDate.value,
                errorText: _fieldError('birthDate'),
                firstDate: DateTime(1950),
                lastDate: DateTime(now.year - 10, now.month, now.day),
                initialDate: DateTime(now.year - 18),
                onChanged: controller.setBirthDate,
                optional: true,
                canClear: true,
              );
            }),
          ],
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                'role_student'.tr,
                style: AppFonts.tajawal(fontWeight: FontWeight.w800, color: AppColors.primaryInk),
              ),
            ),
            const SizedBox(height: 16),
            Obx(() {
              if (controller.citiesLoading.value && controller.cities.isEmpty) {
                return Skeletonizer(
                  enabled: true,
                  child: Container(
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppColors.indicatorFill,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                  ),
                );
              }
              if (controller.cities.isEmpty) {
                // لا مدن في الخادم بعد: لا شيء يُختار والحقل غير مطلوب — لا نعرضه كخطأ اتصال.
                final error = controller.citiesError.value;
                if (error == null) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(error, style: AppFonts.tajawal(color: AppColors.dangerText, height: 1.4)),
                    const SizedBox(height: 8),
                    RegisterGhostButton(label: 'reload_cities'.tr, onPressed: () => controller.loadCities(force: true)),
                  ],
                );
              }
              final selectedId = controller.selectedCityId.value;
              final cityValue = controller.cities.any((c) => c.id == selectedId) ? selectedId : null;
              return AppSelectField<int>(
                value: cityValue,
                label: '${'city'.tr} *',
                hint: 'pick_city'.tr,
                icon: Icons.location_city_outlined,
                errorText: controller.citiesError.value ?? controller.registerFieldErrors['city'],
                options: controller.cities
                    .map((c) => AppSheetOption<int>(value: c.id, label: c.name, icon: Icons.location_city_rounded))
                    .toList(),
                onChanged: controller.setCity,
              );
            }),
            const SizedBox(height: 14),
            Obx(
              () => AppSelectField<String>(
                value: controller.selectedEducationLevel.value,
                label: 'education_level_optional'.tr,
                hint: 'education_level_hint'.tr,
                icon: Icons.school_outlined,
                errorText: controller.registerFieldErrors['educationLevel'],
                options: AuthController.educationLevels
                    .map(
                      (e) => AppSheetOption<String>(
                        value: e,
                        label: controller.educationLevelLabel(e),
                        icon: Icons.school_outlined,
                      ),
                    )
                    .toList(),
                onChanged: controller.setEducationLevel,
              ),
            ),
            Obx(() {
              if (!controller.showsUniversityFields) return const SizedBox.shrink();
              final loadError = controller.referencesError.value;
              if (loadError != null && controller.universities.isEmpty) {
                // فشل تحميلهما يُعرض مع إعادة المحاولة بدل قائمتين لا تفتحان.
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 18),
                    Text('register_section_academic'.tr, style: RegisterDecor.sectionLabel()),
                    const SizedBox(height: 10),
                    _FieldErrorText(loadError),
                    const SizedBox(height: 8),
                    RegisterGhostButton(
                      label: 'retry'.tr,
                      onPressed: controller.referencesLoading.value
                          ? null
                          : () => controller.loadReferences(force: true),
                    ),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 18),
                  Text('register_section_academic'.tr, style: RegisterDecor.sectionLabel()),
                  const SizedBox(height: 10),
                  if (controller.referencesLoading.value && controller.universities.isEmpty)
                    Skeletonizer(
                      enabled: true,
                      child: Container(
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.indicatorFill,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                      ),
                    )
                  else
                    AppSelectField<int>(
                      value: controller.selectedUniversityId.value,
                      label: 'university_optional'.tr,
                      hint: 'pick_university'.tr,
                      icon: Icons.account_balance_rounded,
                      errorText: controller.registerFieldErrors['university'],
                      options: controller.universities
                          .map(
                            (u) => AppSheetOption<int>(value: u.id, label: u.name, icon: Icons.account_balance_rounded),
                          )
                          .toList(),
                      onChanged: controller.setUniversity,
                    ),
                  const SizedBox(height: 14),
                  if (controller.referencesLoading.value && controller.specializations.isEmpty)
                    Skeletonizer(
                      enabled: true,
                      child: Container(
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.indicatorFill,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                      ),
                    )
                  else
                    AppSelectField<int>(
                      value: controller.selectedSpecializationId.value,
                      label: 'specialization_optional'.tr,
                      hint: 'pick_specialization'.tr,
                      icon: Icons.workspace_premium_outlined,
                      errorText: controller.registerFieldErrors['specialization'],
                      options: controller.specializations
                          .map(
                            (s) =>
                                AppSheetOption<int>(value: s.id, label: s.name, icon: Icons.workspace_premium_outlined),
                          )
                          .toList(),
                      onChanged: controller.setSpecialization,
                    ),
                ],
              );
            }),
            const SizedBox(height: 14),
            Obx(
              () => RegisterInterestPicker(
                categories: controller.categories,
                selectedIds: controller.selectedCategoryIds.toList(),
                loading: controller.categoriesLoading.value,
                errorText: controller.categoriesError.value ?? controller.registerFieldErrors['interests'],
                onReload: () => controller.loadCategories(force: true),
                onApply: controller.setCategoryIds,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'register_after_note'.tr,
              style: AppFonts.tajawal(color: AppColors.textSecondary, height: 1.45, fontSize: AppTextSize.sm),
            ),
          ],
        );
    }
  }
}

class _RegisterNameFields extends GetView<AuthController> {
  const _RegisterNameFields({required this.fieldGap, this.nameFieldsInRow = false});
  final double fieldGap;
  final bool nameFieldsInRow;

  @override
  Widget build(BuildContext context) {
    final firstName = Obx(
      () => RegisterFloatingField(
        controller: controller.firstNameController,
        label: '${'first_name'.tr} *',
        inputFormatters: _maxLengthFormatters,
        textInputAction: TextInputAction.next,
        prefixIcon: Icons.person_outline_rounded,
        errorText: controller.registerFieldErrors['firstName'],
      ),
    );
    final lastName = Obx(
      () => RegisterFloatingField(
        controller: controller.lastNameController,
        label: '${'last_name'.tr} *',
        inputFormatters: _maxLengthFormatters,
        textInputAction: TextInputAction.next,
        prefixIcon: Icons.badge_outlined,
        errorText: controller.registerFieldErrors['lastName'],
      ),
    );

    if (nameFieldsInRow) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: firstName),
          SizedBox(width: fieldGap),
          Expanded(child: lastName),
        ],
      );
    }

    return Column(
      children: [
        firstName,
        SizedBox(height: fieldGap),
        lastName,
      ],
    );
  }
}
