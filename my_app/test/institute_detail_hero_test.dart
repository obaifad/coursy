import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/modules/institutes/widgets/institute_detail_hero.dart';
import 'package:my_app/theme/app_colors.dart';
import 'package:my_app/widgets/app_widgets.dart';
import 'package:my_app/widgets/design_system.dart';

import 'layout/layout_harness.dart';

/// رأس صفحة المعهد: لا شيء فوق الغلاف (كان الشعار والاسم يغطيان ما هو مكتوب فيه)، والأزرار بحسب بيانات المعهد.
void main() {
  setUpAll(loadAuditFonts);
  tearDown(Get.reset);

  InstituteModel institute({String? cover, String? phone, String? whatsapp, double? lat, double? lng}) =>
      InstituteModel(
        id: 1,
        name: 'معهد اليمان للعلوم واللغات',
        city: 'دمشق',
        rating: 0,
        coursesCount: 0,
        isVerified: true,
        logoUrl: 'https://coursy.sy/storage/logo.png',
        coverImageUrl: cover,
        phone: phone,
        whatsapp: whatsapp,
        latitude: lat,
        longitude: lng,
      );

  Future<void> pump(WidgetTester tester, InstituteModel item, {double width = 360, double scale = 1}) async {
    Get.locale = const Locale('ar');
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // شجرة جديدة لكل عرض: Navigator يُبقي صفحته الأولى.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      auditApp(
        locale: 'ar',
        scale: scale,
        boundaryKey: GlobalKey(),
        child: Builder(
          builder: (context) => Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height:
                  MediaQuery.paddingOf(context).top +
                  InstituteDetailHero.expandedHeight(context, item) -
                  AppDetailHero.tabBarHeight,
              child: InstituteDetailHero(institute: item, coursesCount: 39),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }

  const cover = 'https://coursy.sy/storage/cover.jpg';

  for (final (width, scale) in [(320.0, 1.3), (360.0, 1.0), (800.0, 1.0)]) {
    testWidgets('nothing covers the cover @ $width x$scale', (tester) async {
      await pump(
        tester,
        institute(cover: cover, phone: '011', whatsapp: '099', lat: 33.4, lng: 36.2),
        width: width,
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      final image = tester.getRect(
        find.byWidgetPredicate((w) => w is AppNetworkImage && w.url == cover && w.fit == BoxFit.contain),
      );
      final logo = tester.getRect(find.byWidgetPredicate((w) => w is AppNetworkImage && w.url.endsWith('logo.png')));
      final name = tester.getRect(find.text('معهد اليمان للعلوم واللغات'));
      expect(logo.top, greaterThanOrEqualTo(image.bottom));
      // الشعار ملاصق للغلاف وبجانب الاسم: كان بينهما شريط فارغ والشعار معلّقاً فيه.
      expect(logo.top - image.bottom, lessThan(12));
      expect(name.right, lessThan(logo.left));
      expect(name.top, lessThan(logo.bottom));
      // الورقة لا تصل إلى آخر سطر مكتوب في الأغلفة (92% من ارتفاعها).
      final sheet = tester.getRect(
        find
            .byWidgetPredicate(
              (w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).color == AppColors.card,
            )
            .first,
      );
      expect(sheet.top, greaterThan(image.top + image.height * 0.92));
    });
  }

  testWidgets('actions follow the data: WhatsApp first and highlighted, then call and map', (tester) async {
    await pump(tester, institute(cover: cover, phone: '011', whatsapp: '099', lat: 33.4, lng: 36.2));
    Color? fill(String key) =>
        tester.widget<Material>(find.ancestor(of: find.text(key.tr), matching: find.byType(Material)).first).color;
    expect(fill('contact_whatsapp'), AppColors.primaryStrong);
    expect(fill('contact_call'), AppColors.indicatorFill);
    expect(find.text('contact_map'.tr), findsOneWidget);
    expect(find.text('39 دورة'), findsOneWidget);

    await pump(tester, institute(phone: '011'));
    expect(fill('contact_call'), AppColors.primaryStrong);
    expect(find.text('contact_whatsapp'.tr), findsNothing);
    expect(find.text('contact_map'.tr), findsNothing);
  });

  testWidgets('no cover and no contacts: a short header without an empty button row', (tester) async {
    await pump(tester, institute());
    final short = tester.getSize(find.byType(InstituteDetailHero)).height;
    await pump(tester, institute(cover: cover, phone: '011'));
    expect(tester.getSize(find.byType(InstituteDetailHero)).height - short, greaterThan(150));
    expect(tester.takeException(), isNull);
  });
}
