import 'package:dio/dio.dart' show CancelToken;
import 'package:get/get.dart';

import '../../models/app_models.dart';
import '../../models/paginated_result.dart';
import '../../network/api_client.dart';
import '../../network/api_endpoints.dart';
import '../../network/api_exception.dart';
import '../../network/json_parser.dart';

class InstituteRepository extends GetxService {
  InstituteRepository(this._client);

  final ApiClient _client;

  /// الصفحة كما حُفظت على القرص بعد آخر جلب ناجح، أو null.
  PaginatedResult<InstituteModel>? cachedInstitutesPage({int page = 1, int perPage = 15, Map<String, dynamic>? query}) {
    return _client.cached(
      ApiEndpoints.institutes,
      query: <String, dynamic>{...?query, 'page': page, 'per_page': perPage},
      mapper: (data) => PaginatedResult<InstituteModel>.fromBody(data, InstituteModel.fromJson),
    );
  }

  Future<PaginatedResult<InstituteModel>> fetchInstitutesPage({
    int page = 1,
    int perPage = 15,
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    final mergedQuery = <String, dynamic>{...?query, 'page': page, 'per_page': perPage};
    return _client.handle(
      () => _client.get(ApiEndpoints.institutes, query: mergedQuery, cancelToken: cancelToken),
      (data) => PaginatedResult<InstituteModel>.fromBody(data, InstituteModel.fromJson),
    );
  }

  Future<List<InstituteModel>> fetchInstitutes({Map<String, dynamic>? query}) async {
    return _client.handle(
      () => _client.get(ApiEndpoints.institutes, query: query),
      (data) => extractListMap(data).map(InstituteModel.fromJson).toList(),
    );
  }

  Future<InstituteModel> fetchInstituteById(int id) async {
    return _client.handle(() => _client.get(ApiEndpoints.resourceById(ApiEndpoints.institutes, id)), (data) {
      final map = extractObjectMap(data);
      if (map == null) {
        throw ApiException('error_invalid_data'.tr);
      }
      return InstituteModel.fromJson(map);
    });
  }
}
