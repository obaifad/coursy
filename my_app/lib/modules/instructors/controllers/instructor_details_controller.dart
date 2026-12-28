import '../../../core/navigation/route_settle.dart';
import '../../../core/cache/memory_cache.dart';
import 'package:get/get.dart';

import '../../../core/data/repositories/instructor_repository.dart';
import '../../../core/data/repositories/review_repository.dart';
import '../../../core/models/app_models.dart';
import '../../../core/models/json_helpers.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/services/favorites_service.dart';

class InstructorDetailsController extends GetxController with SettledLoad {
  final InstructorRepository _instructorRepository = Get.find();
  final ReviewRepository _reviewRepository = Get.find();
  final FavoritesService _favoritesService = Get.find();

  final isLoading = true.obs;
  final isLoadingCourses = true.obs;
  final isLoadingMoreCourses = false.obs;
  final hasMoreCourses = true.obs;
  final loadMoreCoursesFailed = false.obs;
  final isFavorite = false.obs;
  final instructor = Rxn<InstructorModel>();
  final courses = <CourseModel>[].obs;
  final reviews = <ReviewModel>[].obs;
  final isLoadingReviews = false.obs;
  final totalCourses = 0.obs;

  /// فشل تحميل الدورات: «تعذّر التحميل» مع إعادة المحاولة بدل «لا دورات».
  final coursesError = RxnString();

  /// فشل جلب المدرّس بلا بيانات لعرضها (فتح من إشعار بالمعرّف فقط): خطأ مع «إعادة المحاولة» بدل صفحة فارغة.
  final detailsError = RxnString();

  /// فشل جلب التقييمات بلا تقييمات معروضة: خطأ مع «إعادة المحاولة» بدل «لا تقييمات».
  final reviewsError = RxnString();

  late int instructorId;
  int _coursesPage = 1;

  /// نجح تحميل الدورات مرة (أو استُعيدت من الذاكرة): التحديثات التالية صامتة بلا هيكل.
  bool _coursesLoaded = false;
  static const _coursesPerPage = 12;

  /// ما يظهر من الدورات والتقييمات قبل «عرض الكل».
  static const previewCourses = 4;
  static const previewReviews = 3;

  /// معهد مختار لتصفية الدورات (null = كل المعاهد).
  final courseInstituteId = RxnInt();
  final coursesExpanded = false.obs;
  final reviewsExpanded = false.obs;

  Worker? _favoritesWorker;

  @override
  void onInit() {
    super.onInit();
    _readArguments(Get.arguments);
    _favoritesWorker = ever(_favoritesService.items, (_) => _syncFavorite());
    _syncFavorite();
    final cached = _restoreFromCache();
    if (cached != null && cached.isFresh()) return;
    // ما لدينا يُعرض فوراً (كما كان أول loadDetails يفعل)، والطلبات بعد حركة الفتح.
    if (instructorId > 0 && instructor.value != null) isLoading.value = false;
    afterRouteSettles(loadDetails);
  }

  String get _cacheKey => MemoryCache.key('instructor-details', [instructorId]);

  /// آخر ما عُرض للمدرّس (بياناته ودوراته وتقييماته): يُعرض فوراً بلا هياكل عند العودة إليه.
  CacheEntry<_InstructorSnapshot>? _restoreFromCache() {
    if (instructorId <= 0) return null;
    final cached = MemoryCache.get<_InstructorSnapshot>(_cacheKey);
    if (cached == null) return null;
    final s = cached.value;
    instructor.value = s.instructor;
    courses.assignAll(s.courses.items);
    hasMoreCourses.value = s.courses.hasMore;
    totalCourses.value = s.courses.total;
    _coursesPage = s.courses.page;
    reviews.assignAll(s.reviews);
    isLoading.value = false;
    isLoadingCourses.value = false;
    _coursesLoaded = true;
    return cached;
  }

  void _remember() {
    final current = instructor.value;
    if (current == null || instructorId <= 0 || coursesError.value != null || reviewsError.value != null) return;
    MemoryCache.put<_InstructorSnapshot>(
      _cacheKey,
      _InstructorSnapshot(
        instructor: current,
        courses: PagedSnapshot<CourseModel>(
          items: courses,
          hasMore: hasMoreCourses.value,
          page: _coursesPage,
          total: totalCourses.value,
        ),
        reviews: List.of(reviews),
      ),
    );
  }

  @override
  void onClose() {
    _favoritesWorker?.dispose();
    super.onClose();
  }

  void _readArguments(dynamic arg) {
    // من إشعار: المعرّف وحده (كان يُعامل كـ 0 فتفتح صفحة فارغة).
    if (arg is int) {
      instructorId = arg;
      return;
    }
    if (arg is InstructorModel) {
      instructorId = arg.id;
      instructor.value = arg;
      return;
    }
    if (arg is Map<String, dynamic>) {
      instructorId = JsonHelpers.parseInt(arg['id']);
      if (instructorId > 0) {
        instructor.value = InstructorModel.fromJson(arg);
      }
      return;
    }
    instructorId = 0;
  }

  void _syncFavorite() {
    if (instructorId > 0) {
      isFavorite.value = _favoritesService.isInstructorFavorite(instructorId);
    }
  }

  Future<void> loadDetails() async {
    if (instructorId <= 0) {
      if (instructor.value == null) detailsError.value = 'error_unexpected'.tr;
      isLoading.value = false;
      isLoadingCourses.value = false;
      return;
    }

    final hasSeed = instructor.value != null;
    isLoading.value = !hasSeed;

    try {
      await Future.wait<void>([_refreshInstructor(), _loadCourses(reset: true), _loadReviews()]);
      _remember();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _refreshInstructor() async {
    detailsError.value = null;
    try {
      final fresh = await _instructorRepository.fetchInstructorById(instructorId);
      instructor.value = fresh;
    } catch (e) {
      // الإبقاء على بيانات الكارد؛ بدونها خطأ مع «إعادة المحاولة».
      if (instructor.value == null) detailsError.value = userErrorMessage(e);
    }
  }

  Future<void> _loadCourses({required bool reset}) async {
    if (instructorId <= 0) {
      isLoadingCourses.value = false;
      return;
    }
    if (reset) {
      // تحديث بصمت (من الذاكرة أو بالسحب): تبقى القائمة الحالية ظاهرة بدل الهيكل.
      if (!_coursesLoaded) isLoadingCourses.value = true;
      coursesError.value = null;
    }
    // الصفحة تتقدّم بعد النجاح فقط — كانت تتقدّم قبل الطلب فتُتخطّى صفحة كاملة بعد أي فشل.
    final page = reset ? 1 : _coursesPage + 1;
    try {
      final result = await _instructorRepository.fetchInstructorCoursesPage(
        instructorId: instructorId,
        page: page,
        perPage: _coursesPerPage,
      );
      _coursesPage = page;
      _coursesLoaded = true;
      if (reset) {
        courses.assignAll(result.items);
        // المعهد المختار لم يعد بين الدورات بعد التحديث.
        if (!courseInstitutes.containsKey(courseInstituteId.value)) courseInstituteId.value = null;
      } else {
        courses.addAll(result.items);
      }
      hasMoreCourses.value = result.hasMore;
      totalCourses.value = result.total;
    } catch (e) {
      // كان الخطأ يخرج من loadDetails بلا معالجة.
      if (reset) {
        if (courses.isEmpty) coursesError.value = userErrorMessage(e);
      } else {
        loadMoreCoursesFailed.value = true;
      }
    } finally {
      if (reset) isLoadingCourses.value = false;
    }
  }

  /// معاهد الدورات المعروضة: المعرّف ← الاسم، بترتيب ظهورها.
  Map<int, String> get courseInstitutes => {
    for (final c in courses)
      if (c.instituteId case final id? when id > 0 && c.institute.trim().isNotEmpty) id: c.institute.trim(),
  };

  /// عدد دوراته في معهد — null قبل وصول كل الصفحات (العدد سيكون ناقصاً).
  int? coursesInInstitute(int instituteId) =>
      !hasMoreCourses.value ? courses.where((c) => c.instituteId == instituteId).length : null;

  List<CourseModel> get _filteredCourses {
    final id = courseInstituteId.value;
    return id == null ? courses : courses.where((c) => c.instituteId == id).toList();
  }

  /// مع معهد مختار تُجلب بقية الصفحات تلقائياً (تذييل القائمة)، فالعدد هنا لما وصل منها.
  int get filteredCoursesCount => courseInstituteId.value == null ? totalCourses.value : _filteredCourses.length;

  /// زر «عرض الكل» يستحق الظهور حين يخفي أكثر من دورة واحدة.
  bool get canShowAllCourses {
    if (coursesExpanded.value) return false;
    if (hasMoreCourses.value) return courseInstituteId.value == null;
    return _filteredCourses.length > previewCourses + 1;
  }

  List<CourseModel> get visibleCourses =>
      canShowAllCourses ? _filteredCourses.take(previewCourses).toList() : _filteredCourses;

  void selectCourseInstitute(int? instituteId) {
    courseInstituteId.value = instituteId;
    coursesExpanded.value = false;
  }

  double get averageRating =>
      reviews.isEmpty ? 0 : reviews.map((r) => r.rating).reduce((a, b) => a + b) / reviews.length;

  Future<void> retryCourses() => _loadCourses(reset: true);

  Future<void> loadMoreCourses() async {
    if (!hasMoreCourses.value || isLoadingMoreCourses.value || isLoadingCourses.value) return;
    isLoadingMoreCourses.value = true;
    loadMoreCoursesFailed.value = false;
    try {
      await _loadCourses(reset: false);
      _remember();
    } finally {
      isLoadingMoreCourses.value = false;
    }
  }

  Future<void> _loadReviews() async {
    if (instructorId <= 0) return;
    isLoadingReviews.value = true;
    reviewsError.value = null;
    try {
      reviews.assignAll(await _reviewRepository.fetchReviews(instructorId: instructorId));
    } catch (e) {
      // تحديث فاشل يُبقي التقييمات المعروضة (كانت تُمسح فتظهر «لا تقييمات»).
      if (reviews.isEmpty) reviewsError.value = userErrorMessage(e);
    } finally {
      isLoadingReviews.value = false;
    }
  }

  Future<void> retryReviews() => _loadReviews();

  Future<void> toggleFavorite() async {
    if (instructorId <= 0) return;
    await _favoritesService.toggleInstructor(instructorId);
    _syncFavorite();
  }
}

/// ما يُحفظ لصفحة مدرّس: بياناته + صفحات دوراته المحمّلة + تقييماته.
class _InstructorSnapshot {
  _InstructorSnapshot({required this.instructor, required this.courses, required this.reviews});

  final InstructorModel instructor;
  final PagedSnapshot<CourseModel> courses;
  final List<ReviewModel> reviews;
}
