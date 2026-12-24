import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:image_picker/image_picker.dart';

import '../../../core/data/repositories/interest_repository.dart';
import '../../../core/data/repositories/city_repository.dart';
import '../../../core/data/repositories/profile_repository.dart';
import '../../../core/data/repositories/reference_repository.dart';
import '../../../core/locale/locale_request_guard.dart';
import '../../../core/models/app_models.dart';
import '../../../core/models/json_helpers.dart';
import '../../../core/models/student_profile_payload.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/json_parser.dart';
import '../../../core/storage/academic_profile_cache.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/utils/education_level_utils.dart';
import '../../../core/session/session_refresh.dart';
import '../../../core/utils/app_toast.dart';

/// قيم حقول النموذج القابلة للتعديل: ما على الشاشة، أو آخر ما وصل من الخادم.
@immutable
class _FormValues {
  const _FormValues({
    this.firstName = '',
    this.lastName = '',
    this.gender,
    this.birthDate,
    this.cityId,
    this.educationLevel,
    this.universityId,
    this.specializationId,
    this.categoryIds = const [],
  });

  final String firstName;
  final String lastName;
  final String? gender;
  final DateTime? birthDate;
  final int? cityId;
  final String? educationLevel;
  final int? universityId;
  final int? specializationId;
  final List<int> categoryIds;

  /// قيمة كل حقل بترتيب ثابت — تُقارن عنصراً بعنصر لعدّ التغييرات.
  List<String> get snapshot => [
    firstName.trim(),
    lastName.trim(),
    gender ?? '',
    birthDate?.toIso8601String() ?? '',
    '${cityId ?? ''}',
    educationLevel ?? '',
    '${universityId ?? ''}',
    '${specializationId ?? ''}',
    ([...categoryIds]..sort()).join(','),
  ];
}

class ProfileController extends GetxController with LatestLoadGuard {
  ProfileController();

  final ProfileRepository _repository = Get.find();
  final CityRepository _cityRepository = Get.find();
  final ReferenceRepository _referenceRepository = Get.find();
  final InterestRepository _interestRepository = Get.find();
  final TokenStorage _tokenStorage = Get.find();
  final ImagePicker _imagePicker = ImagePicker();

  final firstNameController = TextEditingController();
  final lastNameController = TextEditingController();
  final phoneController = TextEditingController();
  final isSaving = false.obs;
  final listsLoading = false.obs;

  /// تعذّر جلب بيانات الملف من الخادم (والنموذج معبأ مما في الجهاز فقط): يظهر شريط تنبيه مع إعادة المحاولة.
  final profileLoadFailed = false.obs;
  final hasChanges = false.obs;

  /// عدد الحقول التي تغيّرت عن آخر نسخة محفوظة (الصورة حقل واحد) — لشريط الحفظ السفلي.
  final pendingChangesCount = 0.obs;

  /// البريد كما يرسله الخادم — للعرض فقط في قسم الحساب.
  final email = RxnString();
  final saveSucceeded = false.obs;
  final pickedAvatarPath = RxnString();
  final avatarUrl = RxnString();
  final cities = <CityModel>[].obs;
  final universities = <NamedEntity>[].obs;
  final specializations = <NamedEntity>[].obs;
  final categories = <CategoryModel>[].obs;
  final selectedCityId = RxnInt();
  final selectedGender = RxnString();
  final birthDate = Rxn<DateTime>();
  final selectedEducationLevel = RxnString();
  final selectedUniversityId = RxnInt();
  final selectedSpecializationId = RxnInt();
  final selectedCategoryIds = <int>[].obs;

  /// آخر قيم وصلت من الخادم (أو النسخة المحلية): ما يختلف عنها على الشاشة تعديل من المستخدم لم يُحفظ بعد،
  /// وما كان فيها ثم فرغ يُرسَل صراحة. null بعد الخروج.
  _FormValues? _baseline;

  /// يزيد مع كل حفظ ناجح أو خروج: رد تحميل بدأ قبله يحمل بيانات قديمة (أو حساباً آخر) فيُهمَل.
  int _dataVersion = 0;
  final avatarDirty = false.obs;

  static const educationLevels = ['High School', 'Diploma', 'Bachelor', 'Master', 'PhD'];

  /// معاينة الصورة المختارة قبل رفعها — في الذاكرة فقط؛ مسار image_picker مؤقت وقد يحذفه النظام.
  String? get displayAvatarLocalPath => pickedAvatarPath.value;

  String? get displayAvatarUrl => avatarUrl.value ?? _tokenStorage.userAvatarUrl.value;

  Map<String, dynamic>? _cachedProfileUser;

  /// مراقبات «هل تغيّر شيء؟» — تُلغى في onClose كباقي المتحكّمات.
  final _changeWorkers = <Worker>[];

  @override
  void onInit() {
    super.onInit();
    avatarUrl.value = _tokenStorage.userAvatarUrl.value;
    _applySessionSeed();
    // الأساس قبل أي انتظار: ما يُكتب أثناء التحميل الأول يُعرف أنه تعديل فلا يمسحه رد الخادم.
    _baseline = _currentValues();
    firstNameController.addListener(_recomputeHasChanges);
    lastNameController.addListener(_recomputeHasChanges);
    _changeWorkers.addAll([
      ever(selectedGender, (_) => _recomputeHasChanges()),
      ever(birthDate, (_) => _recomputeHasChanges()),
      ever(selectedCityId, (_) => _recomputeHasChanges()),
      ever(selectedEducationLevel, (_) => _recomputeHasChanges()),
      ever(selectedUniversityId, (_) => _recomputeHasChanges()),
      ever(selectedSpecializationId, (_) => _recomputeHasChanges()),
      ever(selectedCategoryIds, (_) => _recomputeHasChanges()),
    ]);
    _bootstrapProfileForm();
  }

  Future<void> _bootstrapProfileForm() async {
    await _mergeCachedUser();
    await Future.wait([loadLists(), loadProfile()]);
  }

  void _applySessionSeed() {
    if (firstNameController.text.isEmpty && lastNameController.text.isEmpty) {
      final name = _tokenStorage.userName.value?.trim();
      if (name != null && name.isNotEmpty) {
        final parts = name.split(RegExp(r'\s+'));
        firstNameController.text = parts.first;
        if (parts.length > 1) {
          lastNameController.text = parts.sublist(1).join(' ');
        }
      }
    }
    if (phoneController.text.isEmpty) {
      phoneController.text = _tokenStorage.userPhone.value ?? '';
    }
  }

  Future<void> loadLists({bool force = false}) async {
    if (listsLoading.value && !force) return;
    if (!force && categories.isNotEmpty && universities.isNotEmpty && specializations.isNotEmpty) {
      return;
    }
    final session = beginLoad();
    listsLoading.value = true;
    try {
      final results = await Future.wait([
        _safeList(_cityRepository.fetchCities()),
        _safeList(_referenceRepository.fetchUniversities()),
        _safeList(_referenceRepository.fetchStudentSpecializations()),
        _safeList(_interestRepository.fetchInterests()),
      ]);

      applyIfCurrent(session, () {
        if (results[0].isNotEmpty) cities.assignAll(results[0] as List<CityModel>);
        if (results[1].isNotEmpty) universities.assignAll(results[1] as List<NamedEntity>);
        if (results[2].isNotEmpty) specializations.assignAll(results[2] as List<NamedEntity>);
        if (results[3].isNotEmpty) categories.assignAll(results[3] as List<CategoryModel>);
      });
      await _mergeCachedUser();
    } on ApiCancelledException {
      return;
    } catch (_) {
      await _mergeCachedUser();
    } finally {
      finishLoad(session, () => listsLoading.value = false);
    }
  }

  Future<void> reloadLocalizedData() async {
    await loadLists(force: true);
    await loadProfile();
  }

  /// فتح صفحة التعديل: تبدأ من القيم المحفوظة، بلا بقايا تعديل من زيارة سابقة، ثم تُحدَّث من الخادم.
  Future<void> openForEdit() async {
    await discardChanges();
    await refreshForEdit();
  }

  /// تحديث من الخادم دون المساس بما عدّله المستخدم ولم يحفظه.
  Future<void> refreshForEdit() async {
    if (_baseline == null) {
      _applySessionSeed();
      _baseline = _currentValues();
    }
    await _mergeCachedUser();
    await Future.wait([loadLists(), loadProfile()]);
  }

  /// يقرأ حقول العرض (الهاتف، البريد، الصورة) من [user]، ويعيد قيم الحقول القابلة للتعديل كما هي على الخادم.
  _FormValues _readUser(Map<String, dynamic> user) {
    phoneController.text = user['phone']?.toString() ?? '';
    final mail = user['email']?.toString().trim() ?? '';
    email.value = mail.isEmpty ? null : mail;
    final remoteAvatar = _repository.extractAvatarUrl(user);
    if (remoteAvatar != null) {
      avatarUrl.value = remoteAvatar;
      _tokenStorage.saveAvatar(url: remoteAvatar);
    }

    final profile = extractNestedStudentProfile(user) ?? <String, dynamic>{};
    return _FormValues(
      firstName: user['first_name']?.toString() ?? '',
      lastName: user['last_name']?.toString() ?? '',
      gender: user['gender']?.toString(),
      // المدينة وتاريخ الميلاد: غيابهما من الرد لا يمسح المعروف.
      cityId: user['city_id'] == null ? _baseline?.cityId : int.tryParse(user['city_id'].toString()),
      birthDate: user['birth_date'] == null ? _baseline?.birthDate : DateTime.tryParse(user['birth_date'].toString()),
      educationLevel: EducationLevelUtils.normalize(
        profile['education_level']?.toString() ?? user['education_level']?.toString(),
      ),
      universityId: JsonHelpers.parseIntOrNull(profile['university_id'] ?? user['university_id']),
      specializationId: JsonHelpers.parseIntOrNull(profile['specialization_id'] ?? user['specialization_id']),
      categoryIds: extractPreferredInterestIds({...profile, ...user}),
    );
  }

  /// [server] يصبح الأساس الجديد، ويُكتب في الحقول التي لم يعدّلها المستخدم فقط. كان رد الخادم المتأخر
  /// يكتب فوق كل الحقول ثم يعدّ النتيجة «محفوظة»، فيضيع ما كُتب أثناء التحميل بلا تنبيه.
  void _mergeServerValues(_FormValues server) {
    final before = _baseline ?? _currentValues();
    final current = _currentValues();
    T pick<T>(T base, T mine, T theirs) => mine == base ? theirs : mine;

    // الاهتمامات قائمة: يُطبَّق ما أضافه المستخدم وما أزاله على قائمة الخادم، لا تحلّ إحداهما محل الأخرى.
    final added = current.categoryIds.where((id) => !before.categoryIds.contains(id));
    final removed = before.categoryIds.where((id) => !current.categoryIds.contains(id)).toSet();

    _baseline = server;
    _writeForm(
      _FormValues(
        firstName: pick(before.firstName.trim(), current.firstName.trim(), server.firstName.trim()),
        lastName: pick(before.lastName.trim(), current.lastName.trim(), server.lastName.trim()),
        gender: pick(before.gender, current.gender, server.gender),
        birthDate: pick(before.birthDate, current.birthDate, server.birthDate),
        cityId: pick(before.cityId, current.cityId, server.cityId),
        educationLevel: pick(before.educationLevel, current.educationLevel, server.educationLevel),
        universityId: pick(before.universityId, current.universityId, server.universityId),
        specializationId: pick(before.specializationId, current.specializationId, server.specializationId),
        categoryIds: {...server.categoryIds.where((id) => !removed.contains(id)), ...added}.toList(),
      ),
    );
  }

  _FormValues _currentValues() => _FormValues(
    firstName: firstNameController.text,
    lastName: lastNameController.text,
    gender: selectedGender.value,
    birthDate: birthDate.value,
    cityId: selectedCityId.value,
    educationLevel: selectedEducationLevel.value,
    universityId: selectedUniversityId.value,
    specializationId: selectedSpecializationId.value,
    categoryIds: selectedCategoryIds.toList(),
  );

  void _writeForm(_FormValues values) {
    _setText(firstNameController, values.firstName);
    _setText(lastNameController, values.lastName);
    selectedGender.value = values.gender;
    birthDate.value = values.birthDate;
    selectedCityId.value = values.cityId;
    selectedEducationLevel.value = values.educationLevel;
    selectedUniversityId.value = values.universityId;
    selectedSpecializationId.value = values.specializationId;
    if (!listEquals(selectedCategoryIds, values.categoryIds)) selectedCategoryIds.assignAll(values.categoryIds);
    _recomputeHasChanges();
  }

  /// نص لم يتغيّر لا يُكتب من جديد: الكتابة تنقل المؤشر من مكانه أثناء الطباعة.
  void _setText(TextEditingController field, String text) {
    if (field.text.trim() != text.trim()) field.text = text;
  }

  Future<void> loadProfile() async {
    final version = _dataVersion;
    try {
      final user = await _repository.fetchFullStudentUser();
      if (version != _dataVersion) return;
      profileLoadFailed.value = false;
      if (user.isNotEmpty) _cachedProfileUser = user;
    } catch (_) {
      if (version != _dataVersion) return;
      // نكمل من الكاش المحلي أدناه، ونُظهر للمستخدم أن البيانات قد لا تكون الأحدث.
      profileLoadFailed.value = true;
    }
    await _mergeCachedUser();
  }

  /// آخر ملف معروف، مع سدّ الحقول الأكاديمية الناقصة فيه من النسخة المحلية.
  Future<void> _mergeCachedUser() async {
    final version = _dataVersion;
    final cached = await _tokenStorage.loadAcademicCache();
    final base = _baseline;
    if (version != _dataVersion || base == null) return;
    final user = _cachedProfileUser;
    _mergeServerValues(_fillAcademicGaps(user == null ? base : _readUser(user), cached));
  }

  _FormValues _fillAcademicGaps(_FormValues values, AcademicProfileCache? cached) {
    if (cached == null || cached.isEmpty) return values;
    final level = values.educationLevel;
    return _FormValues(
      firstName: values.firstName,
      lastName: values.lastName,
      gender: values.gender,
      birthDate: values.birthDate,
      cityId: values.cityId,
      educationLevel: level == null || level.isEmpty ? EducationLevelUtils.normalize(cached.educationLevel) : level,
      universityId: values.universityId ?? cached.universityId,
      specializationId: values.specializationId ?? cached.specializationId,
      categoryIds: values.categoryIds.isEmpty ? cached.preferredCategoryIds : values.categoryIds,
    );
  }

  Future<List<T>> _safeList<T>(Future<List<T>> future) async {
    try {
      return await future;
    } catch (_) {
      return [];
    }
  }

  void _recomputeHasChanges() {
    final baseline = _baseline?.snapshot;
    var count = avatarDirty.value ? 1 : 0;
    if (baseline != null) {
      final current = _currentValues().snapshot;
      for (var i = 0; i < current.length; i++) {
        if (current[i] != baseline[i]) count++;
      }
    }
    pendingChangesCount.value = count;
    hasChanges.value = count > 0;
    // تعديل جديد بعد حفظ ناجح: تعود علامة «تم» زرَّ حفظ. كانت تبقى (والزر معطّل ما دامت ظاهرة)، فيعرض الشريط
    // «تغييرات غير محفوظة» ولا يمكن حفظها إلا بالخروج من الصفحة والعودة.
    if (count > 0) saveSucceeded.value = false;
  }

  Future<void> pickAvatar() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1024,
        maxHeight: 1024,
      );
      if (picked == null) return;
      pickedAvatarPath.value = picked.path;
      avatarDirty.value = true;
      _recomputeHasChanges();
    } catch (_) {
      AppToast.show('error'.tr, 'pick_image_failed'.tr);
    }
  }

  void setGender(String? gender) {
    selectedGender.value = gender;
    _recomputeHasChanges();
  }

  void setEducationLevel(String? level) {
    selectedEducationLevel.value = EducationLevelUtils.normalize(level);
    if (!EducationLevelUtils.requiresUniversityFields(selectedEducationLevel.value)) {
      selectedUniversityId.value = null;
      selectedSpecializationId.value = null;
    }
  }

  bool get requiresUniversityFields => EducationLevelUtils.requiresUniversityFields(selectedEducationLevel.value);

  String? validateProfile() {
    if (requiresUniversityFields) {
      if (selectedUniversityId.value == null) return 'pick_university'.tr;
      if (selectedSpecializationId.value == null) return 'pick_specialization'.tr;
    }
    return null;
  }

  /// الحقول الأكاديمية التي كانت ذات قيمة وصارت فارغة: تُرسَل صراحة (انظر [StudentProfilePayload.clearFields]).
  /// يشمل ذلك الجامعة والتخصص حين يُغيَّر المستوى إلى ما لا يحتاجهما.
  Set<String> _clearedAcademicFields() {
    final level = selectedEducationLevel.value ?? '';
    final university = requiresUniversityFields ? selectedUniversityId.value : null;
    final specialization = requiresUniversityFields ? selectedSpecializationId.value : null;
    return {
      if ((_baseline?.educationLevel ?? '').isNotEmpty && level.isEmpty) 'education_level',
      if (_baseline?.universityId != null && university == null) 'university_id',
      if (_baseline?.specializationId != null && specialization == null) 'specialization_id',
      if ((_baseline?.categoryIds ?? const []).isNotEmpty && selectedCategoryIds.isEmpty) 'preferred_categories',
    };
  }

  /// تراجع عن التعديلات غير المحفوظة: يعيد النموذج إلى آخر ما حُمّل من الخادم (أو النسخة المحلية).
  Future<void> discardChanges() async {
    pickedAvatarPath.value = null;
    avatarDirty.value = false;
    saveSucceeded.value = false;
    final saved = _baseline;
    if (saved != null) _writeForm(saved);
  }

  Future<void> saveProfile() async {
    if (!hasChanges.value) return;
    final validationError = validateProfile();
    if (validationError != null) {
      AppToast.show('alert'.tr, validationError);
      return;
    }

    isSaving.value = true;
    saveSucceeded.value = false;
    final version = _dataVersion;
    String? avatarError;
    try {
      if (avatarDirty.value && pickedAvatarPath.value != null && pickedAvatarPath.value!.isNotEmpty) {
        final path = pickedAvatarPath.value!;
        try {
          final avatarResult = await _repository.uploadAvatarBytes(await XFile(path).readAsBytes());
          final samePhoto = pickedAvatarPath.value == path;
          if (samePhoto) avatarDirty.value = false;
          final remoteAvatar = _repository.extractAvatarUrl(extractProfileUserMap(avatarResult));
          if (remoteAvatar != null) {
            avatarUrl.value = remoteAvatar;
            await _tokenStorage.saveAvatar(url: remoteAvatar);
            if (samePhoto) pickedAvatarPath.value = null;
          }
        } catch (e) {
          // نكمل حفظ البيانات، وتبقى الصورة «غير محفوظة» ليعيد المستخدم المحاولة: كان الفشل يُبتلع ويظهر «تم الحفظ».
          final rejected = e is ApiException && e.statusCode == 422;
          avatarError = rejected ? e.message : 'avatar_upload_retry'.tr;
        }
      }

      final firstName = firstNameController.text.trim();
      final lastName = lastNameController.text.trim();
      final phone = phoneController.text.trim();
      final needsUniversity = requiresUniversityFields;
      // ما أُرسل فعلاً: تعديل يُكتب أثناء انتظار الرد يبقى «غير محفوظ» بعده.
      final sent = _currentValues();
      final result = await _repository.updateProfile(
        StudentProfilePayload(
          firstName: firstName,
          lastName: lastName,
          phone: phone,
          gender: selectedGender.value,
          cityId: selectedCityId.value,
          educationLevel: selectedEducationLevel.value,
          universityId: requiresUniversityFields ? selectedUniversityId.value : null,
          specializationId: requiresUniversityFields ? selectedSpecializationId.value : null,
          preferredCategories: selectedCategoryIds.isEmpty ? null : selectedCategoryIds.toList(),
          birthDate: birthDate.value == null ? null : EducationLevelUtils.formatApiDate(birthDate.value!),
          clearFields: _clearedAcademicFields(),
        ),
      );
      if (version != _dataVersion) return; // خرج من الحساب أثناء الحفظ
      // النسخة المحلية تطابق ما حُفظ (فارغة إن أُفرغت الحقول) قبل أي إعادة تحميل، وإلا أعادت تعبئتها.
      await _repository.saveAcademicSnapshot(
        AcademicProfileCache(
          educationLevel: sent.educationLevel,
          universityId: needsUniversity ? sent.universityId : null,
          specializationId: needsUniversity ? sent.specializationId : null,
          preferredCategoryIds: sent.categoryIds,
        ),
      );
      _dataVersion++;
      _baseline = sent;
      final merged = mergeProfileUserData(result);
      if (merged.isNotEmpty) {
        _cachedProfileUser = merged;
        _mergeServerValues(_readUser(merged));
      }
      await _repository.syncProfileToSession(
        firstName: merged['first_name']?.toString() ?? firstName,
        lastName: merged['last_name']?.toString() ?? lastName,
        phone: merged['phone']?.toString() ?? phone,
        avatarUrl: _repository.extractAvatarUrl(merged) ?? avatarUrl.value,
      );
      try {
        final freshUser = await _repository.fetchFullStudentUser();
        if (freshUser.isNotEmpty) {
          _cachedProfileUser = freshUser;
          _mergeServerValues(_readUser(freshUser));
          await _repository.syncProfileToSession(
            firstName: freshUser['first_name']?.toString(),
            lastName: freshUser['last_name']?.toString(),
            phone: freshUser['phone']?.toString(),
            avatarUrl: _repository.extractAvatarUrl(freshUser) ?? avatarUrl.value,
          );
        }
      } catch (_) {}

      _recomputeHasChanges();
      saveSucceeded.value = !hasChanges.value;
      if (avatarError == null) {
        _showSavedSnack();
      } else {
        AppToast.show('avatar_upload_failed'.tr, avatarError, kind: ToastKind.warning);
      }
      // تبقى الصفحة مفتوحة لمتابعة التعديل (كانت تُغلق وحدها بعد 0.7 ثانية)؛ الرجوع بيد المستخدم، وبلا
      // تغييرات معلّقة لا يُسأل عن شيء.
      await SessionRefresh.afterProfileSaved();
    } on ApiException catch (e) {
      AppToast.show('error'.tr, e.message);
    } catch (_) {
      AppToast.show('error'.tr, 'save_profile_failed'.tr);
    } finally {
      isSaving.value = false;
    }
  }

  void _showSavedSnack() {
    AppToast.show('profile_saved'.tr, 'profile_changes_saved'.tr, kind: ToastKind.success);
  }

  void toggleCategoryId(int id) {
    if (selectedCategoryIds.contains(id)) {
      selectedCategoryIds.remove(id);
    } else {
      selectedCategoryIds.add(id);
    }
    _recomputeHasChanges();
  }

  void setCategoryIds(List<int> ids) {
    selectedCategoryIds.assignAll(ids.where((id) => id > 0).toSet().toList());
    _recomputeHasChanges();
  }

  String educationLevelLabel(String value) => EducationLevelUtils.label(value);

  /// البريد من آخر تحميل للملف الشخصي (فارغ إن لم يُحمَّل بعد).
  String get currentEmail => _cachedProfileUser?['email']?.toString().trim() ?? '';

  static void ensureRegistered() {
    if (!Get.isRegistered<ProfileController>()) {
      Get.lazyPut<ProfileController>(() => ProfileController(), fenix: true);
    }
  }

  void clearForLogout() {
    _cachedProfileUser = null;
    _baseline = null;
    _dataVersion++;
    firstNameController.clear();
    lastNameController.clear();
    phoneController.clear();
    avatarUrl.value = null;
    pickedAvatarPath.value = null;
    avatarDirty.value = false;
    hasChanges.value = false;
    pendingChangesCount.value = 0;
    email.value = null;
    saveSucceeded.value = false;
    selectedCityId.value = null;
    selectedGender.value = null;
    birthDate.value = null;
    selectedEducationLevel.value = null;
    selectedUniversityId.value = null;
    selectedSpecializationId.value = null;
    selectedCategoryIds.clear();
  }

  @override
  void onClose() {
    for (final worker in _changeWorkers) {
      worker.dispose();
    }
    firstNameController.removeListener(_recomputeHasChanges);
    lastNameController.removeListener(_recomputeHasChanges);
    firstNameController.dispose();
    lastNameController.dispose();
    phoneController.dispose();
    super.onClose();
  }
}
