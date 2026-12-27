import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/data/repositories/course_repository.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/core/network/api_client.dart';
import 'package:my_app/core/services/course_rating_service.dart';
import 'package:my_app/modules/home/controllers/home_controller.dart';

import 'layout/fakes.dart';
import 'layout/sample_data.dart';

/// الخادم يختار المقترحات حسب مرحلة الطالب: قائمة فارغة تُخفي القسم، ولا تُملأ بدورات مراحل أخرى.
class _Courses extends CourseRepository {
  _Courses(super.client, super.rating);

  List<CourseModel> suggested = [];
  bool failing = false;

  @override
  Future<List<CourseModel>> fetchCourses({Map<String, dynamic>? query}) async => sampleCourses();

  @override
  Future<List<CourseModel>> fetchSuggestedCourses({int limit = 10}) async =>
      failing ? throw Exception('offline') : suggested;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(Get.reset);

  Future<(HomeController, _Courses)> open({required bool loggedIn}) async {
    final tokens = await registerFakes(loggedIn: loggedIn, locale: 'ar');
    final repo =
        replaceFake<CourseRepository>(_Courses(Get.find<ApiClient>(), Get.find<CourseRatingService>())) as _Courses;
    return (Get.put(HomeController(tokens)), repo);
  }

  test('student: only what the server suggests, however few', () async {
    final (home, repo) = await open(loggedIn: true);
    repo.suggested = [sampleCourses().first];
    await home.loadHome(forceRefresh: true);
    expect(home.courses.length, greaterThan(1));
    expect(home.suggestedCourses, hasLength(1));

    repo.failing = true;
    await home.loadHome(forceRefresh: true);
    expect(home.suggestedCourses, hasLength(1), reason: 'a failed refresh keeps the last suggestions');

    repo
      ..failing = false
      ..suggested = [];
    await home.loadHome(forceRefresh: true);
    expect(home.suggestedCourses, isEmpty);
  });

  test('student: a failed first load leaves the section hidden, not filled with guest courses', () async {
    final (home, repo) = await open(loggedIn: true);
    home.suggestedCourses.assignAll(sampleCourses());
    repo.failing = true;
    await home.loadHome(forceRefresh: true);
    expect(home.courses, isNotEmpty);
    expect(home.suggestedCourses, isEmpty);
  });

  test('guest: still sees courses to start from', () async {
    final (home, _) = await open(loggedIn: false);
    await home.loadHome(forceRefresh: true);
    expect(home.suggestedCourses, isNotEmpty);
  });
}
