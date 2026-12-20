import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/core/network/api_client.dart';
import 'package:my_app/core/network/request_limiter.dart';
import 'package:my_app/core/services/course_rating_service.dart';
import 'package:my_app/core/storage/token_storage.dart';
import 'package:my_app/modules/home/controllers/home_controller.dart';

import 'layout/fakes.dart';

/// الاستضافة ترفض ما زاد على 20 اتصالاً جديداً بقاعدة البيانات في الثانية (كل طلب API اتصال)، فرُفضت
/// طلبات من الرئيسية بخطأ 500 أثناء مراجعة Google Play: التطبيق كان يطلق طلبات كثيرة في اللحظة نفسها.

/// خادم وهمي يعدّ الطلبات الجارية معاً ولا يرد حتى يُسمح له.
class _SlowServer implements HttpClientAdapter {
  int inFlight = 0;
  int peak = 0;
  int served = 0;
  final _release = <Completer<void>>[];

  void releaseAll() {
    for (final c in _release) {
      if (!c.isCompleted) c.complete();
    }
  }

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    inFlight++;
    if (inFlight > peak) peak = inFlight;
    final gate = Completer<void>();
    _release.add(gate);
    await gate.future;
    inFlight--;
    served++;
    return ResponseBody.fromString(jsonEncode({'data': []}), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 20));

/// ينتظر حتى يتحقق الشرط (حتى ثانيتين): 20 ms ثابتة لا تكفي حين تعمل الاختبارات كلها معاً على جهاز مشغول.
Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await _settle();
  }
}

void main() {
  group('RequestLimiter', () {
    test('never lets more than the limit run, and serves the rest in order', () async {
      final limiter = RequestLimiter(2);
      final order = <int>[];
      final running = <int, Completer<void>>{};

      Future<void> job(int id) async {
        await limiter.acquire();
        order.add(id);
        final done = Completer<void>();
        running[id] = done;
        await done.future;
        limiter.release();
      }

      final all = [for (var i = 0; i < 5; i++) job(i)];
      await _settle();
      expect(order, [0, 1]);
      expect(limiter.active, 2);
      expect(limiter.waiting, 3);

      running[0]!.complete();
      await _settle();
      expect(order, [0, 1, 2]);
      expect(limiter.active, 2);

      for (final id in [1, 2, 3, 4]) {
        await _settle();
        running[id]?.complete();
      }
      await Future.wait(all);
      expect(order, [0, 1, 2, 3, 4]);
      expect(limiter.active, 0);
      expect(limiter.waiting, 0);
    });
  });

  group('ApiClient', () {
    late ApiClient client;
    late _SlowServer server;

    setUp(() {
      client = ApiClient(TokenStorage())..onInit();
      server = _SlowServer();
      client.dio.httpClientAdapter = server;
    });
    tearDown(Get.reset);

    test('ten requests at once reach the server at most four at a time', () async {
      final calls = [for (var i = 0; i < 10; i++) client.get('/courses', query: {'page': i + 2})];
      await _until(() => server.inFlight >= ApiClient.maxConcurrentRequests);
      await _settle();
      expect(server.inFlight, ApiClient.maxConcurrentRequests);

      while (server.served < 10) {
        server.releaseAll();
        await _settle();
      }
      await Future.wait(calls);
      expect(server.peak, ApiClient.maxConcurrentRequests);
      expect(client.limiter.active, 0);
    });

    test('a request cancelled while waiting is never sent and frees its turn', () async {
      final busy = [for (var i = 0; i < 4; i++) client.get('/courses', query: {'page': i + 2})];
      final token = CancelToken();
      final queued = client.get('/institutes', query: {'page': 2}, cancelToken: token);
      await _settle();
      expect(client.limiter.waiting, 1);

      token.cancel('language changed');
      await expectLater(queued, throwsA(isA<DioException>().having((e) => e.type, 'type', DioExceptionType.cancel)));

      server.releaseAll();
      await Future.wait(busy);
      await _settle();
      expect(server.served, 4);
      expect(client.limiter.active, 0);
      expect(client.limiter.waiting, 0);
    });

    test('server errors free the slot too', () async {
      client.dio.httpClientAdapter = _FailingServer();
      for (var i = 0; i < 6; i++) {
        await expectLater(client.get('/courses', query: {'page': i + 2}), throwsA(isA<DioException>()));
      }
      expect(client.limiter.active, 0);
    });
  });

  group('CourseRatingService', () {
    Map<String, dynamic> serverCourse({Map<String, dynamic> changes = const {}}) => {
      'id': 8,
      'title_ar': 'جلسة الخميس',
      'institute_id': 62,
      'category_id': 1,
      'average_rating': '0.00',
      'reviews_count': 0,
      'institute': {
        'id': 62,
        'name_ar': 'معهد النهضة',
        'name_en': 'Al Nahda',
        'city': {'id': 1, 'name_ar': 'دمشق', 'name_en': 'Damascus'},
      },
      'category': {'id': 1, 'name_ar': 'الرياضيات', 'name_en': 'Mathematics'},
      ...changes,
    };

    test('courses as the server sends them today need nothing from the cache', () {
      expect(CourseRatingService.isComplete(CourseModel.fromJson(serverCourse())), isTrue);
    });

    test('missing rating count, institute, city or category still uses the cache', () {
      expect(CourseRatingService.isComplete(CourseModel.fromJson(serverCourse(changes: {'reviews_count': null}))), isFalse);
      expect(CourseRatingService.isComplete(CourseModel.fromJson(serverCourse(changes: {'institute': null}))), isFalse);
      expect(
        CourseRatingService.isComplete(
          CourseModel.fromJson(serverCourse(changes: {'institute': {'id': 62, 'name_ar': 'معهد النهضة'}})),
        ),
        isFalse,
      );
      expect(CourseRatingService.isComplete(CourseModel.fromJson(serverCourse(changes: {'category': null}))), isFalse);
    });

    test('complete courses are returned without a single request', () async {
      final client = ApiClient(TokenStorage())..onInit();
      final server = _SlowServer();
      client.dio.httpClientAdapter = server;
      final service = CourseRatingService(client);
      final courses = [CourseModel.fromJson(serverCourse())];

      final result = await service.enrich(courses);

      expect(identical(result, courses), isTrue);
      expect(server.inFlight + server.served, 0);
      Get.reset();
    });
  });

  group('home refresh', () {
    tearDown(() {
      FakeApi.reset();
      Get.reset();
    });

    test('institutes come from /homepage: /institutes is not requested again', () async {
      final tokens = await registerFakes(loggedIn: false, locale: 'ar');
      final home = Get.put(HomeController(tokens));
      await home.loadHome();
      FakeApi.calls.clear();

      await home.loadHome(forceRefresh: true);

      expect(FakeApi.count('fetchHomepage'), 1);
      expect(FakeApi.count('fetchInstitutes'), 0);
      expect(home.institutes, isNotEmpty);
    });

    test('without /homepage the institutes list is still fetched', () async {
      final tokens = await registerFakes(loggedIn: false, locale: 'ar');
      FakeApi.failing.add('fetchHomepage');
      final home = Get.put(HomeController(tokens));
      await home.loadHome(forceRefresh: true);

      expect(FakeApi.count('fetchInstitutes'), greaterThan(0));
      expect(home.institutes, isNotEmpty);
    });
  });
}

class _FailingServer implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString('{"message":"boom"}', 500, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}
