import 'dart:async';

import 'package:flutter/material.dart';
import 'package:dio/dio.dart' show CancelToken;
import 'package:get/get.dart';

import '../../../core/data/repositories/category_repository.dart';
import '../../../core/data/repositories/city_repository.dart';
import '../../../core/data/repositories/search_repository.dart';
import '../../../core/locale/locale_request_guard.dart';
import '../../../core/models/app_models.dart';
import '../../../core/navigation/route_settle.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/recent_search_storage.dart';

/// فلاتر البحث كقيمة واحدة — لمسودة ورقة الفلاتر ومقارنتها بالمطبّق.
class SearchFilters {
  const SearchFilters({this.cityId, this.categoryId, this.level, this.studyType});

  final int? cityId;
  final int? categoryId;
  final String? level;
  final String? studyType;

  bool get isEmpty => cityId == null && categoryId == null && (level ?? '').isEmpty && (studyType ?? '').isEmpty;

  @override
  bool operator ==(Object other) =>
      other is SearchFilters &&
      other.cityId == cityId &&
      other.categoryId == categoryId &&
      (other.level ?? '') == (level ?? '') &&
      (other.studyType ?? '') == (studyType ?? '');

  @override
  int get hashCode => Object.hash(cityId, categoryId, level ?? '', studyType ?? '');
}

/// نوع فلتر واحد — لإزالته منفرداً من شريط الفلاتر النشطة.
enum SearchFilterKind { category, city, level, studyType }

class SearchPageController extends GetxController with LatestLoadGuard, SettledLoad {
  final SearchRepository _searchRepository = Get.find();
  final CategoryRepository _categoryRepository = Get.find();
  final CityRepository _cityRepository = Get.find();
  final RecentSearchStorage _recentStorage = Get.find();

  final queryController = TextEditingController();

  final isSearching = false.obs;
  final errorMessage = RxnString();

  final selectedScope = SearchScope.all.obs;
  final selectedCityId = RxnInt();
  final selectedCategoryId = RxnInt();
  final selectedLevel = ''.obs;
  final selectedStudyType = ''.obs;

  final courses = <CourseModel>[].obs;
  final institutes = <InstituteModel>[].obs;
  final instructors = <InstructorModel>[].obs;
  final categories = <CategoryModel>[].obs;
  final cities = <CityModel>[].obs;

  final totalCourses = 0.obs;
  final totalInstitutes = 0.obs;
  final totalInstructors = 0.obs;
  final queryText = ''.obs;

  /// «عرض النتائج» بلا نص ولا فلاتر: تصفّح كل شيء (دورات ومعاهد ومدرّسين). يُلغى عند الكتابة أو مسح الفلاتر.
  final browsingAll = false.obs;

  /// عدد النتائج لكل تبويب نطاق في آخر بحث. تبويب النطاق الحالي من نتيجته، والباقي من طلب «الكل» موازٍ
  /// (يُعاد فقط حين يتغيّر النص أو الفلاتر — لا عند التنقل بين التبويبات). غياب المفتاح = غير معروف.
  final scopeCounts = <SearchScope, int>{}.obs;

  /// تحميل المزيد تلقائياً عند النزول لآخر القائمة — في تبويب نوع واحد فقط («الكل» لمحة سريعة).
  final hasMore = false.obs;
  final isLoadingMore = false.obs;
  final loadMoreFailed = false.obs;
  int _page = 1;

  /// يزيد مع كل بحث جديد: صفحة لاحقة من بحث سابق لا تُضاف للنتائج.
  int _searchGeneration = 0;

  /// عدد النتائج لو طُبّقت مسودة ورقة الفلاتر (null = غير معروف بعد).
  final previewCount = RxnInt();
  final isPreviewing = false.obs;

  RxList<String> get recentQueries => _recentStorage.queries;

  Timer? _debounce;
  Timer? _previewDebounce;

  /// النص والفلاتر التي تخص أعداد [scopeCounts] الحالية.
  String? _countsKey;
  static const _limit = 12;

  SearchFilters get appliedFilters => SearchFilters(
    cityId: selectedCityId.value,
    categoryId: selectedCategoryId.value,
    level: selectedLevel.value.isEmpty ? null : selectedLevel.value,
    studyType: selectedStudyType.value.isEmpty ? null : selectedStudyType.value,
  );

  int? countFor(SearchScope scope) => scopeCounts[scope];

  bool get hasActiveFilters =>
      selectedCityId.value != null ||
      selectedCategoryId.value != null ||
      selectedLevel.value.isNotEmpty ||
      selectedStudyType.value.isNotEmpty;

  int get activeFiltersCount {
    var n = 0;
    if (selectedCityId.value != null) n++;
    if (selectedCategoryId.value != null) n++;
    if (selectedLevel.value.isNotEmpty) n++;
    if (selectedStudyType.value.isNotEmpty) n++;
    return n;
  }

  bool get hasAnyResults => courses.isNotEmpty || institutes.isNotEmpty || instructors.isNotEmpty;

  /// هناك ما يُبحث عنه: نص أو فلتر — وإلا تعرض الشاشة آخر عمليات البحث.
  bool get hasQuery => queryText.value.trim().isNotEmpty || hasActiveFilters || browsingAll.value;

  @override
  void onInit() {
    super.onInit();
    queryController.addListener(_onQueryChanged);
    _hydrateFilters();
    afterRouteSettles(_loadFilters);
  }

  /// آخر تصنيفات ومدن محفوظة على القرص تظهر في ورقة الفلاتر فوراً، والشبكة تحدّثها.
  void _hydrateFilters() {
    final savedCategories = _categoryRepository.cachedCategories();
    if (savedCategories != null && savedCategories.isNotEmpty) categories.assignAll(savedCategories);
    final savedCities = _cityRepository.cachedCities();
    if (savedCities != null && savedCities.isNotEmpty) cities.assignAll(savedCities);
  }

  bool _filtersLoading = false;

  /// فتح ورقة الفلاتر: ما لم يصل بعد (فشل جلبه) يُطلب من جديد بدل بقائه مخفياً حتى إعادة فتح البحث.
  Future<void> ensureFilters() async {
    if ((categories.isEmpty || cities.isEmpty) && !_filtersLoading) await _loadFilters();
  }

  Future<void> _loadFilters() async {
    final session = beginLoad('filters');
    _filtersLoading = true;
    try {
      await _fetchFilters(session);
    } finally {
      finishLoad(session, () => _filtersLoading = false);
    }
  }

  Future<void> _fetchFilters(LoadSession session) async {
    try {
      final cats = await _categoryRepository.fetchCategories();
      applyIfCurrent(session, () => categories.assignAll(cats));
    } on ApiCancelledException {
      return;
    } catch (_) {}
    if (!shouldApply(session)) return;
    try {
      final cityList = await _cityRepository.fetchCities();
      applyIfCurrent(session, () => cities.assignAll(cityList));
    } on ApiCancelledException {
      return;
    } catch (_) {}
  }

  Future<void> reloadLocalizedData() => _loadFilters();

  void setScope(SearchScope scope) {
    if (selectedScope.value == scope) return;
    selectedScope.value = scope;
    runSearch(resetPage: true, saveRecent: false);
  }

  void _onQueryChanged() {
    // المستمع يُستدعى أيضاً عند تغيّر المؤشر/التحديد فقط: لا بحث جديد إن لم يتغيّر النص.
    if (queryController.text == queryText.value) return;
    browsingAll.value = false;
    queryText.value = queryController.text;
    // التحميل يبدأ مع أول حرف لا بعد المهلة: كانت «لا توجد نتائج» تومض قبل أن يبدأ البحث.
    // والبحث السابق يُلغى هنا كي لا تُطفئ عودته التحميل أو تعرض نتائج نص قديم.
    beginLoad();
    _searchCancel = _renew(_searchCancel);
    isSearching.value = hasQuery;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 360), () => runSearch(resetPage: true, saveRecent: false));
  }

  Future<void> runSearch({bool resetPage = true, bool saveRecent = true, String? overrideQuery}) async {
    final text = (overrideQuery ?? queryController.text).trim();

    if (text.isEmpty && !hasActiveFilters && !browsingAll.value) {
      // جلسة جديدة تُبطل بحثاً سابقاً ما زال جارياً — كانت نتائجه تعود بعد مسح الحقل.
      beginLoad();
      _searchCancel = _renew(_searchCancel);
      _searchGeneration++;
      _resetPaging();
      _clearResults();
      errorMessage.value = null;
      isSearching.value = false;
      return;
    }

    if (saveRecent && text.isNotEmpty) {
      await _recentStorage.add(text);
    }

    isSearching.value = true;
    errorMessage.value = null;

    final session = beginLoad();
    final cancel = _searchCancel = _renew(_searchCancel);
    _searchGeneration++;
    _resetPaging();
    final scope = selectedScope.value;
    final filters = appliedFilters;
    final countsKey = _keyFor(text, filters);
    final keyChanged = countsKey != _countsKey;
    // أعداد التبويبات الأخرى تحتاج طلب «الكل» فقط إن تغيّر النص أو الفلاتر.
    final needsCounts = scope != SearchScope.all && keyChanged;

    try {
      // تبويب نوع واحد: الصفحة الأولى بـ `page=1` كي يرسل الخادم `has_more`.
      final scopedFuture = _search(
        text,
        scope,
        filters,
        cancelToken: cancel,
        page: scope == SearchScope.all ? null : 1,
      );
      final countsFuture = needsCounts
          ? _search(
              text,
              SearchScope.all,
              filters,
              cancelToken: cancel,
            ).then<SearchResult?>((r) => r, onError: (Object _) => null)
          : Future<SearchResult?>.value();
      final result = await scopedFuture;
      final all = await countsFuture;

      applyIfCurrent(session, () {
        courses.assignAll(result.courses);
        institutes.assignAll(result.institutes);
        instructors.assignAll(result.instructors);
        totalCourses.value = result.totalCourses;
        totalInstitutes.value = result.totalInstitutes;
        totalInstructors.value = result.totalInstructors;
        _updateScopeCounts(scope, result, all: all, keyChanged: keyChanged);
        _countsKey = countsKey;
        hasMore.value = _hasMoreIn(result, scope);
      });
    } on ApiCancelledException {
      return;
    } catch (e) {
      if (shouldApply(session)) {
        errorMessage.value = userErrorMessage(e);
        _clearResults();
      }
    } finally {
      applyIfCurrent(session, () => isSearching.value = false);
    }
  }

  /// الصفحة التالية لتبويب النوع الحالي، بنفس النص والفلاتر والحد. صفحة واحدة في كل مرة
  /// (الاستضافة تحدّ الاتصالات بقاعدة البيانات)، وتُتجاهل العناصر المكررة إن انزاحت القائمة.
  Future<void> loadMore() async {
    final scope = selectedScope.value;
    if (scope == SearchScope.all || !hasMore.value || isLoadingMore.value || isSearching.value) return;
    final generation = _searchGeneration;
    final cancel = _searchCancel;
    final text = queryText.value.trim();
    final filters = appliedFilters;
    final page = _page + 1;
    isLoadingMore.value = true;
    loadMoreFailed.value = false;
    try {
      final result = await _search(text, scope, filters, cancelToken: cancel, page: page);
      if (generation != _searchGeneration) return;
      _page = page;
      switch (scope) {
        case SearchScope.courses:
          _appendNew(courses, result.courses, (c) => c.id);
        case SearchScope.institutes:
          _appendNew(institutes, result.institutes, (i) => i.id);
        case SearchScope.instructors:
          _appendNew(instructors, result.instructors, (i) => i.id);
        case SearchScope.all:
          break;
      }
      hasMore.value = _hasMoreIn(result, scope);
    } on ApiCancelledException {
      return;
    } catch (_) {
      if (generation == _searchGeneration) loadMoreFailed.value = true;
    } finally {
      if (generation == _searchGeneration) isLoadingMore.value = false;
    }
  }

  static void _appendNew<T>(RxList<T> list, List<T> page, Object Function(T) id) {
    final seen = list.map(id).toSet();
    list.addAll(page.where((item) => seen.add(id(item))));
  }

  /// `has_more` من الخادم؛ إن لم يُرسله فلا تحميل إضافي (خادم أقدم).
  static bool _hasMoreIn(SearchResult result, SearchScope scope) {
    switch (scope) {
      case SearchScope.courses:
        return result.coursesHasMore ?? false;
      case SearchScope.institutes:
        return result.institutesHasMore ?? false;
      case SearchScope.instructors:
        return result.instructorsHasMore ?? false;
      case SearchScope.all:
        return false;
    }
  }

  void _resetPaging() {
    _page = 1;
    hasMore.value = false;
    isLoadingMore.value = false;
    loadMoreFailed.value = false;
  }

  Future<SearchResult> _search(
    String text,
    SearchScope scope,
    SearchFilters filters, {
    CancelToken? cancelToken,
    int? page,
  }) {
    return _searchRepository.search(
      query: text,
      scope: scope,
      limit: _limit,
      page: page,
      categoryId: filters.categoryId,
      cityId: filters.cityId,
      level: filters.level,
      studyType: filters.studyType,
      cancelToken: cancelToken,
    );
  }

  CancelToken? _searchCancel;
  CancelToken? _previewCancel;

  /// بحث أحدث يلغي الطلب السابق على الشبكة (كانت نتيجته تُهمل فقط والخادم يكمل تنفيذه).
  CancelToken _renew(CancelToken? previous) {
    if (previous != null && !previous.isCancelled) previous.cancel('superseded');
    return CancelToken();
  }

  static String _keyFor(String text, SearchFilters f) =>
      [text, f.categoryId ?? '', f.cityId ?? '', f.level ?? '', f.studyType ?? ''].join('|');

  static int _countIn(SearchResult result, SearchScope scope) {
    switch (scope) {
      case SearchScope.all:
        return result.totalCourses + result.totalInstitutes + result.totalInstructors;
      case SearchScope.courses:
        return result.totalCourses;
      case SearchScope.institutes:
        return result.totalInstitutes;
      case SearchScope.instructors:
        return result.totalInstructors;
    }
  }

  static const _typeScopes = [SearchScope.courses, SearchScope.institutes, SearchScope.instructors];

  void _updateScopeCounts(SearchScope scope, SearchResult scoped, {SearchResult? all, required bool keyChanged}) {
    // نص أو فلاتر جديدة: أعداد البحث السابق لم تعد صحيحة حتى لو فشل طلب «الكل».
    final next = keyChanged ? <SearchScope, int>{} : Map<SearchScope, int>.of(scopeCounts);
    if (all != null) {
      for (final type in _typeScopes) {
        next[type] = _countIn(all, type);
      }
    }
    if (scope == SearchScope.all) {
      for (final type in _typeScopes) {
        next[type] = _countIn(scoped, type);
      }
    } else {
      next[scope] = _countIn(scoped, scope);
    }
    next.remove(SearchScope.all);
    if (_typeScopes.every(next.containsKey)) {
      next[SearchScope.all] = _typeScopes.fold(0, (sum, type) => sum + next[type]!);
    }
    scopeCounts.assignAll(next);
  }

  void _clearResults() {
    courses.clear();
    institutes.clear();
    instructors.clear();
    totalCourses.value = 0;
    totalInstitutes.value = 0;
    totalInstructors.value = 0;
    scopeCounts.clear();
    _countsKey = null;
  }

  Future<void> clearRecentSearches() => _recentStorage.clear();

  Future<void> submitSearch() async {
    queryText.value = queryController.text;
    await runSearch(resetPage: true, saveRecent: true);
  }

  void applyFilters({int? cityId, int? categoryId, String? level, String? studyType}) {
    selectedCityId.value = cityId;
    selectedCategoryId.value = categoryId;
    selectedLevel.value = level ?? '';
    selectedStudyType.value = studyType ?? '';
    // كل الفلاتر «الكل» والنص فارغ: المستخدم طلب رؤية كل النتائج.
    browsingAll.value = queryController.text.trim().isEmpty && !hasActiveFilters;
    runSearch(resetPage: true, saveRecent: queryController.text.trim().isNotEmpty);
  }

  void clearFilters() {
    selectedCityId.value = null;
    selectedCategoryId.value = null;
    selectedLevel.value = '';
    selectedStudyType.value = '';
    browsingAll.value = false;
    runSearch(resetPage: true, saveRecent: false);
  }

  /// يزيل فلتراً واحداً (زر ✕ في شريط الفلاتر النشطة) ويعيد البحث.
  void removeFilter(SearchFilterKind kind) {
    switch (kind) {
      case SearchFilterKind.category:
        selectedCategoryId.value = null;
      case SearchFilterKind.city:
        selectedCityId.value = null;
      case SearchFilterKind.level:
        selectedLevel.value = '';
      case SearchFilterKind.studyType:
        selectedStudyType.value = '';
    }
    runSearch(resetPage: true, saveRecent: false);
  }

  /// يحدّث [previewCount] لمسودة ورقة الفلاتر — بتأخير قصير كي لا يُرسل طلب مع كل نقرة.
  void previewFilters(SearchFilters draft) {
    _previewDebounce?.cancel();
    final text = queryController.text.trim();
    // بلا نص ولا فلاتر يُسأل الخادم أيضاً: «عرض N نتيجة» = كل ما في المنصة (كان الزر بلا عدد).
    // المسودة = المطبّق: العدد معروف من آخر بحث، بلا طلب جديد.
    final known = draft == appliedFilters && !isSearching.value ? countFor(selectedScope.value) : null;
    if (known != null) {
      _resetPreview(count: known);
      return;
    }
    beginLoad('preview');
    isPreviewing.value = true;
    _previewDebounce = Timer(const Duration(milliseconds: 300), () => _runPreview(text, draft));
  }

  Future<void> _runPreview(String text, SearchFilters draft) async {
    final session = beginLoad('preview');
    final cancel = _previewCancel = _renew(_previewCancel);
    final scope = selectedScope.value;
    try {
      final result = await _search(text, scope, draft, cancelToken: cancel);
      applyIfCurrent(session, () => previewCount.value = _countIn(result, scope));
    } on ApiCancelledException {
      return;
    } catch (_) {
      if (shouldApply(session)) previewCount.value = null;
    } finally {
      applyIfCurrent(session, () => isPreviewing.value = false);
    }
  }

  /// عند إغلاق الورقة: يُهمل أي عدّ جارٍ.
  void cancelPreview() => _resetPreview();

  void _resetPreview({int? count}) {
    _previewDebounce?.cancel();
    _previewCancel = _renew(_previewCancel);
    beginLoad('preview');
    isPreviewing.value = false;
    previewCount.value = count;
  }

  @override
  void onClose() {
    _debounce?.cancel();
    _previewDebounce?.cancel();
    _searchCancel?.cancel('closed');
    _previewCancel?.cancel('closed');
    queryController.removeListener(_onQueryChanged);
    queryController.dispose();
    super.onClose();
  }
}
