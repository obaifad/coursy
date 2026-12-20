import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/locale/app_translations.dart';
import 'package:my_app/core/locale/plural.dart';
import 'package:my_app/core/models/app_models.dart';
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

  Color pillColor(WidgetTester tester, String text) {
    final box = find.ancestor(of: find.text(text), matching: find.byType(DecoratedBox)).first;
    return (tester.widget<DecoratedBox>(box).decoration as BoxDecoration).color!;
  }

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
          // لا أقصر من الصورة وحشوتها.
          expect(
            tester.getSize(find.byType(CourseListCard)).height,
            greaterThanOrEqualTo(CourseListCard.thumbSize + CourseListCard.padding * 2),
          );
        }
      });
    }
  }

  testWidgets('category pill, title, institute with verified badge, weeks · level, no rating text, price soon', (
    tester,
  ) async {
    var taps = 0;
    final c = course({'price': null});
    await pumpCard(tester, c, screenWidth: 360, onTap: () => taps++);

    expect(find.text('شهادة ثانوية'), findsOneWidget);
    expect(pillColor(tester, 'شهادة ثانوية'), CourseListCard.lavender);
    expect(find.text(c.title), findsOneWidget);
    expect(find.text('معهد خطوة التعليمي'), findsOneWidget);
    expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
    expect(find.text('${pluralTr('card_weeks', c.durationWeeks!)} · ${c.level}'), findsOneWidget);
    expect(find.textContaining('rating_none_short'.tr), findsNothing, reason: 'no «no ratings» text');
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    expect(find.text('price_on_request'.tr), findsOneWidget);
    // القلب بلا دائرة زجاجية فوق البطاقة البيضاء.
    expect(find.byIcon(Icons.favorite_border_rounded), findsNothing, reason: 'no FavoritesService in this test');

    // الصورة واضحة: لا طبقة لونية فوقها داخل البطاقة.
    expect(find.byType(BackdropFilter), findsNothing);

    await tester.tap(find.text(c.title));
    expect(taps, 1);
  });

  testWidgets('a rated course shows ★ and its rating next to the duration', (tester) async {
    await pumpCard(tester, course({'average_rating': 4.5, 'reviews_count': 3}), screenWidth: 360);
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    expect(find.text('4.5'), findsOneWidget);
  });

  testWidgets('the image runs the full height of the text column', (tester) async {
    await pumpCard(tester, course({}), screenWidth: 360);
    final card = tester.getRect(find.byType(CourseListCard));
    final image = tester.getRect(
      find.descendant(
        of: find.byType(CourseListCard),
        matching: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_CourseCardImage'),
      ),
    );
    expect(image.top, moreOrLessEquals(card.top + CourseListCard.padding, epsilon: 1.5));
    expect(image.bottom, moreOrLessEquals(card.bottom - CourseListCard.padding, epsilon: 1.5));
    expect(image.width, CourseListCard.thumbSize);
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

  testWidgets('a free course shows a green «free» pill', (tester) async {
    final c = course({'is_free': 1});
    await pumpCard(tester, c, screenWidth: 360);
    expect(find.text('price_free'.tr), findsOneWidget);
    expect(pillColor(tester, 'price_free'.tr), const Color(0xFFE8F8F0));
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
