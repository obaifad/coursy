import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:my_app/core/network/api_client.dart';

import 'layout/fakes.dart';

/// خادم لا يردّ حتى نسمح له، ويحترم الإلغاء مثل المحوّل الحقيقي.
class _SlowServer implements HttpClientAdapter {
  Completer<void> gate = Completer<void>();

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancelFuture) async {
    await Future.any([gate.future, ?cancelFuture]);
    return ResponseBody.fromString(
      '{"data": []}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// كل طلب أُلغي يجب أن يعيد مكانه في الحدّ (4 معاً): أماكن ضائعة = كل الشاشات تحمّل إلى الأبد.
void main() {
  late ApiClient api;
  late _SlowServer server;

  setUp(() async {
    await registerFakes(loggedIn: false, locale: 'ar');
    api = Get.find<ApiClient>();
    server = _SlowServer();
    api.dio.httpClientAdapter = server;
  });
  tearDown(Get.reset);

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));
  Future<Object?> get(String path, [CancelToken? token]) =>
      api.get(path, cancelToken: token).then<Object?>((r) => r.statusCode, onError: (Object e) => e);

  test('switching the language cancels the running requests and frees their places', () async {
    final running = [for (var i = 0; i < 6; i++) get('/a$i')];
    await settle();
    expect(api.limiter.active, 4);
    api.cancelInFlightReads('locale_changed');
    await Future.wait(running);
    await settle();
    expect(api.limiter.waiting, 0);
    expect(api.limiter.active, 0);

    server.gate.complete();
    expect(await get('/after').timeout(const Duration(seconds: 2)), 200);
  });

  test('one token shared by two requests (list + next page): both places come back', () async {
    final token = CancelToken();
    final running = [get('/list', token), get('/more', token)];
    await settle();
    expect(api.limiter.active, 2);
    token.cancel('superseded');
    await Future.wait(running);
    await settle();
    expect(api.limiter.active, 0);
  });

  test('fast filter changes: each new request cancels the one before, nothing leaks', () async {
    for (var i = 0; i < 12; i++) {
      final token = CancelToken();
      final pending = get('/courses', token);
      if (i.isEven) await settle();
      token.cancel('superseded');
      await pending;
    }
    await settle();
    expect(api.limiter.active, 0);
    expect(api.limiter.waiting, 0);
  });
}
