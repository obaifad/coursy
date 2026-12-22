import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:my_app/core/network/api_endpoints.dart';
import 'package:my_app/core/storage/api_disk_cache.dart';
import 'package:my_app/modules/courses/controllers/courses_controller.dart';
import 'package:my_app/modules/courses/views/courses_views.dart';
import 'package:my_app/modules/institutes/controllers/institutes_controller.dart';
import 'package:my_app/modules/root/controllers/root_controller.dart';
import 'package:my_app/modules/search/controllers/search_controller.dart';
import 'package:my_app/widgets/filter_chips.dart';

import '../layout/fakes.dart';

/// شريط التصنيفات (الدورات) والمدن (المعاهد) وفلاتر البحث كانت تُطلب مرة واحدة: فشل واحد يخفيها حتى إعادة
/// فتح التطبيق، والسحب للتحديث لا يعيدها.
void main() {
  late Directory dir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    dir = await Directory.systemTemp.createTemp('filter_rows_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dir.path,
    );
    await GetStorage.init();
    await ApiDiskCache.init();
  });

  tearDown(() {
    FakeApi.reset();
    Get.reset();
  });

  Future<void> settle(WidgetTester tester) => tester.pump(const Duration(seconds: 1));

  group('courses', () {
    testWidgets('failed first load: coming back to the tab brings the categories', (tester) async {
      await registerFakes(loggedIn: false, locale: 'ar');
      FakeApi.failing.add('fetchCategories');
      final c = Get.put(CoursesController());
      final root = Get.put(RootController());
      await settle(tester);
      expect(c.courses, isNotEmpty);
      expect(c.categories, isEmpty);

      FakeApi.failing.clear();
      root.changeTab(0);
      await settle(tester);
      expect(c.categories, isNotEmpty);

      final calls = FakeApi.count('fetchCategories');
      root.changeTab(2);
      root.changeTab(0);
      await settle(tester);
      expect(FakeApi.count('fetchCategories'), calls, reason: 'nothing to fetch when they are shown');
    });

    testWidgets('failed refresh keeps the categories', (tester) async {
      await registerFakes(loggedIn: false, locale: 'ar');
      final c = Get.put(CoursesController());
      await settle(tester);
      final before = c.categories.map((e) => e.id).toList();
      expect(before, isNotEmpty);

      FakeApi.failing.add('*');
      await c.reloadLocalizedData();
      expect(c.categories.map((e) => e.id).toList(), before);
    });

    testWidgets('pull to refresh brings the filter row back', (tester) async {
      await registerFakes(loggedIn: false, locale: 'ar');
      FakeApi.failing.add('fetchCategories');
      Get.put(CoursesController());
      await tester.pumpWidget(GetMaterialApp(home: Scaffold(body: CoursesView())));
      await settle(tester);
      expect(find.byType(CourseSortButton), findsOneWidget);
      expect(find.byType(HorizontalCategoryFilters), findsNothing);

      FakeApi.failing.clear();
      final indicator = tester.widget<RefreshIndicator>(find.byType(RefreshIndicator));
      await indicator.onRefresh();
      await settle(tester);
      expect(find.byType(HorizontalCategoryFilters), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  });

  group('institutes', () {
    testWidgets('failed first load: the tab or a pull brings the cities, a failure keeps them', (tester) async {
      await registerFakes(loggedIn: false, locale: 'ar');
      FakeApi.failing.add('fetchCities');
      final c = Get.put(InstitutesController());
      final root = Get.put(RootController());
      await settle(tester);
      expect(c.institutes, isNotEmpty);
      expect(c.cities, isEmpty);

      FakeApi.failing.clear();
      root.changeTab(1);
      await settle(tester);
      expect(c.cities, isNotEmpty);

      FakeApi.failing.add('*');
      await c.refreshAll();
      expect(c.cities, isNotEmpty);

      FakeApi.failing.clear();
      c.cities.clear();
      await c.refreshAll();
      expect(c.cities, isNotEmpty);
    });
  });

  testWidgets('search: opening the filters asks again for what did not arrive', (tester) async {
    await registerFakes(loggedIn: false, locale: 'ar');
    FakeApi.failing.add('*');
    final c = Get.put(SearchPageController());
    await settle(tester);
    await settle(tester);
    await c.ensureFilters();
    expect(c.categories, isEmpty);

    FakeApi.failing.clear();
    await c.ensureFilters();
    expect(c.categories, isNotEmpty);
    expect(c.cities, isNotEmpty);

    final calls = FakeApi.count('fetchCategories');
    await c.ensureFilters();
    expect(FakeApi.count('fetchCategories'), calls);
  });

  testWidgets('saved categories show at once, before any response and with no network', (tester) async {
    await registerFakes(loggedIn: false, locale: 'ar');
    final cache = Get.put(ApiDiskCache());
    await tester.runAsync(
      () => cache.write(
        ApiDiskCache.keyFor(ApiEndpoints.categories, {'page': 1, 'per_page': 50}, lang: 'ar', audience: 'guest'),
        {
          'data': [
            {'id': 41, 'name_ar': 'شهادة ثانوية', 'name_en': 'High school diploma'},
          ],
          'total': 1,
          'current_page': 1,
          'last_page': 1,
        },
      ),
    );
    FakeApi.failing.add('*');
    final courses = Get.put(CoursesController());
    final search = Get.put(SearchPageController());
    expect(courses.categories.map((e) => e.id), [41]);
    expect(search.categories.map((e) => e.id), [41]);
    await settle(tester);
    expect(courses.categories.map((e) => e.id), [41]);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  });
}
