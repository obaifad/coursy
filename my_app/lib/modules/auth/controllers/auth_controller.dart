import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/config/app_flags.dart';
import '../../../core/data/repositories/auth_repository.dart';
import '../../../core/data/repositories/interest_repository.dart';
import '../../../core/data/repositories/city_repository.dart';
import '../../../core/data/repositories/profile_repository.dart';
import '../../../core/data/repositories/reference_repository.dart';
import '../../../core/locale/locale_request_guard.dart';
import '../../../core/models/app_models.dart';
import '../../../core/models/register_payload.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/session/session_refresh.dart';
import '../../../core/storage/email_verification_prompt.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/utils/education_level_utils.dart';
import '../../../routes/app_routes.dart';
import '../../../core/utils/app_toast.dart';

class AuthController extends GetxController {
  /// صفحتا الدخول والتسجيل تتشاركان هذا المتحكّم وتستبدل إحداهما الأخرى (offNamed / offAllNamed).
  /// لو رُبط بالصفحة التي أنشأته (lazyPut) لحذفه GetX مع حقوله عند استبدالها، والصفحة الجديدة ما زالت
  /// تستخدمه («AuthController not found» عند أول إعادة بناء). لذا يبقى مسجّلاً؛ وتُمسح كلمات المرور بعد
  /// نجاح الدخول وكل الحقول عند تسجيل الخروج.
  static void ensureRegistered() {
    if (!Get.isRegistered<AuthController>()) Get.put(AuthController(), permanent: true);
  }

  final AuthRepository _authRepository = Get.find();
  final CityRepository _cityRepository = Get.find();
  final InterestRepository _interestRepository = Get.find();
  final ReferenceRepository _referenceRepository = Get.find();

  static const educationLevels = ['High School', 'Diploma', 'Bachelor', 'Master', 'PhD'];

  /// حقل دخول واحد: بريد إلكتروني أو رقم هاتف.
  final loginIdController = TextEditingController();
  final passwordController = TextEditingController();

  final firstNameController = TextEditingController();
  final lastNameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final registerPasswordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  final isLoading = false.obs;
  final hidePassword = true.obs;
  final hideRegisterPassword = true.obs;
  final hideConfirmPassword = true.obs;
  final errorMessage = RxnString();
  final registerStepError = RxnString();
  final registerFieldErrors = <String, String>{}.obs;

  final registerStep = 0.obs;
  final cities = <CityModel>[].obs;
  final citiesLoading = false.obs;
  final citiesError = RxnString();
  final referencesLoading = false.obs;
  final referencesError = RxnString();
  final categoriesLoading = false.obs;
  final categoriesError = RxnString();
  final selectedCityId = RxnInt();
  final selectedGender = RxnString();
  final birthDate = Rxn<DateTime>();
  final universities = <NamedEntity>[].obs;
  final specializations = <NamedEntity>[].obs;
  final categories = <CategoryModel>[].obs;
  final selectedEducationLevel = RxnString();
  final selectedUniversityId = RxnInt();
  final selectedSpecializationId = RxnInt();
  final selectedCategoryIds = <int>[].obs;

  final isAdvancingStep = false.obs;
  final isSubmittingRegister = false.obs;

  /// الموافقة على شروط الاستخدام وسياسة الخصوصية — شرط لإنشاء الحساب (والتقييمات محتوى ينشره المستخدم).
  final acceptedTerms = false.obs;
  final registerReferenceReady = false.obs;
  final registerStep1Validated = false.obs;
  final registerStep0Validated = false.obs;

  /// نص مكتوب في حقل تاريخ الميلاد لا يُقرأ كتاريخ صحيح (الحقل يعيد null فلا يُعرف من [birthDate]).
  bool birthDateInvalid = false;

  /// وصلت الجامعات والاختصاصات من الخادم (ولو فارغة) — لا فشل ولا تحميل جارٍ.
  bool _referencesLoaded = false;

  int _citiesLoadId = 0;
  int _referencesLoadId = 0;
  int _categoriesLoadId = 0;

  LocaleRequestGuard get _localeGuard => Get.find<LocaleRequestGuard>();

  bool _loadStillCurrent(int loadId, int counter, int localeGen) =>
      loadId == counter && _localeGuard.isCurrent(localeGen);

  @override
  void onInit() {
    super.onInit();
    _onEdited(firstNameController, () => clearRegisterFieldError('firstName'));
    _onEdited(lastNameController, () => clearRegisterFieldError('lastName'));
    _onEdited(emailController, () {
      registerStep0Validated.value = false;
      clearRegisterFieldError('email');
    });
    _onEdited(phoneController, () {
      registerStep0Validated.value = false;
      clearRegisterFieldError('phone');
    });
    _onEdited(registerPasswordController, () {
      registerStep1Validated.value = false;
      clearRegisterFieldError('password');
      // «غير متطابق» قد يزول بتعديل كلمة المرور نفسها؛ «أكد كلمة المرور» يبقى حتى يُكتب التأكيد.
      if (confirmPasswordController.text.isNotEmpty) clearRegisterFieldError('confirmPassword');
    });
    _onEdited(confirmPasswordController, () {
      registerStep1Validated.value = false;
      clearRegisterFieldError('confirmPassword');
    });
  }

  /// [onEdited] عند تغيّر النص فقط: مستمع الحقل يُستدعى أيضاً لمجرد لمسه أو تحريك المؤشر.
  void _onEdited(TextEditingController field, VoidCallback onEdited) {
    var last = field.text;
    field.addListener(() {
      if (field.text == last) return;
      last = field.text;
      onEdited();
    });
  }

  /// تحميل قوائم التسجيل عند فتح الشاشة فقط — لا يُستدعى عند الدخول.
  Future<void> prepareRegisterReferenceData({bool force = false}) async {
    if (registerReferenceReady.value && !force) return;
    await Future.wait([loadCities(force: force), loadReferences(force: force), loadCategories(force: force)]);
    registerReferenceReady.value = cities.isNotEmpty && universities.isNotEmpty && categories.isNotEmpty;
  }

  Future<void> loadCities({bool force = false}) async {
    if (citiesLoading.value && !force) return;
    final loadId = ++_citiesLoadId;
    final localeGen = _localeGuard.capture();
    citiesLoading.value = true;
    citiesError.value = null;
    try {
      final fresh = await _cityRepository.fetchCities();
      if (_loadStillCurrent(loadId, _citiesLoadId, localeGen)) {
        cities.assignAll(fresh);
      }
    } on ApiCancelledException {
      return;
    } catch (e) {
      if (!_loadStillCurrent(loadId, _citiesLoadId, localeGen)) return;
      cities.clear();
      citiesError.value = e is ApiException ? e.message : 'connection_error'.tr;
    } finally {
      if (loadId == _citiesLoadId) citiesLoading.value = false;
    }
  }

  Future<void> loadReferences({bool force = false}) async {
    if (referencesLoading.value && !force) return;
    final loadId = ++_referencesLoadId;
    final localeGen = _localeGuard.capture();
    referencesLoading.value = true;
    referencesError.value = null;
    _referencesLoaded = false;
    try {
      final results = await Future.wait([
        _referenceRepository.fetchUniversities(),
        _referenceRepository.fetchStudentSpecializations(),
      ]);
      if (_loadStillCurrent(loadId, _referencesLoadId, localeGen)) {
        universities.assignAll(results[0]);
        specializations.assignAll(results[1]);
        _referencesLoaded = true;
      }
    } on ApiCancelledException {
      return;
    } catch (e) {
      if (!_loadStillCurrent(loadId, _referencesLoadId, localeGen)) return;
      universities.clear();
      specializations.clear();
      referencesError.value = e is ApiException ? e.message : 'connection_error'.tr;
    } finally {
      if (loadId == _referencesLoadId) referencesLoading.value = false;
    }
  }

  Future<void> loadCategories({bool force = false}) async {
    if (categoriesLoading.value && !force) return;
    final loadId = ++_categoriesLoadId;
    final localeGen = _localeGuard.capture();
    categoriesLoading.value = true;
    categoriesError.value = null;
    try {
      final fresh = await _fetchAllInterestsWithRetry();
      if (_loadStillCurrent(loadId, _categoriesLoadId, localeGen)) {
        categories.assignAll(fresh);
        if (kDebugMode) {
          debugPrint('[Register] loaded ${fresh.length} interest tags');
        }
      }
    } on ApiCancelledException {
      return;
    } catch (e) {
      if (!_loadStillCurrent(loadId, _categoriesLoadId, localeGen)) return;
      categories.clear();
      categoriesError.value = e is ApiException ? e.message : 'connection_error'.tr;
    } finally {
      if (loadId == _categoriesLoadId) categoriesLoading.value = false;
    }
  }

  Future<List<CategoryModel>> _fetchAllInterestsWithRetry() async {
    try {
      return await _interestRepository.fetchInterests();
    } on ApiException catch (e) {
      if (!e.message.contains('Incomplete paginated fetch')) rethrow;
      return _interestRepository.fetchInterests();
    }
  }

  Future<void> reloadLocalizedData() async {
    await Future.wait([loadCities(force: true), loadReferences(force: true), loadCategories(force: true)]);
  }

  void setCity(int? id) {
    selectedCityId.value = id;
    clearRegisterFieldError('city');
  }

  void setGender(String? gender) {
    selectedGender.value = gender;
    clearRegisterFieldError('gender');
  }

  void setBirthDate(DateTime? date) {
    birthDate.value = date;
    clearRegisterFieldError('birthDate');
  }

  void setUniversity(int? id) {
    selectedUniversityId.value = id;
    clearRegisterFieldError('university');
  }

  void setSpecialization(int? id) {
    selectedSpecializationId.value = id;
    clearRegisterFieldError('specialization');
  }

  void setAcceptedTerms(bool accepted) {
    acceptedTerms.value = accepted;
    clearRegisterFieldError('terms');
  }

  void setEducationLevel(String? level) {
    selectedEducationLevel.value = EducationLevelUtils.normalize(level);
    clearRegisterFieldError('educationLevel');
    if (!EducationLevelUtils.requiresUniversityFields(selectedEducationLevel.value)) {
      setUniversity(null);
      setSpecialization(null);
    }
  }

  bool get requiresUniversityFields => EducationLevelUtils.requiresUniversityFields(selectedEducationLevel.value);

  void setCategoryIds(List<int> ids) {
    selectedCategoryIds.assignAll(ids.where((id) => id > 0).toSet().toList());
    clearRegisterFieldError('interests');
  }

  void toggleCategoryId(int id) {
    if (selectedCategoryIds.contains(id)) {
      selectedCategoryIds.remove(id);
    } else {
      selectedCategoryIds.add(id);
    }
  }

  Future<void> login() async {
    final loginId = loginIdController.text.trim();
    final pass = passwordController.text;

    if (loginId.isEmpty || pass.isEmpty) {
      AppToast.show('alert'.tr, 'enter_login_password'.tr);
      return;
    }
    if (loginId.contains('@') ? !_isValidEmail(loginId) : !_looksLikePhone(loginId)) {
      AppToast.show('alert'.tr, 'enter_valid_login'.tr);
      return;
    }

    isLoading.value = true;
    errorMessage.value = null;
    try {
      await _authRepository.login(login: loginId, password: pass);
      await _afterAuthSuccess();
      await _openPendingEmailVerification(loginId);
    } on ApiException catch (e) {
      errorMessage.value = e.message;
      AppToast.show('login_failed'.tr, e.message, kind: ToastKind.error);
    } catch (_) {
      final msg = kIsWeb ? 'web_cors_hint'.tr : 'connection_error'.tr;
      errorMessage.value = msg;
      AppToast.show('error'.tr, msg);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _afterAuthSuccess() async {
    if (Get.isRegistered<ProfileRepository>()) {
      try {
        await Get.find<ProfileRepository>().fetchMe();
      } catch (_) {}
    }
    // حساب ينتظر رمز التحقق: المزامنة بعد نجاح الرمز (AccountVerificationController). فشلها هنا كان سيُبقي
    // المستخدم في نموذج التسجيل وحسابه أُنشئ فعلاً.
    if (!AppNavigation.verificationPending) await SessionRefresh.onLoginSuccess();
    // المتحكّم يبقى بعد الدخول — لا نُبقي كلمات المرور في الذاكرة.
    passwordController.clear();
    registerPasswordController.clear();
    confirmPasswordController.clear();
    AppNavigation.goToRoot(tab: 2);
  }

  /// أول تسجيل دخول بعد إنشاء حساب لم يُسجَّل دخوله تلقائياً: تُعرض شاشة تأكيد البريد مرة واحدة
  /// (مع «تخطي الآن») إن كان البريد ما زال غير مؤكد.
  Future<void> _openPendingEmailVerification(String loginId) async {
    if (!AppFlags.emailVerificationEnabled || AppNavigation.verificationPending) return;
    if (!await EmailVerificationPrompt.takeFor(loginId)) return;
    if (!Get.isRegistered<TokenStorage>() || Get.find<TokenStorage>().emailVerified.value != false) return;
    unawaited(Get.toNamed(AppRoutes.emailVerification, arguments: {'email': loginId, 'fromRegister': true}));
  }

  void clearRegisterValidation() {
    registerStepError.value = null;
    registerFieldErrors.clear();
  }

  Future<void> nextRegisterStep() async {
    if (isAdvancingStep.value) return;
    registerStepError.value = null;

    final step = registerStep.value;
    final fieldErrors = _collectRegisterStepErrors(step);
    if (!_applyRegisterFieldErrors(fieldErrors)) return;

    isAdvancingStep.value = true;
    try {
      if (step == 0) {
        // رقم أو بريد مستخدم يظهر هنا تحت حقله، لا بعد إكمال كل الخطوات (والإرسال النهائي يفحص مجدداً).
        final phone = phoneController.text;
        final email = emailController.text;
        final taken = await _authRepository.checkRegisterIdentity(phone: phone, email: email);
        // عُدّل الحقل أثناء الفحص: النتيجة لا تخص القيمة الحالية.
        if (phoneController.text != phone || emailController.text != email) return;
        if (!_applyRegisterFieldErrors(taken)) return;
        registerStep0Validated.value = true;
      } else if (step == 1) {
        registerStep1Validated.value = true;
      }

      if (step < 2) {
        registerStep.value++;
        if (registerStep.value == 2) {
          prepareRegisterReferenceData(force: true);
        }
      }
    } on ApiException catch (e) {
      _showRegisterStepError(e.message);
    } catch (_) {
      _showRegisterStepError('connection_error'.tr);
    } finally {
      isAdvancingStep.value = false;
    }
  }

  void previousRegisterStep() {
    clearRegisterValidation();
    birthDateInvalid = false;
    if (registerStep.value > 0) {
      registerStep.value--;
    } else {
      Get.back();
    }
  }

  Future<void> submitRegister() async {
    registerStepError.value = null;

    final step2Errors = _collectRegisterStepErrors(2);
    if (!acceptedTerms.value) step2Errors['terms'] = 'terms_required'.tr;
    if (!_applyRegisterFieldErrors(step2Errors)) return;

    isSubmittingRegister.value = true;
    try {
      final phone = phoneController.text.trim();
      final payload = RegisterPayload(
        firstName: firstNameController.text.trim(),
        lastName: lastNameController.text.trim(),
        email: emailController.text.trim(),
        phone: phone,
        password: registerPasswordController.text,
        passwordConfirmation: confirmPasswordController.text,
        cityId: selectedCityId.value,
        gender: selectedGender.value,
        birthDate: birthDate.value != null ? formatBirthDate(birthDate.value!) : null,
        educationLevel: selectedEducationLevel.value,
        universityId: requiresUniversityFields ? selectedUniversityId.value : null,
        specializationId: requiresUniversityFields ? selectedSpecializationId.value : null,
        preferredCategories: selectedCategoryIds.isEmpty ? null : selectedCategoryIds.toList(),
        deviceName: GetPlatform.isAndroid
            ? 'android'
            : GetPlatform.isIOS
            ? 'ios'
            : GetPlatform.isWindows
            ? 'windows'
            : 'flutter',
      );

      final autoLoggedIn = await _authRepository.register(payload);
      if (autoLoggedIn) {
        await Get.find<ProfileRepository>().syncAcademicAfterRegister(
          educationLevel: payload.educationLevel,
          universityId: payload.universityId,
          specializationId: payload.specializationId,
          preferredCategories: payload.preferredCategories,
        );
        // حساب جديد غير مؤكد: goToRoot يفتح شاشة التحقق الإجباري بدل الرئيسية.
        await _afterAuthSuccess();
        return;
      }

      Get.offAllNamed(AppRoutes.login);
      final registeredEmail = emailController.text.trim();
      if (AppFlags.emailVerificationEnabled) await EmailVerificationPrompt.remember(registeredEmail);
      loginIdController.text = registeredEmail.isNotEmpty ? registeredEmail : phone;
      registerPasswordController.clear();
      confirmPasswordController.clear();
      AppToast.show('register_done'.tr, 'register_login_hint'.tr, kind: ToastKind.success);
    } on ApiException catch (e) {
      _applyApiRegisterErrors(e);
      if (registerFieldErrors.isEmpty) {
        AppToast.show('register_failed'.tr, e.message, kind: ToastKind.error);
      }
    } catch (_) {
      _showRegisterStepError('connection_error'.tr);
      AppToast.show('error'.tr, 'connection_error'.tr);
    } finally {
      isSubmittingRegister.value = false;
    }
  }

  Map<String, String> _collectRegisterStepErrors(int step) {
    final errors = <String, String>{};

    switch (step) {
      case 0:
        if (firstNameController.text.trim().isEmpty) {
          errors['firstName'] = 'enter_first_name'.tr;
        }
        if (lastNameController.text.trim().isEmpty) {
          errors['lastName'] = 'enter_last_name'.tr;
        }
        final email = emailController.text.trim();
        // البريد اختياري؛ إن كُتب يجب أن يكون صحيحاً.
        if (email.isNotEmpty && !_isValidEmail(email)) {
          errors['email'] = 'enter_valid_email'.tr;
        }
        final phone = phoneController.text.trim();
        if (!_isValidSyrianMobile(phone)) {
          errors['phone'] = 'enter_valid_phone'.tr;
        }
        break;
      case 1:
        final password = registerPasswordController.text;
        final confirm = confirmPasswordController.text;
        if (password.isEmpty) {
          errors['password'] = 'enter_password'.tr;
        } else {
          final passwordError = _passwordValidationError(password);
          if (passwordError != null) errors['password'] = passwordError;
        }
        if (confirm.isEmpty) {
          errors['confirmPassword'] = 'confirm_password_required'.tr;
        } else if (password != confirm) {
          errors['confirmPassword'] = 'password_mismatch'.tr;
        }
        // الجنس وتاريخ الميلاد اختياريان؛ إن اختير التاريخ يجب أن يكون منطقياً.
        final birth = birthDate.value;
        if (birthDateInvalid || (birth != null && !_isValidBirthDate(birth))) {
          errors['birthDate'] = 'pick_valid_birth_date'.tr;
        }
        break;
      case 2:
        // قائمة فارغة (لا بيانات في الخادم بعد) أو فشل تحميلها لا يجوز أن يمنع إنشاء الحساب:
        // الحقل إجباري فقط حين توجد خيارات يمكن اختيارها. الخادم نفسه لا يشترط المدينة.
        if ((cities.isNotEmpty || citiesLoading.value) && selectedCityId.value == null) {
          errors['city'] = 'pick_city_validation'.tr;
        }
        // الجامعة والاختصاص إجباريان من البكالوريوس فما فوق (كتعديل الملف الشخصي). فشل تحميلهما لا يعفي
        // منهما: الشاشة تعرض «إعادة المحاولة». وحدها قائمة أكّد الخادم أنها فارغة لا يُشترط الاختيار منها.
        if (requiresUniversityFields) {
          if ((universities.isNotEmpty || !_referencesLoaded) && selectedUniversityId.value == null) {
            errors['university'] = 'pick_university'.tr;
          }
          if ((specializations.isNotEmpty || !_referencesLoaded) && selectedSpecializationId.value == null) {
            errors['specialization'] = 'pick_specialization'.tr;
          }
        }
        break;
    }

    return errors;
  }

  /// يزيل خطأ [field] فور تعديله. الشريط الأعلى يتبعه: يعرض خطأً باقياً أو يختفي.
  void clearRegisterFieldError(String field) {
    final removed = registerFieldErrors.remove(field);
    if (removed == null || registerStepError.value != removed) return;
    registerStepError.value = registerFieldErrors.isEmpty ? null : registerFieldErrors.values.first;
  }

  bool _applyRegisterFieldErrors(Map<String, String> errors) {
    if (errors.isEmpty) return true;
    registerFieldErrors.assignAll(errors);
    registerStepError.value = errors.values.first;
    return false;
  }

  void _showRegisterStepError(String message) {
    registerStepError.value = message;
    AppToast.show('alert'.tr, message);
  }

  void _applyApiRegisterErrors(ApiException e) {
    final apiFields = e.fieldErrors ?? {};
    if (apiFields.isEmpty) {
      final msg = e.message.toLowerCase();
      if (msg.contains('email')) {
        _applyRegisterFieldErrors({'email': e.message});
        registerStep.value = 0;
        registerStep0Validated.value = false;
        return;
      }
      if (msg.contains('phone')) {
        _applyRegisterFieldErrors({'phone': e.message});
        registerStep.value = 0;
        registerStep0Validated.value = false;
        return;
      }
      if (msg.contains('password')) {
        _applyRegisterFieldErrors({'password': e.message});
        registerStep.value = 1;
        registerStep1Validated.value = false;
        return;
      }
      if (msg.contains('preferred_tags') || msg.contains('preferred_categories') || msg.contains('tag_ids')) {
        _applyRegisterFieldErrors({'interests': e.message});
        registerStep.value = 2;
        return;
      }
      _showRegisterStepError(e.message);
      return;
    }

    final mapped = <String, String>{};
    for (final entry in apiFields.entries) {
      mapped[_mapApiFieldKey(entry.key)] = entry.value;
    }
    _applyRegisterFieldErrors(mapped);

    // إلى أول خطوة فيها حقل مرفوض، ليظهر الخطأ تحت حقله.
    if (mapped.keys.any(_stepZeroFields.contains)) {
      registerStep.value = 0;
      registerStep0Validated.value = false;
    } else if (mapped.keys.any(_stepOneFields.contains)) {
      registerStep.value = 1;
      registerStep1Validated.value = false;
    }
  }

  static const _stepZeroFields = {'firstName', 'lastName', 'email', 'phone'};
  static const _stepOneFields = {'password', 'confirmPassword', 'gender', 'birthDate'};

  String _mapApiFieldKey(String key) {
    if (key.startsWith('preferred_tags') ||
        key.startsWith('preferred_tag_ids') ||
        key.startsWith('tag_ids') ||
        key.startsWith('preferred_categories') ||
        key.startsWith('preferred_category_ids') ||
        key.startsWith('category_ids')) {
      return 'interests';
    }
    switch (key) {
      case 'first_name':
        return 'firstName';
      case 'last_name':
        return 'lastName';
      case 'password_confirmation':
        return 'confirmPassword';
      case 'city_id':
        return 'city';
      case 'university_id':
        return 'university';
      case 'specialization_id':
        return 'specialization';
      case 'birth_date':
        return 'birthDate';
      case 'education_level':
        return 'educationLevel';
      default:
        return key;
    }
  }

  /// الشرط الوحيد: 6 خانات على الأقل، بأي أحرف أو أرقام أو رموز.
  static const minPasswordLength = 6;

  String? _passwordValidationError(String password) {
    return password.length < minPasswordLength ? 'password_min_6'.tr : null;
  }

  bool _isValidEmail(String email) {
    return RegExp(r'^[\w.+-]+@[\w.-]+\.[A-Za-z]{2,}$').hasMatch(email);
  }

  bool _isValidBirthDate(DateTime date) {
    final now = DateTime.now();
    final minDate = DateTime(now.year - 100);
    final maxDate = DateTime(now.year - 10, now.month, now.day);
    return !date.isBefore(minDate) && !date.isAfter(maxDate);
  }

  static String formatBirthDate(DateTime d) => EducationLevelUtils.formatApiDate(d);

  /// صيغة هاتف مرنة للدخول: الخادم يقبل 09… و+963… و00963… مع مسافات أو شرطات.
  bool _looksLikePhone(String value) => looksLikePhone(value);

  static bool looksLikePhone(String value) {
    final compact = value.replaceAll(RegExp(r'[\s\-()]'), '');
    return RegExp(r'^\+?\d{9,15}$').hasMatch(compact);
  }

  bool _isValidSyrianMobile(String phone) {
    return RegExp(r'^09\d{8}$').hasMatch(phone);
  }

  double get registerProgress => (registerStep.value + 1) / 3;

  String educationLevelLabel(String value) => EducationLevelUtils.label(value);

  void resetAfterLogout() {
    // حساب آخر قد يستخدم الجهاز نفسه: لا نُبقي بياناته في نماذج الدخول والتسجيل.
    for (final field in [
      loginIdController,
      passwordController,
      firstNameController,
      lastNameController,
      emailController,
      phoneController,
      registerPasswordController,
      confirmPasswordController,
    ]) {
      field.clear();
    }
    selectedCityId.value = null;
    selectedGender.value = null;
    birthDate.value = null;
    birthDateInvalid = false;
    selectedEducationLevel.value = null;
    selectedUniversityId.value = null;
    selectedSpecializationId.value = null;
    selectedCategoryIds.clear();
    acceptedTerms.value = false;
    errorMessage.value = null;
    registerStepError.value = null;
    registerFieldErrors.clear();
    registerStep.value = 0;
    registerStep0Validated.value = false;
    registerStep1Validated.value = false;
    isLoading.value = false;
    isAdvancingStep.value = false;
  }

  @override
  void onClose() {
    loginIdController.dispose();
    passwordController.dispose();
    firstNameController.dispose();
    lastNameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    registerPasswordController.dispose();
    confirmPasswordController.dispose();
    super.onClose();
  }
}
