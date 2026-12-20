import 'dart:async';

import 'package:get/get.dart';
import 'package:my_app/core/data/repositories/favorites_repository.dart';
import 'package:my_app/core/models/favorite_model.dart';
import 'package:my_app/core/network/api_client.dart';
import 'package:my_app/core/network/api_exception.dart';
import 'package:my_app/core/services/favorites_service.dart';
import 'package:my_app/core/services/student_id_resolver.dart';

import 'layout/fakes.dart';

/// مستودع مفضلة يتحكّم به الاختبار: قائمة الخادم، تعليق كل نوع طلب على حدة، والفشل.
class ScriptedFavorites extends FavoritesRepository {
  ScriptedFavorites(super.client, super.resolver);

  /// ما يرجعه `GET /student/favorites` (يُقرأ عند وصول الرد، لا عند بدئه).
  List<Map<String, dynamic>> serverList = [];

  int fetches = 0;
  int adds = 0;
  int removes = 0;

  Completer<void>? fetchGate;
  Completer<void>? mutationGate;
  bool failMutations = false;

  /// ما وصل إلى «الخادم» بالترتيب: `+7` إضافة و`-7` إزالة.
  final log = <String>[];

  @override
  Future<List<FavoriteModel>> fetchMine() async {
    fetches++;
    final snapshot = [...serverList];
    await fetchGate?.future;
    return snapshot.map(FavoriteModel.fromJson).toList();
  }

  @override
  Future<Map<String, dynamic>> addFavorite({int? courseId, int? instituteId, int? instructorId}) async {
    adds++;
    await mutationGate?.future;
    if (failMutations) throw ApiException('fake offline', statusCode: 503);
    log.add('+$courseId');
    final row = {'id': 100 + adds, 'course_id': courseId};
    serverList = [...serverList.where((r) => r['course_id'] != courseId), row];
    return row;
  }

  @override
  Future<void> removeFavorite(int favoriteId, {int? courseId}) async {
    removes++;
    await mutationGate?.future;
    if (failMutations) throw ApiException('fake offline', statusCode: 503);
    log.add('-$courseId');
    serverList = serverList.where((r) => r['course_id'] != courseId).toList();
  }
}

/// الخدمة الحقيقية فوق [ScriptedFavorites] (بقية التطبيق من [registerFakes]).
Future<(FavoritesService, ScriptedFavorites)> setupScriptedFavorites({
  required bool loggedIn,
  String locale = 'ar',
}) async {
  final tokens = await registerFakes(loggedIn: loggedIn, locale: locale);
  final repo = ScriptedFavorites(Get.find<ApiClient>(), Get.find<StudentIdResolver>());
  Get.delete<FavoritesRepository>(force: true);
  Get.put<FavoritesRepository>(repo);
  Get.delete<FavoritesService>(force: true);
  final service = Get.put(FavoritesService(repo, tokens));
  return (service, repo);
}
