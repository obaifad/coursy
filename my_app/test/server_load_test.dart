import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/data/repositories/enrollment_repository.dart';
import 'package:my_app/core/data/repositories/search_repository.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/core/network/api_client.dart';
import 'package:my_app/core/network/api_exception.dart';
import 'package:my_app/core/services/app_lifecycle_sync.dart';
import 'package:my_app/core/services/enrollment_watch_scheduler.dart';
import 'package:my_app/modules/courses/controllers/course_details_controller.dart';
import 'package:my_app/modules/search/controllers/search_controller.dart';

import 'layout/fakes.dart';
import 'layout/sample_data.dart';

/// يعدّ طلبات «كل الحجوزات» على الشبكة؛ [gate] يبقي الطلب معلّقاً.
class _CountingEnrollments extends EnrollmentRepository {
  _CountingEnrollments(super.client);

  int calls = 0;
  Completer<void>? gate;

  @override
  Future<List<EnrollmentModel>> fetchEnrollments() async {
    calls++;
    await gate?.future;
    return sampleEnrollments();
  }
}

/// يحتفظ برمز الإلغاء لكل طلب بحث، ويبقيه معلّقاً حتى يُلغى أو يُفتح [gate].
class _HangingSearch extends SearchRepository {
  _HangingSearch(super.client, super.rating);

  final tokens = <CancelToken?>[];
  final gate = Completer<void>();

  @override
  Future<SearchResult> search({
    required String query,
    SearchScope scope = SearchScope.all,
    int limit = 12,
    int? categoryId,
    int? cityId,
    String? level,
    String? studyType,
    int? instituteId,
    bool? featured,
    bool? verified,
    int? page,
    CancelToken? cancelToken,
  }) async {
    tokens.add(cancelToken);
    await Future.any([gate.future, if (cancelToken != null) cancelToken.whenCancel]);
    if (cancelToken?.isCancelled ?? false) throw ApiCancelledException();
    return SearchResult(courses: sampleCourses());
  }
}

Future<_CountingEnrollments> _enrollments() async {
  await registerFakes(loggedIn: true, locale: 'ar');
  final repo = _CountingEnrollments(Get.find<ApiClient>());
  Get.delete<EnrollmentRepository>(force: true);
  Get.put<EnrollmentRepository>(repo);
  return repo;
}

void main() {
  tearDown(Get.reset);

  group('shared enrollments', () {
    testWidgets('callers during one fetch share it (launch: My courses + sync)', (tester) async {
      final repo = await _enrollments();
      repo.gate = Completer<void>();

      final a = repo.fetchEnrollmentsShared();
      final b = repo.fetchEnrollmentsShared();
      final c = repo.fetchEnrollmentsShared(maxAge: const Duration(minutes: 1));
      expect(repo.calls, 1);

      repo.gate!.complete();
      expect((await a).length, sampleEnrollments().length);
      await b;
      await c;
      expect(repo.calls, 1);
    });

    testWidgets('a recent list serves the course page; maxAge zero always refetches', (tester) async {
      final repo = await _enrollments();
      await repo.fetchEnrollmentsShared();
      expect(repo.calls, 1);

      await repo.fetchEnrollmentsShared(maxAge: CourseDetailsController.enrollmentMaxAge);
      expect(repo.calls, 1, reason: 'opening a course reuses the fresh list');

      await repo.fetchEnrollmentsShared();
      expect(repo.calls, 2, reason: 'poll / My courses still ask the server');
    });

    testWidgets('booking, cancelling or paying drops the saved list and a fetch started before it', (tester) async {
      final repo = await _enrollments();
      await repo.fetchEnrollmentsShared();

      repo.gate = Completer<void>();
      final stale = repo.fetchEnrollmentsShared();
      repo.invalidateShared();
      repo.gate!.complete();
      await stale;

      await repo.fetchEnrollmentsShared(maxAge: const Duration(minutes: 1));
      expect(repo.calls, 3, reason: 'nothing from before the change is reused');
    });
  });

  group('search', () {
    testWidgets('a newer search cancels the previous request on the network', (tester) async {
      await registerFakes(loggedIn: true, locale: 'ar');
      await tester.pumpWidget(const GetMaterialApp(home: Scaffold(body: SizedBox())));
      Get.delete<SearchRepository>(force: true);
      final repo = Get.put<SearchRepository>(_HangingSearch(Get.find(), Get.find())) as _HangingSearch;
      final c = Get.put(SearchPageController());
      await tester.pump();
      repo.tokens.clear();

      c.queryController.text = 'ريا';
      await tester.pump(const Duration(milliseconds: 400));
      expect(repo.tokens, isNotEmpty);
      final first = List.of(repo.tokens);
      expect(first.every((t) => t != null && !t.isCancelled), isTrue);

      c.queryController.text = 'رياضيات';
      await tester.pump(const Duration(milliseconds: 400));
      expect(first.every((t) => t!.isCancelled), isTrue);
      expect(repo.tokens.last!.isCancelled, isFalse);

      repo.gate.complete();
      await tester.pump();
      expect(c.courses, isNotEmpty);
      Get.delete<SearchPageController>(force: true);
      await tester.pump();
    });
  });

  test('polling is a fallback to FCM, not a heartbeat', () {
    expect(AppLifecycleSync.pollInterval, const Duration(minutes: 10));
    expect(EnrollmentWatchScheduler.periodicFrequency, const Duration(hours: 1));
  });
}
