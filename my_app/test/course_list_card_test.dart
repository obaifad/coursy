import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/locale/app_translations.dart';
import 'package:my_app/core/locale/plural.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/core/utils/course_subject.dart';
import 'package:my_app/widgets/app_widgets.dart';
import 'package:my_app/widgets/course_favorite_button.dart';

import 'favorites_fakes.dart';
import 'layout/layout_harness.dart';
import 'layout/sample_data.dart';

/// بطاقة «كل الدورات» البيضاء الأفقية: تتّسع بأي عرض هاتف وحجم خط، وتعرض أجزاءها بالألوان المطلوبة.
void main() {
  setUpAll(loadAuditFonts);
  setUp(() => Get.locale = const Locale('ar'));
  tearDown(Get.reset);

  Future<void> pumpCard(
    WidgetTester tester,
    CourseModel course, {
    required double screenWidth,
    double textScale = 1,
    VoidCallback? onTap,
  }) async {
    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('ar'),
        home: MediaQuery(
          data: MediaQueryData(size: Size(screenWidth, 800), textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.topCenter,
                child: CourseListCard(course: course, onTap: onTap),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  CourseModel course(Map<String, dynamic> extra) => CourseModel.fromJson({
    'id': 5,
    'title_ar': 'دورة البكلوريا الشاملة – علمي',
    'title_en': 'Comprehensive Baccalaureate – Science',
    'category': {'id': 41, 'name_ar': 'شهادة ثانوية', 'name_en': 'Secondary certificate'},
    'level': 'beginner',
    'start_date': '2026-10-01',
    'end_date': '2027-03-31',
    'institute': {
      'id': 63,
      'name_ar': 'معهد خطوة التعليمي',
      'name_en': 'Khatwa Institute',
      'logo': 'institutes/logos/khatwa.jpg',
      'is_verified': 1,
    },
    'image': 'https://coursy.sy/storage/courses/sample.jpg',
    ...extra,
  });

  Color? textColor(WidgetTester tester, String text) => tester.widget<Text>(find.text(text)).style?.color;

  for (final width in [320.0, 360.0, 411.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('sample courses fit a ${width.toInt()}dp phone at text scale $scale', (tester) async {
        tester.view.physicalSize = Size(width * 3, 2400);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final withImages = sampleCourses().map((c) => c.copyWith(imageUrl: 'https://coursy.sy/storage/c${c.id}.jpg'));
        for (final c in [...sampleCourses(), ...withImages]) {
          await pumpCard(tester, c, screenWidth: width, textScale: scale);
          expect(tester.takeException(), isNull, reason: c.title);
          expect(tester.getSize(find.byType(CourseListCard)).height, greaterThanOrEqualTo(CourseListCard.minHeight));
        }
      });
    }
  }

  testWidgets('subject tile, category, title, verified institute, start date and length, no rating text, price soon', (
    tester,
  ) async {
    var taps = 0;
    final c = course({'price': null});
    await pumpCard(tester, c, screenWidth: 360, onTap: () => taps++);

    expect(find.text('شهادة ثانوية'), findsOneWidget);
    expect(tester.widget<CourseSubjectTile>(find.byType(CourseSubjectTile)).subject, CourseSubject.all);
    expect(textColor(tester, 'شهادة ثانوية'), courseSubjectColors(CourseSubject.all).dark);
    expect(find.text(c.title), findsOneWidget);
    expect(find.text('معهد خطوة التعليمي'), findsOneWidget);
    expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
    expect(find.byIcon(Icons.calendar_today_rounded), findsOneWidget);
    expect(find.text(pluralTr('card_weeks', c.durationWeeks!)), findsOneWidget);
    expect(find.text(c.level), findsNothing);
    expect(find.textContaining('rating_none_short'.tr), findsNothing, reason: 'no «no ratings» text');
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    expect(find.text('price_on_request'.tr), findsOneWidget);
    // القلب بلا دائرة زجاجية فوق البطاقة البيضاء.
    expect(find.byIcon(Icons.favorite_border_rounded), findsNothing, reason: 'no FavoritesService in this test');

    await tester.tap(find.text(c.title));
    expect(taps, 1);
  });

  testWidgets('a rated course shows ★ and its rating', (tester) async {
    await pumpCard(tester, course({'average_rating': 4.5, 'reviews_count': 3}), screenWidth: 360);
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    expect(find.text('4.5'), findsOneWidget);
  });

  testWidgets('the tile runs the full height of the card, and the poster is not downloaded', (tester) async {
    await pumpCard(tester, course({}), screenWidth: 360);
    final card = tester.getRect(find.byType(CourseListCard));
    final tile = tester.getRect(find.byType(CourseSubjectTile));
    expect(tile.top, moreOrLessEquals(card.top, epsilon: 1.5));
    expect(tile.bottom, moreOrLessEquals(card.bottom, epsilon: 1.5));
    expect(tile.right, moreOrLessEquals(card.right, epsilon: 1.5), reason: 'start side in Arabic');
    expect(tile.width, CourseListCard.tileWidth);
    final urls = tester.widgetList<AppNetworkImage>(find.byType(AppNetworkImage)).map((i) => i.url);
    expect(urls.where((u) => u.contains('courses/sample.jpg')), isEmpty);
  });

  testWidgets('sessions replace weeks; a past start says so; nothing known shows the level', (tester) async {
    await pumpCard(tester, course({'start_date': '2099-04-17', 'sessions_count': 10}), screenWidth: 360);
    expect(find.text('17/4/2099'), findsOneWidget);
    expect(find.text('10 جلسات'), findsOneWidget);

    await pumpCard(tester, course({'start_date': '2020-04-17', 'end_date': null}), screenWidth: 360);
    expect(find.text('بدأت 17/4/2020'), findsOneWidget);

    final bare = course({'start_date': null, 'end_date': null});
    await pumpCard(tester, bare, screenWidth: 360);
    expect(find.text(bare.level), findsOneWidget);
  });

  testWidgets('English: the verified badge sits right after a long institute name', (tester) async {
    Get.locale = const Locale('en');
    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('en'),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.topCenter,
              child: CourseListCard(
                course: course({
                  'institute': {
                    'id': 1,
                    'name_en': 'Arc - Al Nahda Academy for Professional Training',
                    'name_ar': 'x',
                    'is_verified': 1,
                  },
                }),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    final name = tester.getRect(find.textContaining('Arc - Al Nahda'));
    final badge = tester.getRect(find.byIcon(Icons.verified_rounded));
    expect(badge.left - name.right, lessThanOrEqualTo(6), reason: 'badge right next to the name');
  });

  testWidgets('a free course shows a green «free»', (tester) async {
    final c = course({'is_free': 1});
    await pumpCard(tester, c, screenWidth: 360);
    expect(find.text('price_free'.tr), findsOneWidget);
    expect(textColor(tester, 'price_free'.tr), const Color(0xFF12804A));
  });

  testWidgets('an unverified institute has no badge', (tester) async {
    final c = course({
      'institute': {'id': 63, 'name_ar': 'معهد خطوة التعليمي', 'is_verified': 0},
    });
    await pumpCard(tester, c, screenWidth: 360);
    expect(find.byIcon(Icons.verified_rounded), findsNothing);
    expect(find.byIcon(Icons.account_balance_rounded), findsOneWidget, reason: 'fallback when there is no logo');
  });

  test('the course model reads the institute logo and verification', () {
    final c = course({});
    expect(c.instituteVerified, isTrue);
    expect(c.resolvedInstituteLogoUrl, endsWith('institutes/logos/khatwa.jpg'));
    final copy = c.copyWith(rating: 4);
    expect(copy.instituteVerified, isTrue);
    expect(copy.instituteLogoUrl, c.instituteLogoUrl);
  });

  for (final locale in ['ar', 'en']) {
    testWidgets('the whole 48×48 heart area toggles the favorite and never opens the course ($locale)', (tester) async {
      final (service, repo) = await setupScriptedFavorites(loggedIn: true, locale: locale);
      Get.locale = Locale(locale);
      var opened = 0;
      final c = course({});
      await tester.pumpWidget(
        GetMaterialApp(
          translations: AppTranslations(),
          locale: Locale(locale),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.topCenter,
                child: CourseListCard(course: c, onTap: () => opened++),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final heart = tester.getRect(find.byType(CourseFavoriteButton));
      final card = tester.getRect(find.byType(CourseListCard));
      expect(heart.size, const Size.square(CourseFavoriteButton.tapTarget));
      expect(card.contains(heart.topLeft) && card.contains(heart.bottomRight - const Offset(1, 1)), isTrue);
      // في زاوية النهاية العليا: يسار بالعربية، يمين بالإنجليزية.
      if (locale == 'ar') {
        expect(heart.left - card.left, lessThan(4));
      } else {
        expect(card.right - heart.right, lessThan(4));
      }

      // الحواف الأربع للمساحة (كانت تفتح الدورة: اللمس لم يكن يُقبل خارج مكان 28×26).
      final edges = [
        heart.topLeft + const Offset(2, 2),
        heart.topRight + const Offset(-2, 2),
        heart.bottomLeft + const Offset(2, -2),
        heart.bottomRight + const Offset(-2, -2),
      ];
      var expected = false;
      for (final point in edges) {
        await tester.tapAt(point);
        await tester.pump(const Duration(milliseconds: 500));
        expected = !expected;
        expect(service.isCourseFavorite(c.id), expected, reason: 'tap at $point');
      }
      expect(opened, 0);

      // وخارج المساحة تفتح الدورة كما يجب.
      await tester.tapAt(card.center);
      await tester.pump();
      expect(opened, 1);
      await tester.pumpAndSettle();
      expect(repo.adds + repo.removes, greaterThan(0));
    });
  }
}
