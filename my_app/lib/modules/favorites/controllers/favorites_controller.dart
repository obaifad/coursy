import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../../core/data/repositories/course_repository.dart';
import '../../../core/models/app_models.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/services/favorites_service.dart';
import '../../../core/locale/locale_request_guard.dart';

class FavoritesController extends GetxController with InitialLoadState {
  final FavoritesService _favoritesService = Get.find();
  final CourseRepository _courseRepository = Get.find();

  final isLoading = true.obs;
  final removingIds = <int>{}.obs;
  final courses = <CourseModel>[].obs;

  /// يظهر بدل «لا توجد مفضلة» حين يفشل التحميل (انقطاع الشبكة) والقائمة فارغة.
  final errorMessage = RxnString();

  Worker? _favoritesWorker;

  /// أثناء reloadFromService نفسها لا نريد أن يطلق الـ worker تحميلاً ثانياً لنفس القائمة.
  bool _syncing = false;

  static const _parallelFetches = 4;

  /// قائمة المفضلة المعروضة تُعدّ طازجة هذه المدة: العودة للصفحة خلالها لا تطلب شيئاً (مثل مدة مزامنة الخدمة).
  static const _listTtl = Duration(minutes: 2);

  /// تفاصيل الدورات (مقاعد وأسعار) تُجدَّد كلها بصمت بعد هذه المدة فقط؛ قبلها تُجلب الدورات الناقصة وحدها.
  static const _detailsTtl = Duration(minutes: 5);

  /// الساعة: تُستبدل في الاختبارات لتقديم الزمن.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  DateTime? _loadedAt;
  DateTime? _detailsAt;

  /// تحميل جارٍ الآن: فتح الصفحة مرتين متتاليتين (أو مع onInit) لا يبدأ جلباً ثانياً.
  bool _busy = false;

  @override
  void onInit() {
    super.onInit();
    _favoritesWorker = ever(_favoritesService.items, (_) {
      if (_syncing) return;
      unawaited(_hydrateCoursesFromService(refreshAll: false).catchError((Object _) {}));
    });
  }

  @override
  void onClose() {
    _favoritesWorker?.dispose();
    super.onClose();
  }

  /// المتحكّم يعيش طوال الجلسة (permanent): كان يُنشأ من جديد عند كل زيارة للصفحة (مسار GetX يحذف ما أنشأه) فيعود
  /// بلا «تم التحميل» ويُظهر الهيكل ويعيد جلب كل دورة. تفريغه عند الخروج في [clearForLogout] وتحديثه عند
  /// تغيّر اللغة/الدخول يستدعيه [SessionRefresh] و[LocaleRefresh] أصلاً.
  static void ensureRegistered() {
    if (!Get.isRegistered<FavoritesController>()) {
      Get.put<FavoritesController>(FavoritesController(), permanent: true);
    }
  }

  /// تُستدعى كلما فُتحت الصفحة؛ الواجهة تنتظر انتهاء حركة الفتح قبلها وتتأكد أن الصفحة ما زالت مفتوحة:
  ///  - أول مرة: تحميل كامل بهيكل؛ المعرّفات من الخدمة (كاش دقيقتين) ثم تفاصيل كل دورة.
  ///  - بعدها، والقائمة طازجة: لا شيء، تظهر فوراً.
  ///  - بعدها، والقائمة قديمة: تظهر فوراً وتُحدَّث بصمت (دورات ناقصة فقط، وكلها إن قدمت التفاصيل).
  void onPageOpened() => unawaited(_refreshOnOpen());

  Future<void> _refreshOnOpen() async {
    if (_busy) return;
    if (isInitialLoad) {
      // المعرّفات من الخدمة (تتخطى الجلب إن كانت مزامنتها حديثة)، ثم تفاصيل الدورات؛ _busy يبقى حتى ينتهي.
      _busy = true;
      _syncing = true;
      try {
        await _favoritesService.syncFromApi();
      } finally {
        _syncing = false;
      }
      await reloadFromService(forceSync: false);
      return;
    }
    final loadedAt = _loadedAt;
    if (loadedAt != null && clock().difference(loadedAt) < _listTtl) return;
    _busy = true;
    _syncing = true;
    try {
      await _favoritesService.syncFromApi();
      _syncing = false;
      final detailsStale = _detailsAt == null || clock().difference(_detailsAt!) >= _detailsTtl;
      await _hydrateCoursesFromService(refreshAll: detailsStale);
      final now = clock();
      _loadedAt = now;
      if (detailsStale) _detailsAt = now;
    } catch (_) {
      // فشل صامت (شبكة متقطعة): تبقى القائمة المعروضة كما هي وتُعاد المحاولة عند الفتح التالي.
    } finally {
      _syncing = false;
      _busy = false;
    }
  }

  Future<void> loadFavorites() => reloadFromService(forceSync: true);

  Future<void> reloadFromService({bool forceSync = true}) async {
    isLoading.value = isInitialLoad;
    errorMessage.value = null;
    _busy = true;
    _syncing = true;
    try {
      if (forceSync) {
        await _favoritesService.syncFromApi(force: true);
      }
    } finally {
      _syncing = false;
    }
    try {
      await _hydrateCoursesFromService(refreshAll: true);
      final syncError = _favoritesService.lastSyncError.value;
      if (courses.isEmpty && syncError != null) errorMessage.value = syncError;
      markLoaded();
      _loadedAt = _detailsAt = clock();
    } catch (e) {
      if (courses.isEmpty) errorMessage.value = userErrorMessage(e);
    } finally {
      _busy = false;
      isLoading.value = false;
    }
  }

  /// [refreshAll] = false: يُبقي الدورات المعروضة ويضيف الجديدة فقط (بعد إضافة/حذف).
  /// الدورة تأتي مضمّنة في رد المفضلة نفسه (`GET /student/favorites`)، فلا طلب لكل دورة؛ الجلب بالمعرّف
  /// احتياط فقط لمفضلة بلا دورة مضمّنة (إضافة لم يؤكدها الخادم بعد)، على دفعات متوازية.
  Future<void> _hydrateCoursesFromService({required bool refreshAll}) async {
    final ids = _favoritesService.allCourseIds;
    if (ids.isEmpty) {
      courses.clear();
      return;
    }

    final shown = {for (final c in courses) c.id: c};
    final known = refreshAll ? <int, CourseModel>{} : shown;
    final embedded = <int, CourseModel>{
      for (final id in ids)
        if (_favoritesService.findCourse(id)?.course case final course?) id: course,
    };
    final fetched = <int, CourseModel>{};

    final fromEmbedded = [
      for (final id in ids)
        if (!known.containsKey(id) && embedded[id] != null) embedded[id]!,
    ];
    if (fromEmbedded.isNotEmpty) {
      try {
        for (final course in await _courseRepository.enrich(fromEmbedded)) {
          fetched[course.id] = course;
        }
      } catch (_) {
        for (final course in fromEmbedded) {
          fetched[course.id] = course;
        }
      }
    }

    final missing = ids.where((id) => !known.containsKey(id) && !embedded.containsKey(id)).toList();
    var fetchedById = 0;
    for (var i = 0; i < missing.length; i += _parallelFetches) {
      final end = (i + _parallelFetches).clamp(0, missing.length);
      final results = await Future.wait(
        missing
            .sublist(i, end)
            .map(
              (id) => _courseRepository
                  .fetchCourseById(id)
                  .then<CourseModel?>((course) => course)
                  // تجاهل دورة محذوفة من الخادم
                  .catchError((Object _) => null),
            ),
      );
      for (final course in results) {
        if (course != null) {
          fetched[course.id] = course;
          fetchedById++;
        }
      }
    }

    // مفضلة موجودة لكن لم تُعرض أي دورة منها: غالباً انقطاع شبكة، لا قائمة فارغة.
    if (known.isEmpty && embedded.isEmpty && missing.isNotEmpty && fetchedById == 0) {
      throw ApiException('connection_error'.tr);
    }

    final current = _favoritesService.allCourseIds;
    // دورة فشل تحديثها (شبكة متقطعة) تبقى بآخر بيانات معروضة بدل أن تختفي من المفضلة.
    courses.assignAll([
      for (final id in current)
        if (known[id] ?? fetched[id] ?? shown[id] ?? embedded[id] case final course?) course,
    ]);
  }

  /// يزيل الدورة (تختفي فوراً) ويرجع true إن أكّد الخادم الإزالة؛ false إن فشلت فرجعت الدورة إلى القائمة.
  Future<bool> removeCourse(CourseModel course) async {
    if (removingIds.contains(course.id)) return false;
    removingIds.add(course.id);
    try {
      final stillFavorite = await _favoritesService.setCourseFavorite(course.id, false, course: course);
      return !stillFavorite;
    } finally {
      removingIds.remove(course.id);
    }
  }

  /// «تراجع»: إضافة صريحة (التبديل كان يزيلها إن فشلت الإزالة قبله). الدورة تعود فوراً ببياناتها.
  Future<bool> addCourse(CourseModel course) => _favoritesService.setCourseFavorite(course.id, true, course: course);

  void clearForLogout() {
    resetInitialLoad();
    _loadedAt = _detailsAt = null;
    courses.clear();
    removingIds.clear();
    isLoading.value = false;
  }
}
