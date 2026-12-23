import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../theme/app_fonts.dart';
import '../../../core/config/api_config.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/locale/locale_rebuild.dart';
import '../../../core/storage/token_storage.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_system_ui.dart';
import '../../../widgets/design_system.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_split_layout.dart';
import '../widgets/login_hero_header.dart';
import '../widgets/login_page_metrics.dart';
import '../widgets/register_form_widgets.dart';

export 'forgot_password_view.dart';

class LoginView extends GetView<AuthController> {
  const LoginView({super.key});

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.find<TokenStorage>().isLoggedIn && Get.currentRoute == AppRoutes.login) {
        AppNavigation.goToRoot(tab: 2);
      }
    });

    return Obx(() {
      final _ = localeRebuildToken;
      return AppStatusBar(
        child: Theme(
          data: Theme.of(context).copyWith(textTheme: AppFonts.tajawalTextTheme(Theme.of(context).textTheme)),
          child: Scaffold(
            backgroundColor: const Color(0xFFF3F1FF),
            resizeToAvoidBottomInset: true,
            body: Stack(
              children: [
                SafeArea(
                  child: Builder(
                    builder: (context) {
                      final metrics = LoginPageMetrics.of(context);
                      final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
                      final bottomPad = keyboardInset > 0 ? keyboardInset + 12 : 32.0;

                      if (metrics.useSplitLayout) {
                        return AuthSplitLayout(
                          metrics: metrics,
                          heroVariant: AuthSplitHeroVariant.login,
                          bottomInset: keyboardInset,
                          form: _LoginSplitFormBody(metrics: metrics),
                        );
                      }

                      return LayoutBuilder(
                        builder: (context, viewport) {
                          return SingleChildScrollView(
                            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: EdgeInsets.only(bottom: bottomPad),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(minHeight: viewport.maxHeight),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  LoginHeroHeader(metrics: metrics),
                                  Center(
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(maxWidth: metrics.maxContentWidth),
                                      child: Container(
                                        width: double.infinity,
                                        decoration: const BoxDecoration(gradient: RegisterDecor.background),
                                        padding: EdgeInsets.symmetric(
                                          horizontal: metrics.horizontalPadding,
                                          vertical: metrics.formVerticalPadding,
                                        ),
                                        child: _LoginFormBody(metrics: metrics),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                const _AuthBackButton(),
              ],
            ),
          ),
        ),
      );
    });
  }
}

/// زر رجوع يظهر فقط عندما تُفتح الشاشة فوق شاشة أخرى (الضيف يضغط "دخول" من داخل التطبيق).
class _AuthBackButton extends StatelessWidget {
  const _AuthBackButton();

  @override
  Widget build(BuildContext context) {
    if (!Navigator.canPop(context)) return const SizedBox.shrink();
    return PositionedDirectional(
      top: MediaQuery.paddingOf(context).top + 4,
      start: 8,
      child: IconButton(
        onPressed: Get.back,
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        icon: const Icon(Icons.arrow_back_rounded),
        style: IconButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.textPrimary,
          minimumSize: const Size(44, 44),
        ),
      ),
    );
  }
}

class _LoginSplitFormBody extends StatelessWidget {
  const _LoginSplitFormBody({required this.metrics});

  final LoginPageMetrics metrics;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppLogo(height: metrics.logoHeight, alignment: AlignmentDirectional.centerStart),
        SizedBox(height: metrics.sectionGap + 4),
        _LoginFormBody(metrics: metrics),
      ],
    );
  }
}

class _LoginFormBody extends GetView<AuthController> {
  const _LoginFormBody({required this.metrics});

  final LoginPageMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final flatCard = metrics.useSplitLayout;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('login_title'.tr, style: RegisterDecor.heading(context)),
        const SizedBox(height: 6),
        Text('login_subtitle_email_phone'.tr, style: RegisterDecor.subheading(context)),
        if (ApiConfig.loginNeedsNativePlatform) ...[const SizedBox(height: 12), const _WebLoginHint()],
        Obx(() {
          final err = controller.errorMessage.value;
          if (err == null || err.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _LoginErrorBanner(message: err),
          );
        }),
        SizedBox(height: metrics.sectionGap),
        RegisterFloatingCard(
          elevated: !flatCard,
          child: Column(
            children: [
              // نص ومثال قصيران: الأطول كان يُقصّ على هاتف 1080px.
              RegisterFloatingField(
                controller: controller.loginIdController,
                label: 'login_identifier_short'.tr,
                hint: 'login_identifier_hint_short'.tr,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                prefixIcon: Icons.person_outline_rounded,
              ),
              SizedBox(height: metrics.fieldGap),
              Obx(
                () => RegisterFloatingField(
                  controller: controller.passwordController,
                  label: 'password_required'.tr,
                  obscureText: controller.hidePassword.value,
                  textInputAction: TextInputAction.done,
                  // «تم» يسجّل الدخول (كان لا يفعل شيئاً)؛ نفس قفل الزر أثناء الطلب.
                  onSubmitted: (_) {
                    if (!controller.isLoading.value) controller.login();
                  },
                  prefixIcon: Icons.lock_outline_rounded,
                  suffixIcon: IconButton(
                    tooltip: 'toggle_password_visibility'.tr,
                    onPressed: () => controller.hidePassword.toggle(),
                    icon: Icon(
                      controller.hidePassword.value ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const _LoginForgotPasswordLink(),
            ],
          ),
        ),
        SizedBox(height: metrics.sectionGap),
        Obx(
          () => RegisterGradientButton(
            label: controller.isLoading.value ? 'logging_in'.tr : 'enter'.tr,
            loading: controller.isLoading.value,
            onPressed: controller.isLoading.value ? null : controller.login,
          ),
        ),
        const SizedBox(height: 12),
        RegisterGhostButton(label: 'continue_as_guest'.tr, primaryText: true, onPressed: AppNavigation.enterAsGuest),
        SizedBox(height: metrics.sectionGap),
        Center(child: _CreateAccountLink()),
      ],
    );
  }
}

class _LoginForgotPasswordLink extends StatelessWidget {
  const _LoginForgotPasswordLink();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(
        onPressed: () => Get.toNamed(AppRoutes.forgotPassword),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          minimumSize: const Size(48, 44),
        ),
        child: Text(
          'forgot_password'.tr,
          style: AppFonts.tajawal(color: AppColors.primaryInk, fontWeight: FontWeight.w700, fontSize: AppTextSize.sm),
        ),
      ),
    );
  }
}

class _CreateAccountLink extends GetView<AuthController> {
  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () {
        controller.registerStep.value = 0;
        controller.clearRegisterValidation();
        Get.toNamed(AppRoutes.register);
      },
      child: Text(
        'register'.tr,
        style: AppFonts.tajawal(
          color: AppColors.primaryInk,
          fontWeight: FontWeight.w800,
          fontSize: AppTextSize.lg,
          decoration: TextDecoration.underline,
          decorationColor: AppColors.primaryInk,
        ),
      ),
    );
  }
}

class _LoginErrorBanner extends StatelessWidget {
  const _LoginErrorBanner({required this.message});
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

class _WebLoginHint extends StatelessWidget {
  const _WebLoginHint();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.ratingStar.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppFirstLineIcon(
              Icons.info_outline,
              color: AppColors.ratingStar,
              textStyle: AppFonts.tajawal(fontSize: AppTextSize.sm, height: 1.4),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text('web_cors_hint'.tr, style: AppFonts.tajawal(fontSize: AppTextSize.sm, height: 1.4)),
            ),
          ],
        ),
      ),
    );
  }
}
