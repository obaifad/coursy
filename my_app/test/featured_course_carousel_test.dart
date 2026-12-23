import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/modules/home/widgets/featured_course_carousel.dart';

import 'layout/layout_harness.dart';
import 'layout/sample_data.dart';

CourseModel _course(int id, {String? discount, String price = '100000', bool featured = true}) {
  return CourseModel.fromJson({
    'id': id,
    'title_ar': 'دورة رقم $id',
    'title_en': 'Course $id',
    'price': price,
    if (discount != null) 'discount_price': discount,
    'is_featured': featured ? 1 : 0,
    'average_rating': '4.5',
  });
}

Widget _host(List<CourseModel> courses, {ValueChanged<CourseModel>? onOpen}) {
  return MaterialApp(
    home: Scaffold(
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: FeaturedCourseCarousel(courses: courses, onOpenCourse: onOpen, interval: const Duration(seconds: 4)),
      ),
    ),
  );
}

/// أي بطاقة تظهر في منتصف الشاشة الآن.
int _centeredCourseId(WidgetTester tester) {
  final center = tester.getCenter(find.byType(FeaturedCourseCarousel)).dx;
  final cards = find.textContaining('دورة رقم');
  int? best;
  var bestDistance = double.infinity;
  for (final element in cards.evaluate()) {
    final text = (element.widget as Text).data!;
    final id = int.parse(text.split(' ').last);
    final distance = (tester.getCenter(find.byWidget(element.widget)).dx - center).abs();
    if (distance < bestDistance) {
      bestDistance = distance;
      best = id;
    }
  }
  return best!;
}

void main() {
  final courses = [_course(1), _course(2), _course(3)];

  testWidgets('auto-advances to the next course after the interval', (tester) async {
    await tester.pumpWidget(_host(courses));
    final first = _centeredCourseId(tester);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(_centeredCourseId(tester), isNot(first));
  });

  testWidgets('pauses while the card is touched and resumes after release', (tester) async {
    await tester.pumpWidget(_host(courses, onOpen: (_) {}));
    final first = _centeredCourseId(tester);

    final gesture = await tester.startGesture(tester.getCenter(find.byType(FeaturedCourseCarousel)));
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(_centeredCourseId(tester), first, reason: 'held card must not advance');

    await gesture.up();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(_centeredCourseId(tester), isNot(first), reason: 'resumes after release');
  });

  testWidgets('tapping a card or its button opens that course', (tester) async {
    final opened = <int>[];
    await tester.pumpWidget(_host(courses, onOpen: (c) => opened.add(c.id)));
    final shown = _centeredCourseId(tester);

    await tester.tap(find.text('banner_details').hitTestable().first);
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byType(FeaturedCourseCarousel)) + const Offset(0, -40));
    await tester.pump();

    expect(opened, [shown, shown]);
  });

  testWidgets('a single course shows no indicator and never auto-scrolls', (tester) async {
    await tester.pumpWidget(_host([_course(7)]));

    expect(find.byKey(const ValueKey('carousel-pill')), findsNothing);
    await tester.pump(const Duration(seconds: 12));
    expect(_centeredCourseId(tester), 7);
  });

  testWidgets('shows one dot per course, one sliding pill, and nothing for an empty list', (tester) async {
    await tester.pumpWidget(_host(courses));
    for (var i = 0; i < 3; i++) {
      expect(find.byKey(ValueKey('carousel-dot-$i')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('carousel-pill')), findsOneWidget);

    await tester.pumpWidget(_host(const []));
    expect(find.byType(PageView), findsNothing);
  });

  testWidgets('tapping a dot slides to that course and moves the pill over it', (tester) async {
    await tester.pumpWidget(_host(courses));
    final pill = find.byKey(const ValueKey('carousel-pill'));
    final before = tester.getCenter(pill).dx;
    final first = _centeredCourseId(tester);

    await tester.tap(find.byKey(const ValueKey('carousel-dot-2')));
    await tester.pumpAndSettle();

    expect(_centeredCourseId(tester), isNot(first));
    final dot = tester.getCenter(find.byKey(const ValueKey('carousel-dot-2'))).dx;
    expect(tester.getCenter(pill).dx, closeTo(dot, 1));
    expect(tester.getCenter(pill).dx, isNot(closeTo(before, 1)));
  });

  testWidgets('renders the audit sample courses (long titles, discount) without overflow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host(sampleCourses()));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  group('capsule date', () {
    final now = DateTime(2026, 12, 23, 15);
    ({String labelKey, DateTime date})? of(Map<String, dynamic> json) =>
        courseBannerDate(CourseModel.fromJson({'id': 1, 'title_ar': 'دورة', ...json}), now: now);

    test('a registration deadline comes first', () {
      final d = of({
        'start_date': '2027-01-13',
        'end_date': '2027-01-20',
        'registration_deadline': '2027-01-10T00:00:00.000000Z',
      });
      expect(d, (labelKey: 'banner_registration_ends', date: DateTime(2027, 1, 10)));
      expect(
        of({'start_date': '2027-01-13', 'registration_deadline': '2026-12-23'})!.labelKey,
        'banner_registration_ends',
        reason: 'the last day still counts',
      );
    });

    test('no deadline (or a past one): the start date', () {
      expect(of({'start_date': '2027-04-17', 'end_date': '2027-05-17'}), (
        labelKey: 'starts_on',
        date: DateTime(2027, 4, 17),
      ));
      expect(of({'start_date': '2027-04-17'})!.labelKey, 'starts_on');
      expect(of({'start_date': '2027-01-13', 'registration_deadline': '2026-12-20'})!.labelKey, 'starts_on');
      expect(of({'start_date': '2026-12-23'})!.labelKey, 'starts_on', reason: 'today');
      expect(of({'start_date': '2026-12-01', 'end_date': '2027-05-31'})!.labelKey, 'banner_started_on');
    });

    test('a single session: its date, even with a deadline', () {
      expect(of({'start_date': '2026-12-24', 'sessions_count': 1, 'registration_deadline': '2026-12-24'}), (
        labelKey: 'banner_session_date',
        date: DateTime(2026, 12, 24),
      ));
      expect(of({'start_date': '2026-12-24', 'end_date': '2026-12-24'})!.labelKey, 'banner_session_date');
    });

    test('no dates: nothing', () => expect(of({}), isNull));
  });

  testWidgets('the capsule shows the date day-first, and only the button without one', (tester) async {
    final dated = CourseModel.fromJson({'id': 1, 'title_ar': 'دورة رقم 1', 'start_date': '2099-04-07'});
    await tester.pumpWidget(_host([dated]));
    expect(find.textContaining('07/04/2099'), findsOneWidget);
    expect(find.textContaining('starts_on'), findsOneWidget);
    expect(find.textContaining('banner_discount'), findsNothing);

    await tester.pumpWidget(_host([_course(2)]));
    await tester.pump();
    expect(find.byIcon(Icons.calendar_today_rounded), findsNothing);
    expect(find.text('banner_details'), findsOneWidget);
  });

  testWidgets('the longest Arabic label fits a 360dp phone at full size', (tester) async {
    await loadAuditFonts();
    tester.view.physicalSize = const Size(360 * 2, 640 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final course = CourseModel.fromJson({
      'id': 1,
      'title_ar': 'دورة',
      'start_date': '2099-10-28',
      'registration_deadline': '2099-10-28',
    });
    await tester.pumpWidget(
      auditApp(
        child: FeaturedCourseCarousel(courses: [course], onOpenCourse: (_) {}),
        locale: 'ar',
        scale: 1,
        boundaryKey: GlobalKey(),
      ),
    );
    await tester.pump();
    expect(find.textContaining('ينتهي التسجيل'), findsOneWidget);
    final box = find.ancestor(of: find.text('التفاصيل'), matching: find.byType(FittedBox)).first;
    final natural = tester.renderObject<RenderBox>(find.descendant(of: box, matching: find.byType(Container)).first);
    expect(natural.size.width, lessThanOrEqualTo(tester.getSize(box).width), reason: 'the capsule was scaled down');
  });

  test('discountPercent is derived from the real prices', () {
    expect(_course(1, price: '1500000', discount: '1200000').discountPercent, 20);
    expect(_course(1, price: '100000').discountPercent, isNull);
    expect(_course(1, price: '100000', discount: '100000').discountPercent, isNull);
    expect(_course(1, price: '100000', discount: '0').discountPercent, isNull);
  });
}
