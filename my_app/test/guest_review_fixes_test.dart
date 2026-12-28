import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:my_app/core/data/repositories/search_repository.dart';
import 'package:my_app/core/locale/plural.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/core/models/json_helpers.dart';
import 'package:my_app/core/navigation/app_navigation.dart';
import 'package:my_app/core/storage/token_storage.dart';
import 'package:my_app/modules/auth/controllers/auth_controller.dart';
import 'package:my_app/modules/auth/views/auth_views.dart';
import 'package:my_app/modules/auth/widgets/register_form_widgets.dart';
import 'package:my_app/modules/courses/controllers/course_details_controller.dart';
import 'package:my_app/modules/courses/views/course_details_view.dart';
import 'package:my_app/modules/institutes/controllers/institutes_controller.dart';
import 'package:my_app/modules/institutes/views/institutes_views.dart';
import 'package:my_app/modules/instructors/controllers/instructor_details_controller.dart';
import 'package:my_app/modules/instructors/views/instructor_details_view.dart';
import 'package:my_app/modules/search/controllers/search_controller.dart';
import 'package:my_app/modules/search/views/search_view.dart';

import 'layout/fakes.dart';
import 'layout/layout_harness.dart';
import 'layout/sample_data.dart';

/// ملاحظات تجربة التطبيق كزائر على هاتف عادي (Pixel 7) وعلى هاتف صغير بخط كبير (Nexus 5 ‏×1.3).
const _pixel7 = (name: 'pixel7', size: Size(412, 915), scale: 1.0);
const _small = (name: 'small', size: Size(360, 640), scale: 1.3);

void main() {
  setUpAll(loadAuditFonts);

  Future<void> show(
    WidgetTester tester,
    Widget view,
    ({String name, Size size, double scale}) phone,
    String shot,
  ) async {
    tester.view.physicalSize = phone.size;
    tester.view.devicePixelRatio = 1;
    // شريط الحالة وأزرار النظام كما على الجهاز.
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(tester.view.reset);
    Get.locale = const Locale('ar');
    final key = GlobalKey();
    await tester.pumpWidget(auditApp(child: view, locale: 'ar', scale: phone.scale, boundaryKey: key));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (layoutDumpDir.isEmpty) return;
    await tester.runAsync(() async {
      final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(layoutDumpDir).createSync(recursive: true);
      File('$layoutDumpDir/${shot}_${phone.name}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    FakeApi.reset();
    Get.reset();
  }

  /// كل نص من [labels] ظاهر كاملاً داخل عرض الشاشة وبلا «…».
  void expectFullyVisible(WidgetTester tester, Finder scope, List<String> labels, double width) {
    for (final label in labels) {
      final text = find.descendant(of: scope, matching: find.text(label));
      expect(text, findsWidgets, reason: label);
      final rect = tester.getRect(text.first);
      expect(rect.left, greaterThanOrEqualTo(0), reason: label);
      expect(rect.right, lessThanOrEqualTo(width), reason: label);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: text.first, matching: find.byType(RichText)).first,
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: label);
    }
  }

  for (final phone in [_pixel7, _small]) {
    testWidgets('search: all four tabs fit — ${phone.name}', (tester) async {
      await registerFakes(loggedIn: false, locale: 'ar');
      final c = Get.put(SearchPageController());
      c.queryController.text = 'رياضيات';
      await show(tester, const SearchView(), phone, 'search');
      final tabs = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_ScopeTabs');
      expect(tabs, findsOneWidget);
      expectFullyVisible(tester, tabs, [for (final s in SearchScope.values) s.labelKey.tr], phone.size.width);
      final box = tester.getRect(tabs);
      for (final s in SearchScope.values) {
        final r = tester.getRect(find.descendant(of: tabs, matching: find.text(s.labelKey.tr)));
        expect(r.left, greaterThanOrEqualTo(box.left), reason: s.labelKey);
        expect(r.right, lessThanOrEqualTo(box.right), reason: s.labelKey);
      }
      // مدة الدورة كاملة في البطاقة.
      final hours = pluralTr('hours_unit', 120);
      expect(find.text(hours), findsWidgets);
      expect(inspectText(tester).where((i) => i.$1 == 'truncated' && i.$2.contains(hours)), isEmpty);
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('login: guest button visible without scrolling, no panel behind the form — ${phone.name}', (
      tester,
    ) async {
      await registerFakes(loggedIn: false, locale: 'ar');
      Get.put(AuthController());
      await show(tester, const LoginView(), phone, 'login');
      final guest = find.widgetWithText(RegisterGhostButton, 'guest_visit_short'.tr);
      expect(tester.getRect(guest).bottom, lessThanOrEqualTo(phone.size.height - 48));
      expect(
        find.byWidgetPredicate(
          (w) =>
              (w is Container &&
                  w.decoration is BoxDecoration &&
                  (w.decoration! as BoxDecoration).gradient == RegisterDecor.background) ||
              (w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).gradient == RegisterDecor.background),
        ),
        findsNothing,
      );
      expect(inspectText(tester).where((i) => i.$1 == 'truncated'), isEmpty);
      await close(tester);
    });

    testWidgets('institutes: the title is not cut — ${phone.name}', (tester) async {
      await registerFakes(loggedIn: false, locale: 'ar');
      Get.put(InstitutesController());
      await show(tester, const Scaffold(body: InstitutesView()), phone, 'institutes');
      expect(
        inspectText(tester).where((i) => i.$2.contains('institutes_title'.tr.substring(0, 6)) && i.$1 == 'truncated'),
        isEmpty,
      );
      await close(tester);
    });

    testWidgets('course page: all four tabs fit — ${phone.name}', (tester) async {
      await registerFakes(loggedIn: false, locale: 'ar');
      final c = Get.put(CourseDetailsController(), tag: 'g');
      c.course.value = sampleCourses().first;
      await show(tester, const CourseDetailsView(controllerTag: 'g'), phone, 'course');
      expectFullyVisible(tester, find.byType(TabBar), [
        for (final k in ['tab_overview', 'tab_schedule', 'tab_instructor', 'tab_reviews']) k.tr,
      ], phone.size.width);
      await close(tester);
    });
  }

  testWidgets('course page: a shorter tab keeps the tabs pinned and the title in the bar', (tester) async {
    await registerFakes(loggedIn: false, locale: 'ar');
    final c = Get.put(CourseDetailsController(), tag: 'g');
    c.course.value = CourseModel.fromJson({
      'id': 1,
      'title_ar': 'الرياضيات - مكثفة بكالوريا علمي',
      'price': '12000',
      'description_ar': List.filled(150, 'وصف طويل للدورة').join(' '),
      'institute': {'id': 7, 'name_ar': 'معهد اليمان'},
    });
    await show(tester, const CourseDetailsView(controllerTag: 'g'), _pixel7, 'course_title');
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    double barTitle() => tester
        .widget<AnimatedOpacity>(
          find.descendant(of: find.byType(SliverAppBar), matching: find.byType(AnimatedOpacity)).first,
        )
        .opacity;

    scroll.jumpTo(500);
    await tester.pump(const Duration(milliseconds: 400));
    expect(barTitle(), 1, reason: 'collapsed: the title is in the bar');

    await tester.tap(find.text('tab_instructor'.tr));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // كان الموضع يُقصّ إلى طول التبويب القصير: شريط فارغ والعنوان نصف ظاهر تحته.
    final bar = tester.getRect(find.byType(TabBar));
    expect(bar.top, lessThan(kToolbarHeight + 60), reason: 'tabs stay right under the bar');
    expect(barTitle(), 1, reason: 'the title stays in the bar');
    expect(tester.getRect(find.text('no_instructor_info'.tr)).top, greaterThan(bar.bottom));

    scroll.jumpTo(0);
    await tester.pump(const Duration(milliseconds: 400));
    expect(barTitle(), 0, reason: 'the title must not stay over the cover');
    expect(scroll.pixels, 0);
    await close(tester);
  });

  testWidgets('teacher page: unknown experience and zero courses are not shown', (tester) async {
    await registerFakes(loggedIn: false, locale: 'ar');
    Get.routing.args = InstructorModel.fromJson({'id': 9, 'name': 'خالد منير', 'experience_years': 0});
    final c = Get.put(InstructorDetailsController(), tag: 't');
    await show(tester, const InstructorDetailsView(controllerTag: 't'), _pixel7, 'teacher');
    c.courses.clear();
    c.totalCourses.value = 0;
    await tester.pump();
    expect(find.text(pluralTr('instructor_courses_count', 0)), findsNothing);
    expect(find.text(pluralTr('instructor_experience', 0)), findsNothing);
    c.totalCourses.value = 3;
    await tester.pump();
    expect(find.text(pluralTr('instructor_courses_count', 3)), findsOneWidget);
    await close(tester);
  });

  group('dates', () {
    setUp(() => Get.locale = const Locale('ar'));
    final now = DateTime(2026, 12, 27);

    test('the year appears only when it is not the current one', () {
      expect(JsonHelpers.formatShortDate('2026-12-30', now: now), '30 كانون الأول');
      expect(JsonHelpers.formatShortDate('2027-04-17', now: now), '17 نيسان 2027');
      expect(JsonHelpers.formatShortDate('2027-04-17', now: DateTime(2027)), '17 نيسان');
      expect(JsonHelpers.formatShortDate(null, now: now), isNull);
    });

    test('ranges write a shared year once', () {
      String? range(String? a, String? b) => JsonHelpers.formatShortDateRange(a, b, now: now);
      expect(range('2026-12-01', '2026-12-30'), '1 كانون الأول – 30 كانون الأول');
      expect(range('2027-04-17', '2027-05-20'), '17 نيسان – 20 أيار 2027');
      expect(range('2026-12-30', '2027-01-20'), '30 كانون الأول 2026 – 20 كانون الثاني 2027');
      expect(range('2027-04-17', null), '17 نيسان 2027');
      expect(range(null, null), isNull);
    });
  });

  testWidgets('Arabic wording', (tester) async {
    await registerFakes(loggedIn: false, locale: 'ar');
    await tester.pumpWidget(auditApp(child: const SizedBox(), locale: 'ar', scale: 1, boundaryKey: GlobalKey()));
    expect('tab_instructors'.tr, 'المدرّسون');
    expect(pluralTr('city_institutes_count', 63), '63 معهداً');
    expect(pluralTr('city_institutes_count', 5), '5 معاهد');
    expect(pluralTr('city_institutes_count', 100), '100 معهد');
    await close(tester);
  });

  group('guest choice', () {
    setUpAll(() async {
      final dir = await Directory.systemTemp.createTemp('guest_mode_test');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => dir.path,
      );
      await GetStorage.init();
    });
    setUp(() async {
      await GetStorage().erase();
      FlutterSecureStorage.setMockInitialValues({});
    });
    tearDown(Get.reset);

    Future<TokenStorage> boot() async {
      Get.reset();
      final storage = Get.put(TokenStorage());
      await storage.init();
      return storage;
    }

    test('first launch opens the login screen; after choosing guest, home', () async {
      final first = await boot();
      expect(AppNavigation.opensHomeAtLaunch, isFalse);
      await first.rememberGuest();
      await boot();
      expect(AppNavigation.opensHomeAtLaunch, isTrue);
    });

    test('signing in cancels it: a lost or ended session shows login again', () async {
      final s = await boot();
      await s.rememberGuest();
      await s.saveSession(token: 'test-token');
      expect(s.browsesAsGuest, isFalse);
      await s.rememberGuest();
      await s.clearSession();
      await boot();
      expect(AppNavigation.opensHomeAtLaunch, isFalse);
    });
  });
}
