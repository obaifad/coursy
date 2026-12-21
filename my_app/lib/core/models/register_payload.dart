/// بيانات إنشاء حساب طالب — مطابقة لـ `/api/student/register` و`student_profile`.
///
/// لا `role` ولا `is_active`: نوع الحساب وتفعيله قرار الخادم، وإرسالهما من التطبيق يدعو لتجاوزهما.
class RegisterPayload {
  RegisterPayload({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.password,
    required this.passwordConfirmation,
    this.cityId,
    this.phone,
    this.gender,
    this.birthDate,
    this.deviceName = 'flutter',
    this.educationLevel,
    this.universityId,
    this.specializationId,
    this.preferredCategories,
  });

  final String firstName;
  final String lastName;

  /// اختياري: الهاتف هو المعرّف الأساسي. فارغ = لا يُرسل للخادم (`email` nullable هناك).
  final String email;
  final String password;
  final String passwordConfirmation;

  /// اختياري في الخادم؛ يُرسل فقط إن اختار الطالب مدينة (قد لا تكون في الخادم مدن بعد).
  final int? cityId;
  final String? phone;
  final String? gender;
  final String? birthDate;
  final String deviceName;
  final String? educationLevel;
  final int? universityId;
  final int? specializationId;
  final List<int>? preferredCategories;

  String get fullName => '$firstName $lastName'.trim();

  Map<String, dynamic>? _studentProfileJson() {
    final categories = preferredCategories;
    final hasCategories = categories != null && categories.isNotEmpty;
    final hasEducation = educationLevel != null && educationLevel!.isNotEmpty;
    final hasUniversity = universityId != null;
    final hasSpecialization = specializationId != null;

    if (!hasEducation && !hasUniversity && !hasSpecialization && !hasCategories) {
      return null;
    }

    return {
      if (hasEducation) 'education_level': educationLevel,
      if (hasUniversity) 'university_id': universityId,
      if (hasSpecialization) 'specialization_id': specializationId,
      if (hasCategories) 'preferred_categories': categories,
    };
  }

  Map<String, dynamic> toJson() {
    final studentProfile = _studentProfileJson();
    final categories = preferredCategories;

    return {
      'first_name': firstName,
      'last_name': lastName,
      if (email.trim().isNotEmpty) 'email': email.trim(),
      'password': password,
      'password_confirmation': passwordConfirmation,
      if (cityId != null) 'city_id': cityId,
      'device_name': deviceName,
      if (phone != null && phone!.isNotEmpty) 'phone': phone,
      if (gender != null && gender!.isNotEmpty) 'gender': gender,
      if (birthDate != null && birthDate!.isNotEmpty) 'birth_date': birthDate,
      if (educationLevel != null && educationLevel!.isNotEmpty) 'education_level': educationLevel,
      if (universityId != null) 'university_id': universityId,
      if (specializationId != null) 'specialization_id': specializationId,
      if (categories != null && categories.isNotEmpty) 'preferred_categories': categories,
      if (studentProfile != null) 'student_profile': studentProfile,
    };
  }
}
