import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/modules/auth/widgets/register_form_widgets.dart';
import 'package:my_app/modules/profile/views/my_courses_guest_view.dart';
import 'package:my_app/modules/root/controllers/root_controller.dart';
import 'package:my_app/modules/root/views/root_view.dart';
import 'package:my_app/routes/app_routes.dart';
import 'package:my_app/theme/app_system_ui.dart';

import 'layout/fakes.dart';
import 'layout/layout_harness.dart';

/// «دوراتي» للزائر: ما سيجده هنا ودعوة لإنشاء حساب أو الدخول، وتتسع لكل الشاشات.
Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(360, 640),
  double scale = 1,
  String locale = 'ar',
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  Get.locale = Locale(locale);
  await registerFakes(loggedIn: false, locale: locale);
  await tester.pumpWidget(auditApp(child: const RootView(), locale: locale, scale: scale, boundaryKey: GlobalKey()));
  await tester.pump(const Duration(milliseconds: 600));
  Get.find<RootController>().changeTab(3);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(loadAuditFonts);
  tearDown(Get.reset);

  for (final (size, scale, locale) in const [
    (Size(360, 640), 1.0, 'ar'),
    (Size(320, 568), 1.0, 'ar'),
    (Size(320, 568), 2.0, 'ar'),
    (Size(360, 640), 1.3, 'en'),
    (Size(360, 300), 1.0, 'ar'),
    (Size(412, 915), 1.0, 'ar'),
    (Size(820, 1180), 1.0, 'ar'),
  ]) {
    testWidgets('${size.width}x${size.height} x$scale $locale: fits, and both buttons can be reached', (tester) async {
      await _pump(tester, size: size, scale: scale, locale: locale);
      expect(tester.takeException(), isNull);
      for (final text in ['guest_courses_subtitle', 'guest_pending_text', 'guest_confirmed_text', 'guest_done_text']) {
        expect(find.text(text.tr), findsOneWidget, reason: text);
      }
      for (final button in [find.byType(RegisterGradientButton), find.byType(RegisterGhostButton)]) {
        final shown = find.descendant(of: find.byType(MyCoursesGuestView), matching: button);
        await tester.ensureVisible(shown);
        await tester.pump();
        expect(shown.hitTestable(), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the buttons lead to sign-up and login', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await registerFakes(loggedIn: false, locale: 'ar');
    for (final (label, route) in [('register_free', AppRoutes.register), ('have_account_login', AppRoutes.login)]) {
      await tester.pumpWidget(
        GetMaterialApp(
          key: UniqueKey(),
          home: const Scaffold(body: MyCoursesGuestView()),
          getPages: [GetPage(name: route, page: () => Text('page $route'))],
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(label.tr));
      await tester.tap(find.text(label.tr));
      await tester.pumpAndSettle();
      expect(find.text('page $route'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('white status bar icons over the purple header, for guests too', (tester) async {
    await _pump(tester);
    final style = SystemChrome.latestStyle;
    expect(style?.statusBarIconBrightness, AppSystemUi.lightIcons.statusBarIconBrightness);
  });
}
