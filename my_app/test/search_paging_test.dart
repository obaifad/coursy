import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:my_app/core/data/repositories/search_repository.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/core/network/api_client.dart';
import 'package:my_app/modules/search/controllers/search_controller.dart';

import 'layout/fakes.dart';

/// تحميل المزيد في تبويب نوع واحد: الخادم يقسم 62 معهداً على صفحات (`page`) ويرسل `has_more`.

InstituteModel _institute(int id) =>
    InstituteModel.fromJson({'id': id, 'name_ar': 'معهد $id', 'name_en': 'Institute $id'});

class _PagedSearch extends SearchRepository {
  _PagedSearch(super.client, super.rating);

  final pages = <int?>[];
  final scopes = <SearchScope>[];

  /// معهد جديد يُعتمد أثناء التمرير: كل شيء ينزاح مكاناً فيتكرر عنصر بين صفحتين.
  bool shiftAfterFirstPage = false;
  Completer<void>? gate;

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
    pages.add(page);
    scopes.add(scope);
    if (gate != null) await gate!.future;
    final all = List.generate(62, (i) => _institute(62 - i));
    final shift = shiftAfterFirstPage && (page ?? 1) > 1 ? 1 : 0;
    final start = ((page ?? 1) - 1) * limit - shift;
    final slice = all.skip(start < 0 ? 0 : start).take(limit).toList();
    final more = page == null ? null : start + limit < all.length;
    final wantsInstitutes = scope == SearchScope.all || scope == SearchScope.institutes;
    return SearchResult(
      institutes: wantsInstitutes ? slice : const [],
      coursesTotal: 7,
      institutesTotal: 62,
      instructorsTotal: 28,
      institutesHasMore: wantsInstitutes ? more : null,
    );
  }
}

Future<(SearchPageController, _PagedSearch)> _setUp() async {
  await registerFakes(loggedIn: true, locale: 'ar');
  Get.delete<SearchRepository>(force: true);
  final repo = Get.put<SearchRepository>(_PagedSearch(Get.find(), Get.find())) as _PagedSearch;
  return (Get.put(SearchPageController()), repo);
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

  test('institutes tab loads every page once, then stops', () async {
    final (c, repo) = await _setUp();
    c.selectedScope.value = SearchScope.institutes;
    c.queryText.value = 'معهد';
    c.queryController.text = 'معهد';
    await c.runSearch(saveRecent: false);
    expect(c.institutes.length, 12);
    expect(c.hasMore.value, isTrue);
    // page=1 من أول طلب في التبويب كي يرسل الخادم has_more (طلب أعداد «الكل» الموازي بلا page).
    expect(repo.pages[repo.scopes.indexOf(SearchScope.institutes)], 1);

    while (c.hasMore.value) {
      await c.loadMore();
    }
    expect(c.institutes.length, 62);
    expect(c.institutes.map((i) => i.id).toSet().length, 62);
    expect(repo.pages.where((p) => p != null && p > 1), [2, 3, 4, 5, 6]);

    final calls = repo.pages.length;
    await c.loadMore(); // لا مزيد: لا طلب
    expect(repo.pages.length, calls);
  });

  test('a shifted list does not show an item twice', () async {
    final (c, repo) = await _setUp();
    repo.shiftAfterFirstPage = true;
    c.selectedScope.value = SearchScope.institutes;
    c.queryController.text = 'x';
    await c.runSearch(saveRecent: false);
    await c.loadMore();
    final ids = c.institutes.map((i) => i.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('"All" stays a preview: no page, no load more', () async {
    final (c, repo) = await _setUp();
    c.queryController.text = 'x';
    await c.runSearch(saveRecent: false);
    expect(repo.pages.first, isNull);
    expect(c.hasMore.value, isFalse);
    final calls = repo.pages.length;
    await c.loadMore();
    expect(repo.pages.length, calls);
  });

  test('one page at a time, and a new search drops a late page', () async {
    final (c, repo) = await _setUp();
    c.selectedScope.value = SearchScope.institutes;
    c.queryController.text = 'x';
    await c.runSearch(saveRecent: false);

    repo.gate = Completer<void>();
    final first = c.loadMore();
    final calls = repo.pages.length;
    unawaited(c.loadMore()); // ما زالت الصفحة الأولى جارية: لا طلب ثانٍ
    expect(repo.pages.length, calls);

    // بحث جديد قبل وصول الصفحة: لا تُضاف للنتائج الجديدة.
    final newSearch = c.runSearch(saveRecent: false);
    repo.gate!.complete();
    repo.gate = null;
    await first;
    await newSearch;
    expect(c.institutes.length, 12);
    expect(c.isLoadingMore.value, isFalse);
  });

  test('the repository sends `page` and reads `meta.has_more`', () async {
    await registerFakes(loggedIn: true, locale: 'ar');
    final client = Get.find<ApiClient>();
    final server = _JsonServer({
      'institutes': [],
      'totals': {'courses': 7, 'institutes': 62, 'instructors': 28},
      'meta': {
        'institutes': {'current_page': 2, 'per_page': 20, 'has_more': true},
      },
    });
    client.dio.httpClientAdapter = server;
    final repo = SearchRepository(client, Get.find());

    final result = await repo.search(query: '', scope: SearchScope.institutes, page: 2);
    expect(server.requests.single.queryParameters['page'], 2);
    expect(result.institutesHasMore, isTrue);
    expect(result.coursesHasMore, isNull);

    await repo.search(query: '');
    expect(server.requests.last.queryParameters.containsKey('page'), isFalse);
  });
}
