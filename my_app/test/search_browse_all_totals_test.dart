import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:my_app/core/data/repositories/search_repository.dart';
import 'package:my_app/core/network/api_client.dart';
import 'package:my_app/modules/search/controllers/search_controller.dart';

import 'layout/fakes.dart';
import 'layout/sample_data.dart';

/// البحث يعرض الأعداد الكلية من `totals` (القوائم مقصوصة بـ 12)، و«عرض النتائج» بلا نص ولا فلاتر
/// يسأل الخادم ويعرض كل شيء بدل زر بلا عدد وصفحة فارغة.

typedef _Call = ({String query, SearchScope scope, String? studyType});

/// خادم مثل الحقيقي: 7 دورات و62 معهداً و28 مدرّساً، و«أونلاين» = 26 مدرّساً فقط؛ يرسل 12 عنصراً كحد أقصى.
class _ServerLikeSearch extends SearchRepository {
  _ServerLikeSearch(super.client, super.rating);

  final calls = <_Call>[];
  bool sendTotals = true;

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
    calls.add((query: query, scope: scope, studyType: studyType));
    final online = studyType == 'online';
    bool wants(SearchScope type) => scope == SearchScope.all || scope == type;
    final instructors = List.generate(12, (i) => sampleInstructors()[i % sampleInstructors().length]);
    return SearchResult(
      courses: wants(SearchScope.courses) && !online ? sampleCourses() : const [],
      institutes: wants(SearchScope.institutes) && !online ? sampleInstitutes() : const [],
      instructors: wants(SearchScope.instructors) ? instructors : const [],
      coursesTotal: !sendTotals ? null : (online ? 0 : 7),
      institutesTotal: !sendTotals ? null : (online ? 0 : 62),
      instructorsTotal: !sendTotals ? null : (online ? 26 : 28),
    );
  }
}

Future<(SearchPageController, _ServerLikeSearch)> _setUp() async {
  await registerFakes(loggedIn: true, locale: 'ar');
  Get.delete<SearchRepository>(force: true);
  final repo = Get.put<SearchRepository>(_ServerLikeSearch(Get.find(), Get.find())) as _ServerLikeSearch;
  final controller = Get.put(SearchPageController());
  return (controller, repo);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

class _JsonServer implements HttpClientAdapter {
  _JsonServer(this.body);
  final Object body;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    requests.add(o);
    return ResponseBody.fromBytes(
      utf8.encode(jsonEncode(body)),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUp(() => Get.locale = const Locale('ar'));
  tearDown(Get.reset);

  group('everything on "all" and no text', () {
    testWidgets('the sheet asks the server and shows the full count', (tester) async {
      final (c, repo) = await _setUp();

      c.previewFilters(const SearchFilters());
      await _settle(tester);

      expect(repo.calls.single.query, '');
      expect(repo.calls.single.studyType, isNull);
      expect(c.previewCount.value, 7 + 62 + 28);
    });

    testWidgets('"show results" lists courses, institutes and instructors', (tester) async {
      final (c, repo) = await _setUp();

      c.applyFilters();
      await _settle(tester);

      expect(c.browsingAll.value, isTrue);
      expect(c.hasQuery, isTrue);
      expect(repo.calls, isNotEmpty);
      expect(c.courses, isNotEmpty);
      expect(c.institutes, isNotEmpty);
      expect(c.instructors, isNotEmpty);
      expect(c.countFor(SearchScope.all), 97);
    });

    testWidgets('typing and clearing the field goes back to recent searches', (tester) async {
      final (c, _) = await _setUp();
      c.applyFilters();
      await _settle(tester);

      c.queryController.text = 'PMP';
      await _settle(tester);
      expect(c.browsingAll.value, isFalse);

      c.queryController.text = '';
      await _settle(tester);
      expect(c.hasQuery, isFalse);
      expect(c.scopeCounts, isEmpty);
    });

    testWidgets('moving the cursor alone does not start a search', (tester) async {
      final (c, repo) = await _setUp();
      c.applyFilters();
      await _settle(tester);
      repo.calls.clear();

      c.queryController.selection = const TextSelection.collapsed(offset: 0);
      await _settle(tester);

      expect(repo.calls, isEmpty);
      expect(c.browsingAll.value, isTrue);
    });
  });

  group('server totals beyond the 12 items received', () {
    testWidgets('"online" counts 26, not the 12 instructors in the list', (tester) async {
      final (c, _) = await _setUp();

      c.previewFilters(const SearchFilters(studyType: 'online'));
      await _settle(tester);
      expect(c.previewCount.value, 26);

      c.applyFilters(studyType: 'online');
      await _settle(tester);
      expect(c.instructors.length, 12);
      expect(c.totalInstructors.value, 26);
      expect(c.countFor(SearchScope.instructors), 26);
      expect(c.countFor(SearchScope.all), 26);
    });

    testWidgets('without totals the count falls back to the items received', (tester) async {
      final (c, repo) = await _setUp();
      repo.sendTotals = false;

      c.applyFilters(studyType: 'online');
      await _settle(tester);

      expect(c.countFor(SearchScope.instructors), 12);
    });

    test('a total smaller than the list never hides received items', () {
      final result = SearchResult(instructors: sampleInstructors(), instructorsTotal: 0);
      expect(result.totalInstructors, sampleInstructors().length);
    });

    test('the repository reads `totals` from the response', () async {
      await registerFakes(loggedIn: true, locale: 'ar');
      final client = Get.find<ApiClient>();
      client.dio.httpClientAdapter = _JsonServer({
        'courses': [],
        'institutes': [],
        'instructors': [],
        'totals': {'courses': 7, 'institutes': '62', 'instructors': 28},
      });
      final repo = SearchRepository(client, Get.find());

      final result = await repo.search(query: '');

      expect(result.totalCourses, 7);
      expect(result.totalInstitutes, 62);
      expect(result.totalInstructors, 28);
    });
  });
}
