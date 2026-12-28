import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/modules/profile/views/profile_views.dart';
import 'package:my_app/theme/app_system_ui.dart';

import '../layout/fakes.dart';
import '../layout/layout_harness.dart';

/// «حسابي»: كتابة شريط الحالة بيضاء فوق الرأس البنفسجي، وداكنة بعد أن يتمرّر.
void main() {
  setUpAll(loadAuditFonts);
  tearDown(Get.reset);

  for (final loggedIn in [true, false]) {
    testWidgets('status bar follows the header (logged in: $loggedIn)', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await registerFakes(loggedIn: loggedIn, locale: 'ar');
      Get.locale = const Locale('ar');
      tester.view.physicalSize = const Size(360, 420);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 24);
      addTearDown(tester.view.reset);
      // كما في RootView: التبويب كله داخل شريط بكتابة بيضاء.
      await tester.pumpWidget(
        auditApp(
          locale: 'ar',
          scale: 1,
          boundaryKey: GlobalKey(),
          child: const AppStatusBar(lightIcons: true, child: ProfileView()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      final strip = find.byKey(const ValueKey('profile_status_strip'));
      Brightness? icons() => SystemChrome.latestStyle?.statusBarIconBrightness;
      expect(icons(), Brightness.light);
      expect(strip, findsNothing);

      final list = find.byType(ListView);
      await tester.drag(list, const Offset(0, -60));
      await tester.pump();
      await tester.pump();
      expect(icons(), Brightness.light, reason: 'the purple header is still behind the status bar');

      for (var i = 0; i < 4; i++) {
        await tester.drag(list, const Offset(0, -300));
        await tester.pump();
      }
      await tester.pump();
      expect(icons(), Brightness.dark);
      expect(tester.getSize(strip), const Size(360, 24));

      for (var i = 0; i < 6; i++) {
        await tester.drag(list, const Offset(0, 300));
        await tester.pump();
      }
      await tester.pump();
      expect(icons(), Brightness.light);
      expect(strip, findsNothing);
      expect(tester.takeException(), isNull);
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
