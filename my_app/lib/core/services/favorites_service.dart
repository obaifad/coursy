import 'dart:async';

import 'package:get/get.dart';

import '../config/app_debug_log.dart';
import '../data/repositories/favorites_repository.dart';
import '../models/app_models.dart';
import '../models/favorite_model.dart';
import '../network/api_exception.dart';
import '../storage/token_storage.dart';
import '../utils/auth_guard.dart';
import '../utils/app_toast.dart';

/// مفضلة مرتبطة بالخادم فقط: القراءة من /student/favorites والتعديل عبر مسار الدورة.
class FavoritesService extends GetxService {
  FavoritesService(this._repository, this._tokenStorage);

  final FavoritesRepository _repository;
  final TokenStorage _tokenStorage;

  final items = <FavoriteModel>[].obs;
  final isSyncing = false.obs;

  DateTime? _lastSyncedAt;
  static const _syncTtl = Duration(minutes: 2);

  void _log(String message) => AppDebugLog.repo('Favorites', message);

  bool isCourseFavorite(int courseId) =>
      items.any((f) => f.type == FavoriteTargetType.course && f.targetId == courseId);

  bool isInstituteFavorite(int instituteId) =>
      items.any((f) => f.type == FavoriteTargetType.institute && f.targetId == instituteId);

  bool isInstructorFavorite(int instructorId) =>
      items.any((f) => f.type == FavoriteTargetType.instructor && f.targetId == instructorId);

  FavoriteModel? findCourse(int courseId) {
    for (final f in items) {
      if (f.type == FavoriteTargetType.course && f.targetId == courseId) return f;
    }
    return null;
  }

  FavoriteModel? findInstitute(int instituteId) {
    for (final f in items) {
      if (f.type == FavoriteTargetType.institute && f.targetId == instituteId) return f;
    }
    return null;
  }

  FavoriteModel? findInstructor(int instructorId) {
    for (final f in items) {
      if (f.type == FavoriteTargetType.instructor && f.targetId == instructorId) return f;
    }
    return null;
  }

  /// رسالة آخر فشل في جلب المفضلة (null بعد نجاح) — لتمييز «لا مفضلة» عن «تعذّر التحميل».
  final lastSyncError = RxnString();

  /// مزامنة جارية الآن: كل من يطلب المزامنة أثناءها ينتظر الطلب نفسه (لا ردّان يصلان بترتيب معكوس).
  Future<void>? _syncInFlight;

  /// مفاتيح («course:12») تغيّرت أثناء المزامنة الجارية: ردّها بدأ قبل التغيير، فلا يُستبدل بها المحلي.
  final _touchedDuringSync = <String>{};
  bool _syncRunning = false;

  /// يزيد عند الخروج: نتيجة طلب بدأ في جلسة سابقة لا تُكتب في مفضلة الجلسة الجديدة.
  int _session = 0;

  static String _keyOf(FavoriteTargetType type, int id) => '${type.name}:$id';

  void _touch(String key) {
    if (_syncRunning) _touchedDuringSync.add(key);
  }

  Future<void> syncFromApi({bool force = false}) {
    if (!_tokenStorage.isLoggedIn) {
      clearForLogout();
      return Future<void>.value();
    }
    final running = _syncInFlight;
    if (running != null) return running;
    if (!force && _lastSyncedAt != null && DateTime.now().difference(_lastSyncedAt!) < _syncTtl) {
      return Future<void>.value();
    }
    final future = _runSync();
    _syncInFlight = future;
    return future.whenComplete(() {
      if (identical(_syncInFlight, future)) _syncInFlight = null;
    });
  }

  Future<void> _runSync() async {
    final session = _session;
    _syncRunning = true;
    _touchedDuringSync.clear();
    isSyncing.value = true;
    try {
      final fromApi = await _repository.fetchMine();
      if (session != _session) return;
      // ما تغيّر محلياً أثناء الطلب (أو ما زال طلبه جارياً) يبقى كما هو؛ الباقي من الخادم. كانت القائمة
      // تُستبدل كاملة فتمحو إضافة تمت قبل وصول الرد بلحظة: القلب يرجع فارغاً والدورة لا تظهر في المفضلة.
      final keep = <String>{
        ..._touchedDuringSync,
        for (final id in _settled.keys) _keyOf(FavoriteTargetType.course, id),
      };
      items.assignAll([
        for (final f in fromApi)
          if (!keep.contains(_keyOf(f.type, f.targetId))) f,
        for (final f in items)
          if (keep.contains(_keyOf(f.type, f.targetId))) f,
      ]);
      _lastSyncedAt = DateTime.now();
      lastSyncError.value = null;
      _log('Synced ${items.length} favorites from API (kept ${keep.length} local)');
    } on ApiException catch (e) {
      lastSyncError.value = e.message;
      _log('Sync API failed (${e.statusCode}): ${e.message}');
    } catch (e) {
      lastSyncError.value = 'error_unexpected'.tr;
      _log('Sync error: $e');
    } finally {
      _syncRunning = false;
      _touchedDuringSync.clear();
      isSyncing.value = false;
    }
  }

  /// يقلب مفضلة الدورة. الضيف يرى نافذة الدخول، وإن سجّل دخوله تُضاف الدورة مباشرة (كان عليه أن يضغط ثانية).
  Future<bool> toggleCourse(int courseId, {bool showFeedback = true, CourseModel? course}) async {
    final wasLoggedIn = _tokenStorage.isLoggedIn;
    if (!await AuthGuard.requireLogin(message: 'favorite_login_required'.tr, resumeAfterLogin: true)) return false;
    // الضيف كان يرى قلباً فارغاً فأراد الإضافة — لا نقلبها إن كانت مزامنة الدخول قد أحضرتها أصلاً.
    final target = wasLoggedIn ? !isCourseFavorite(courseId) : true;
    return setCourseFavorite(courseId, target, course: course);
  }

  /// الحالة المطلوبة الأخيرة لكل دورة لها طلب جارٍ (تُرسل بعد انتهاء الطلب الحالي إن اختلفت).
  final _desired = <int, bool>{};

  /// آخر حالة أكّدها الخادم للدورة ما دام لها طلب جارٍ — إليها نرجع إن فشل الطلب.
  final _confirmed = <int, FavoriteModel?>{};

  /// ينتهي حين تستقر الدورة (لا طلب جارٍ) بحالتها المؤكدة من الخادم.
  final _settled = <int, Completer<bool>>{};

  /// هل للدورة طلب لم ينتهِ بعد.
  bool isCoursePending(int courseId) => _settled.containsKey(courseId);

  /// يضع الدورة في المفضلة أو يزيلها **فوراً** في كل الشاشات، ثم يرسل الطلب. ضغطات أثناء الطلب لا تُهمل:
  /// تُحفظ آخر رغبة وتُرسل بعده (الإضافة والإزالة في الخادم لا تتكرران). الفشل يعيد الحالة المؤكدة مع رسالة.
  /// النتيجة: الحالة المؤكدة من الخادم حين تستقر الدورة.
  Future<bool> setCourseFavorite(int courseId, bool favorite, {CourseModel? course}) {
    final current = findCourse(courseId);
    final pending = _settled[courseId];
    if (pending == null) _confirmed[courseId] = current;
    _desired[courseId] = favorite;
    _touch(_keyOf(FavoriteTargetType.course, courseId));
    if (favorite && current == null) {
      final confirmed = _confirmed[courseId];
      _setLocalCourse(
        courseId,
        confirmed ?? FavoriteModel(id: 0, type: FavoriteTargetType.course, targetId: courseId, course: course),
      );
    } else if (!favorite && current != null) {
      _setLocalCourse(courseId, null);
    }
    if (pending != null) return pending.future;
    final done = Completer<bool>();
    _settled[courseId] = done;
    unawaited(_drainCourse(courseId, done));
    return done.future;
  }

  void _setLocalCourse(int courseId, FavoriteModel? model) {
    final i = items.indexWhere((f) => f.type == FavoriteTargetType.course && f.targetId == courseId);
    if (model == null) {
      if (i >= 0) items.removeAt(i);
    } else if (i >= 0) {
      items[i] = model;
    } else {
      items.add(model);
    }
  }

  Future<void> _drainCourse(int courseId, Completer<bool> done) async {
    final session = _session;
    final key = _keyOf(FavoriteTargetType.course, courseId);
    var confirmed = _confirmed[courseId];
    var failed = false;
    try {
      while (session == _session) {
        final want = _desired[courseId] ?? (confirmed != null);
        if (want == (confirmed != null)) break;
        try {
          if (want) {
            final body = await _repository.addFavorite(courseId: courseId);
            _log('ADD response: $body');
            confirmed = _parseAdded(body, courseId);
          } else {
            await _repository.removeFavorite(confirmed!.id, courseId: courseId);
            _log('Removed favorite course=$courseId');
            confirmed = null;
          }
          if (session != _session) return;
          _confirmed[courseId] = confirmed;
          _touch(key);
          // ما زالت هذه الرغبة الأخيرة: نضع نموذج الخادم (بمعرّفه) مكان المؤقت.
          if (_desired[courseId] == want) _setLocalCourse(courseId, confirmed);
        } on ApiException catch (e) {
          failed = true;
          _log('API failed: ${e.message}');
          if (session == _session) AppToast.show('error'.tr, e.message);
          break;
        } catch (e) {
          // انقطاع أو رد غير متوقع: رسالة مفهومة بدل استثناء غير معالج.
          failed = true;
          _log('Toggle error: $e');
          if (session == _session) AppToast.show('error'.tr, 'connection_error'.tr);
          break;
        }
      }
      if (failed && session == _session) {
        _setLocalCourse(courseId, confirmed);
        _touch(key);
      }
    } finally {
      if (session == _session) {
        _desired.remove(courseId);
        _confirmed.remove(courseId);
        _settled.remove(courseId);
      }
      if (!done.isCompleted) done.complete(confirmed != null);
      // انتهت المهلة وربما نفّذ الخادم الطلب متأخراً: نسأله عن الحالة الحقيقية بصمت.
      if (failed && session == _session) unawaited(syncFromApi(force: true));
    }
  }

  FavoriteModel _parseAdded(Map<String, dynamic> body, int courseId) {
    final map = body['data'] is Map ? Map<String, dynamic>.from(body['data'] as Map) : body;
    final localCourse = findCourse(courseId)?.course;
    if (map.containsKey('id')) {
      try {
        final model = FavoriteModel.fromJson(map);
        if (model.type == FavoriteTargetType.course && model.targetId == courseId) {
          return model.course != null
              ? model
              : FavoriteModel(id: model.id, type: model.type, targetId: courseId, course: localCourse);
        }
      } catch (_) {}
    }
    // بلا معرّف في الرد: الدورة في المفضلة على الخادم، ونُبقي المؤقت (إزالة الدورة لا تحتاج معرّف المفضلة).
    return FavoriteModel(id: 0, type: FavoriteTargetType.course, targetId: courseId, course: localCourse);
  }

  Future<bool> toggleInstitute(int instituteId) async {
    if (!await AuthGuard.requireLogin(message: 'favorite_login_required'.tr)) return false;
    return _toggle(
      key: 'institute:$instituteId',
      find: () => findInstitute(instituteId),
      remove: (id) => _repository.removeFavorite(id),
      add: () => _repository.addFavorite(instituteId: instituteId),
      addedMsg: 'favorite_institute_added'.tr,
      removedMsg: 'favorite_institute_removed'.tr,
    );
  }

  Future<bool> toggleInstructor(int instructorId) async {
    if (!await AuthGuard.requireLogin(message: 'favorite_login_required'.tr)) return false;
    return _toggle(
      key: 'instructor:$instructorId',
      find: () => findInstructor(instructorId),
      remove: (id) => _repository.removeFavorite(id),
      add: () => _repository.addFavorite(instructorId: instructorId),
      addedMsg: 'favorite_instructor_added'.tr,
      removedMsg: 'favorite_instructor_removed'.tr,
    );
  }

  /// كل معرّفات الدورات في المفضلة القادمة من API فقط.
  List<int> get allCourseIds {
    final ids = <int>{};
    for (final f in items) {
      if (f.type == FavoriteTargetType.course) ids.add(f.targetId);
    }
    return ids.toList();
  }

  /// معاهد/مدرّسون يجري تبديلهم الآن: ضغطة ثانية لا ترسل طلباً آخر (الدورات لها [setCourseFavorite]).
  final _inFlight = <String>{};

  Future<bool> _toggle({
    required String key,
    required FavoriteModel? Function() find,
    required Future<void> Function(int id) remove,
    required Future<Map<String, dynamic>> Function() add,
    required String addedMsg,
    required String removedMsg,
  }) async {
    if (!_inFlight.add(key)) return find() != null;
    try {
      final existing = find();
      if (existing != null) {
        await remove(existing.id);
        items.removeWhere((f) => f.id == existing.id);
        _touch(key);
        _log('Removed favorite id=${existing.id}');
        // لا إشعار: القلب يرجع فارغاً (وفي المفضلة تتلاشى البطاقة).
        return false;
      }

      final body = await add();
      _log('ADD response: $body');
      final map = body['data'] is Map ? Map<String, dynamic>.from(body['data'] as Map) : body;
      if (map.containsKey('id')) {
        items.add(FavoriteModel.fromJson(map));
        _touch(key);
      } else {
        // بلا معرّف في الرد: نجلب القائمة الآن (force — وإلا تخطّاها كاش الدقيقتين فلا يتغيّر القلب).
        await syncFromApi(force: true);
      }
      // لا إشعار: القلب يصير أحمر مع نبضة وحركة.
      return true;
    } on ApiException catch (e) {
      _log('API failed: ${e.message}');
      AppToast.show('error'.tr, e.message);
      return find() != null;
    } catch (e) {
      // انقطاع أو رد غير متوقع: رسالة مفهومة بدل استثناء غير معالج.
      _log('Toggle error: $e');
      AppToast.show('error'.tr, 'connection_error'.tr);
      return find() != null;
    } finally {
      _inFlight.remove(key);
    }
  }

  void clearForLogout() {
    _session++;
    items.clear();
    _lastSyncedAt = null;
    isSyncing.value = false;
    _desired.clear();
    _confirmed.clear();
    for (final done in _settled.values) {
      if (!done.isCompleted) done.complete(false);
    }
    _settled.clear();
    _touchedDuringSync.clear();
  }
}
