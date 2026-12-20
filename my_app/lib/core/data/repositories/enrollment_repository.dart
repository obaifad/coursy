import 'package:get/get.dart';

import '../../config/app_debug_log.dart';
import '../../models/app_models.dart';
import '../../models/paginated_result.dart';
import '../../network/api_client.dart';
import '../../network/api_endpoints.dart';
import '../../network/api_exception.dart';
import '../../network/json_parser.dart';
import '../../network/paginated_fetch.dart';

class EnrollmentRepository extends GetxService {
  EnrollmentRepository(this._client);

  final ApiClient _client;

  void _log(String action, dynamic body) {
    AppDebugLog.repo('Enroll', '$action ${body.toString()}');
  }

  EnrollmentModel _parseEnrollment(dynamic body) {
    final normalized = normalizeApiBody(body);
    _log('RESPONSE', normalized);
    final map = extractObjectMap(normalized);
    if (map != null) return EnrollmentModel.fromJson(map);
    if (normalized is Map<String, dynamic>) return EnrollmentModel.fromJson(normalized);
    throw ApiException('error_invalid_server_response'.tr);
  }

  Future<PaginatedResult<EnrollmentModel>> fetchEnrollmentsPage({int page = 1, int perPage = 15}) async {
    return _client.handle(
      () => _client.get(ApiEndpoints.studentEnrollments, query: {'page': page, 'per_page': perPage}),
      (data) => PaginatedResult<EnrollmentModel>.fromBody(data, EnrollmentModel.fromJson),
    );
  }

  /// كل تسجيلات الطالب عبر كل الصفحات (يُستخدم لمعرفة «هل حجزت هذه الدورة؟» ولمتابعة الحالات).
  /// حجوزات الطالب كما حُفظت على القرص (الصفحة الأولى: 50 حجزاً)، أو null.
  List<EnrollmentModel>? cachedEnrollments() =>
      cachedFirstPage(_client, ApiEndpoints.studentEnrollments, EnrollmentModel.fromJson);

  Future<List<EnrollmentModel>> fetchEnrollments() {
    return fetchAllPages(_client, ApiEndpoints.studentEnrollments, EnrollmentModel.fromJson, strict: false);
  }

  Future<List<EnrollmentModel>>? _sharedInFlight;
  List<EnrollmentModel>? _lastShared;
  DateTime? _lastSharedAt;
  int _sharedGeneration = 0;

  /// [fetchEnrollments] مشتركاً: من يطلب أثناء جلب جارٍ ينتظر نفس الجلب (عند فتح التطبيق كانت «دوراتي»
  /// والمزامنة تجلبان كل الصفحات معاً). مع [maxAge] تُعاد آخر قائمة إن كانت أحدث منه — صفحة الدورة كانت
  /// تنزّل كل حجوزات الطالب عند كل فتح لتعرف حجزاً واحداً.
  Future<List<EnrollmentModel>> fetchEnrollmentsShared({Duration maxAge = Duration.zero}) {
    final last = _lastShared;
    final at = _lastSharedAt;
    if (maxAge > Duration.zero && last != null && at != null && DateTime.now().difference(at) < maxAge) {
      return Future<List<EnrollmentModel>>.value(last);
    }
    final running = _sharedInFlight;
    if (running != null) return running;
    final generation = _sharedGeneration;
    final future = fetchEnrollments().then((list) {
      if (generation == _sharedGeneration) {
        _lastShared = list;
        _lastSharedAt = DateTime.now();
      }
      return list;
    });
    _sharedInFlight = future;
    future.whenComplete(() {
      if (identical(_sharedInFlight, future)) _sharedInFlight = null;
    }).ignore();
    return future;
  }

  /// بعد حجز/إلغاء/دفع أو خروج: لا تُعاد القائمة المحفوظة، ولا يُحفظ رد جلب بدأ قبل التغيير.
  void invalidateShared() {
    _sharedGeneration++;
    _sharedInFlight = null;
    _lastShared = null;
    _lastSharedAt = null;
  }

  /// الخادم يأخذ الطالب من التوكن ويحدد حالة التسجيل والدفع بنفسه — لا يُرسل شيء في الجسم.
  /// 201 لتسجيل جديد، و200 إن كان الطالب مسجلاً من قبل.
  Future<EnrollmentModel> enrollInCourse(int courseId) {
    invalidateShared();
    return _client.handle(
      () => _client.post(ApiEndpoints.enrollByCourse(courseId), data: const <String, dynamic>{}),
      _parseEnrollment,
    ).whenComplete(invalidateShared);
  }

  Future<EnrollmentModel> cancelEnrollment(int enrollmentId) async {
    invalidateShared();
    return _client.handle(
      () => _client.post(ApiEndpoints.studentCancelEnrollment(enrollmentId), data: const <String, dynamic>{}),
      _parseEnrollment,
    ).whenComplete(invalidateShared);
  }
}
