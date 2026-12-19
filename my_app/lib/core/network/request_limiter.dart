import 'dart:async';
import 'dart:collection';

import 'package:dio/dio.dart';

/// حدّ أعلى للطلبات الجارية معاً. الاستضافة تقبل 20 اتصالاً جديداً بقاعدة البيانات في الثانية للحساب كله،
/// وكل طلب API يفتح اتصالاً: الرئيسية وحدها كانت تطلق ستة طلبات أو أكثر في اللحظة نفسها، فيكفي جهازان
/// معاً لرفض بعضها بخطأ 500. ما زاد على [maxConcurrent] ينتظر دوره بالترتيب.
class RequestLimiter {
  RequestLimiter(this.maxConcurrent) : assert(maxConcurrent > 0);

  final int maxConcurrent;

  int _active = 0;
  final _waiting = Queue<Completer<void>>();

  int get active => _active;
  int get waiting => _waiting.length;

  Future<void> acquire() {
    if (_active < maxConcurrent) {
      _active++;
      return Future<void>.value();
    }
    final turn = Completer<void>();
    _waiting.add(turn);
    return turn.future;
  }

  /// يسلّم المكان لأول منتظر مباشرة (يبقى [active] كما هو)، أو يحرّره إن لم يكن أحد ينتظر.
  void release() {
    if (_waiting.isNotEmpty) {
      _waiting.removeFirst().complete();
    } else if (_active > 0) {
      _active--;
    }
  }
}

/// يطبّق [RequestLimiter] على كل طلبات Dio: يحجز مكاناً قبل الإرسال ويحرّره عند الرد أو الخطأ، مرة واحدة.
class RequestLimitInterceptor extends Interceptor {
  RequestLimitInterceptor(this.limiter);

  final RequestLimiter limiter;

  static const _slotKey = 'coursy_request_slot';

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    await limiter.acquire();
    final cancelToken = options.cancelToken;
    if (cancelToken != null && cancelToken.isCancelled) {
      // أُلغي وهو ينتظر دوره (تبديل اللغة مثلاً): لا يُرسل، والمكان يذهب للتالي.
      limiter.release();
      handler.reject(DioException.requestCancelled(requestOptions: options, reason: cancelToken.cancelError?.error));
      return;
    }
    options.extra[_slotKey] = true;
    handler.next(options);
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    _free(response.requestOptions);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _free(err.requestOptions);
    handler.next(err);
  }

  void _free(RequestOptions options) {
    if (options.extra.remove(_slotKey) == true) limiter.release();
  }
}
