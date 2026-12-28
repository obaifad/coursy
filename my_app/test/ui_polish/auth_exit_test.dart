import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/locale/app_translations.dart';
import 'package:my_app/modules/auth/controllers/auth_controller.dart';
import 'package:my_app/modules/auth/views/auth_views.dart';
import 'package:my_app/modules/auth/views/register_view.dart';
import 'package:my_app/modules/auth/widgets/login_hero_header.dart';
import 'package:my_app/routes/app_routes.dart';
import 'package:my_app/theme/app_colors.dart';
import 'package:my_app/widgets/design_system.dart';

import '../layout/fakes.dart';
import '../layout/layout_harness.dart';

/// الدخول والتسجيل بلا سهم رجوع: «زيارة كضيف» ورجوع الهاتف يكفيان، ولا يضيع مكان الزائر.
void main() {
  setUpAll(loadAuditFonts);
  tearDown(() {
    FakeApi.reset();
    Get.reset();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await registerFakes(loggedIn: false, locale: 'ar');
    Get.put(AuthController());
    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('ar'),
        initialRoute: '/course',
        getPages: [
          GetPage<void>(
            name: '/course',
            page: () => const Scaffold(body: Text('course page')),
          ),
          GetPage<void>(name: AppRoutes.login, page: () => const LoginView()),
          GetPage<void>(name: AppRoutes.register, page: () => const RegisterView()),
        ],
      ),
    );
    await settle(tester);
  }

  testWidgets('guest button on sign-up opened over login returns to the course being viewed', (tester) async {
    await open(tester);
    Get.toNamed<void>(AppRoutes.login);
    await settle(tester);
    expect(find.byType(AppBackButton), findsNothing);
    Get.toNamed<void>(AppRoutes.register);
    await settle(tester);
    expect(find.byType(AppBackButton), findsNothing);
    await tester.tap(find.text('guest_visit_short'.tr));
    await settle(tester);
    expect(find.text('course page'), findsOneWidget);
    expect(find.byType(LoginView), findsNothing);
  });

  testWidgets('the phone back button goes one sign-up step back, then leaves', (tester) async {
    await open(tester);
    Get.toNamed<void>(AppRoutes.register);
    await settle(tester);
    final auth = Get.find<AuthController>()..registerStep.value = 1;
    await settle(tester);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(auth.registerStep.value, 0);
    expect(find.byType(RegisterView), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('course page'), findsOneWidget);
  });

  test('one header colour: the logo purple', () {
    expect(LoginHeroHeader.topColor, AppColors.primary);
    expect(LoginHeroHeader.gradient.colors, AppGradients.primary.colors);
  });
}
