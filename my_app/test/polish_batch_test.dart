import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/locale/app_translations.dart';
import 'package:my_app/core/locale/plural.dart';
import 'package:my_app/widgets/design_system.dart';

import 'layout/layout_harness.dart';

/// دفعة التحسينات: Hero صورة الدورة، أسماء الأزرار الأيقونية، شريط حالة البطاقة الصفّية، وجمع «يبدأ بعد».
void main() {
  setUpAll(loadAuditFonts);
  tearDown(Get.reset);

  Widget host(Widget child) => GetMaterialApp(
    translations: AppTranslations(),
    locale: const Locale('ar'),
    home: Scaffold(body: Center(child: child)),
  );

  testWidgets('an icon-only circle button exposes its name as tooltip and semantics', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      host(AppIconCircleButton(onTap: () {}, icon: Icons.settings_outlined, semanticLabel: 'الإعدادات')),
    );
    expect(find.byTooltip('الإعدادات'), findsOneWidget);
    expect(find.bySemanticsLabel('الإعدادات'), findsWidgets);
    handle.dispose();
  });

  testWidgets('"starts in N days" uses the right Arabic plural forms', (tester) async {
    await tester.pumpWidget(host(const SizedBox()));
    expect(pluralTr('card_starts_in', 1), 'يبدأ بعد يوم واحد');
    expect(pluralTr('card_starts_in', 2), 'يبدأ بعد يومين');
    expect(pluralTr('card_starts_in', 5), 'يبدأ بعد 5 أيام');
    expect(pluralTr('card_starts_in', 15), 'يبدأ بعد 15 يوماً');
  });
}
