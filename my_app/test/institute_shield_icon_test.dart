import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/theme/app_colors.dart';
import 'package:my_app/widgets/design_system.dart';

import 'layout/layout_harness.dart';

/// شارة «الأعلى تقييماً» (تقييم 4.5 فأكثر) بأيقونة درع التوثيق لا الكأس، في بطاقة القائمة. بطاقة الرئيسية تعرض التقييم نفسه، أو لا شيء.
/// في بطاقة القائمة الدرع أخضر: البرتقالي لنجمة التقييم بجانبه.
InstituteModel _institute(double rating) => InstituteModel.fromJson({
  'id': 5,
  'name_ar': 'معهد',
  'name_en': 'Institute',
  'average_rating': rating,
  'is_verified': false,
});

void main() {
  setUpAll(loadAuditFonts);

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(400 * 2, 900 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(auditApp(child: child, locale: 'ar', scale: 1, boundaryKey: GlobalKey()));
    await tester.pump();
  }

  testWidgets('list card: top-rated institute shows the shield, no trophy', (tester) async {
    await pump(tester, InstituteListCard(institute: _institute(4.8)));
    expect(find.byIcon(Icons.verified_user_rounded), findsOneWidget);
    expect(find.byIcon(Icons.emoji_events_rounded), findsNothing);
  });

  testWidgets('list card: the shield is green, not the orange of the rating star', (tester) async {
    await pump(tester, InstituteListCard(institute: _institute(4.8)));
    final shield = tester.widget<Icon>(find.byIcon(Icons.verified_user_rounded));
    expect(shield.color, AppColors.success);
  });

  testWidgets('list card: a lower rating shows neither', (tester) async {
    await pump(tester, InstituteListCard(institute: _institute(4.0)));
    expect(find.byIcon(Icons.verified_user_rounded), findsNothing);
    expect(find.byIcon(Icons.emoji_events_rounded), findsNothing);
  });

  testWidgets('home card: the rating is a star chip on the cover', (tester) async {
    await pump(tester, Center(child: InstituteMiniCard(institute: _institute(4.8))));
    expect(find.text('4.8'), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    expect(find.text('معهد'), findsOneWidget, reason: 'no cover image: the name must stay visible');
  });

  testWidgets('home card: no rating shows nothing at all', (tester) async {
    await pump(tester, Center(child: InstituteMiniCard(institute: _institute(0))));
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    expect(find.byIcon(Icons.star_outline_rounded), findsNothing);
    expect(find.text('لا تقييمات بعد'), findsNothing);
    expect(find.text('0.0'), findsNothing);
  });

  testWidgets('home card: the name is not written over a cover image', (tester) async {
    final institute = InstituteModel.fromJson({
      'id': 6,
      'name_ar': 'معهد',
      'name_en': 'Institute',
      'cover_image': 'https://example.com/cover.png',
    });
    expect(institute.resolvedCoverImageUrl, isNotNull);
    await pump(tester, Center(child: InstituteMiniCard(institute: institute)));
    expect(find.text('معهد'), findsNothing);
  });
}
