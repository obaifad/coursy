import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/modules/auth/controllers/auth_controller.dart';
import 'package:my_app/modules/auth/views/auth_views.dart';
import 'package:my_app/modules/auth/views/register_view.dart';
import 'package:my_app/modules/auth/widgets/login_hero_header.dart';
import 'package:my_app/modules/auth/widgets/register_form_widgets.dart';
import 'package:my_app/modules/auth/widgets/study_book_illustration.dart';

import 'layout/fakes.dart';
import 'layout/layout_harness.dart';

/// شاشتا الدخول والتسجيل على كل المقاسات: لا فيضان، والزران ظاهران بلا تمرير، والرسمة لا تغطي النص.
void main() {
  setUpAll(loadAuditFonts);

  Future<void> show(
    WidgetTester tester,
    Size size, {
    double scale = 1,
    String locale = 'ar',
    Widget view = const LoginView(),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24);
    tester.view.viewPadding = const FakeViewPadding(top: 24);
    addTearDown(tester.view.reset);
    await registerFakes(loggedIn: false, locale: locale);
    Get.locale = Locale(locale);
    Get.put(AuthController());
    await tester.pumpWidget(auditApp(child: view, locale: locale, scale: scale, boundaryKey: GlobalKey()));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    FakeApi.reset();
    Get.reset();
  }

  Finder guest() => find.widgetWithText(RegisterGhostButton, 'guest_visit_short'.tr);
  Finder register() => find.widgetWithText(RegisterGhostButton, 'register_short'.tr);

  for (final locale in ['ar', 'en']) {
    for (final (size, scale) in const [
      (Size(320, 568), 1.0),
      (Size(360, 640), 1.0),
      (Size(360, 640), 1.3),
      (Size(360, 800), 1.0),
      (Size(412, 915), 1.0),
      (Size(590, 860), 1.0),
    ]) {
      testWidgets('phone ${size.width}x${size.height} x$scale $locale: both buttons visible without scrolling', (
        tester,
      ) async {
        await show(tester, size, scale: scale, locale: locale);
        expect(tester.takeException(), isNull);
        expect(tester.getRect(guest()).bottom, lessThanOrEqualTo(size.height));
        expect(tester.getRect(register()).bottom, lessThanOrEqualTo(size.height));

        // الرسمة داخل الشاشة، ولا تلمس نص الترحيب.
        final art = tester.getRect(find.byType(StudyBookIllustration));
        expect(art.left, greaterThanOrEqualTo(0));
        expect(art.right, lessThanOrEqualTo(size.width));
        for (final key in ['login_welcome_back', 'app_tagline']) {
          expect(art.overlaps(tester.getRect(find.text(key.tr))), isFalse, reason: key);
        }
        // البطاقة فوق حافة الرأس الملوّن.
        final header = tester.getRect(find.byType(LoginHeroHeader));
        expect(tester.getRect(find.byType(RegisterFloatingCard)).top, closeTo(header.bottom, 0.5));
        await close(tester);
      });
    }

    testWidgets('very large text $locale: buttons stack, the drawing gives way, everything is reachable', (
      tester,
    ) async {
      await show(tester, const Size(320, 568), scale: 2, locale: locale);
      expect(tester.takeException(), isNull);
      expect(find.byType(StudyBookIllustration), findsNothing);
      expect(tester.getRect(register()).top, greaterThan(tester.getRect(guest()).bottom));
      await tester.ensureVisible(register());
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(register()).bottom, lessThanOrEqualTo(568));
      await close(tester);
    });

    for (final size in const [Size(800, 360), Size(820, 1180), Size(1280, 800)]) {
      testWidgets('wide ${size.width}x${size.height} $locale: form and panel side by side', (tester) async {
        await show(tester, size, locale: locale);
        expect(tester.takeException(), isNull);
        expect(find.byType(LoginHeroHeader), findsNothing);
        expect(find.byType(StudyBookIllustration), findsOneWidget);
        await close(tester);
      });
    }

    testWidgets('sign-up $locale: the first step fits a short phone without scrolling', (tester) async {
      await show(tester, const Size(360, 640), locale: locale, view: const RegisterView());
      expect(tester.takeException(), isNull);
      for (final key in ['guest_visit_short', 'have_account_short']) {
        final button = find.widgetWithText(RegisterGhostButton, key.tr);
        expect(tester.getRect(button).bottom, lessThanOrEqualTo(640), reason: key);
      }
      await close(tester);
    });

    for (final (size, scale) in const [
      (Size(320, 568), 1.0),
      (Size(360, 640), 1.3),
      (Size(320, 568), 2.0),
      (Size(412, 915), 1.0),
      (Size(800, 360), 1.0),
      (Size(820, 1180), 1.0),
      // نصف الشاشة عند تقسيمها.
      (Size(360, 300), 1.0),
    ]) {
      testWidgets('sign-up ${size.width}x${size.height} x$scale $locale: no step overflows, all reachable', (
        tester,
      ) async {
        await show(tester, size, scale: scale, locale: locale, view: const RegisterView());
        for (var step = 0; step < 3; step++) {
          Get.find<AuthController>().registerStep.value = step;
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull, reason: 'step $step');
          if (step > 0) {
            // كلمة «السابق» على سطر واحد.
            final previous = tester.getSize(find.text('previous'.tr));
            expect(previous.height, lessThan(previous.width), reason: 'step $step');
          }
          final last = find.widgetWithText(RegisterGhostButton, 'guest_visit_short'.tr);
          await tester.ensureVisible(last);
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.getRect(last).bottom, lessThanOrEqualTo(size.height), reason: 'step $step');
        }
        await close(tester);
      });
    }

    testWidgets('login in a very short window $locale', (tester) async {
      await show(tester, const Size(360, 300), locale: locale);
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }
}
