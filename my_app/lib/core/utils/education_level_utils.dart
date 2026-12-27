import 'package:get/get.dart';

/// مرحلة الدراسة كما يخزّنها الخادم في `education_level` (وأي قيمة أخرى يرفضها بـ 422).
abstract final class EducationLevelUtils {
  static const primary = 'primary';
  static const preparatory = 'preparatory';
  static const secondary = 'secondary';
  static const university = 'university';
  static const graduate = 'graduate';

  /// خيارات التسجيل وتعديل الملف الشخصي، من الأصغر إلى الأكبر.
  static const levels = [primary, preparatory, secondary, university, graduate];

  /// قيم النسخ السابقة (حتى 1.0.3)، وقد تبقى محفوظة على الجهاز، وما يقابلها كما حوّلها الخادم.
  static const _legacy = {
    'high school': secondary,
    'diploma': university,
    'bachelor': university,
    'master': graduate,
    'phd': graduate,
  };

  /// الجامعة والاختصاص يظهران لهاتين المرحلتين فقط، وهما اختياريان.
  static bool showsUniversityFields(String? level) {
    final value = normalize(level);
    return value == university || value == graduate;
  }

  /// يوحّد القيمة القادمة من الـ API أو من النسخة المحلية. قيمة لا يعرفها التطبيق تبقى كما هي، فلا تضيع عند الحفظ.
  static String? normalize(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final value = raw.trim();
    final key = value.toLowerCase().replaceAll('_', ' ').replaceAll('-', ' ');
    if (levels.contains(key)) return key;
    return _legacy[key] ?? value;
  }

  /// النص المترجم للمرحلة (مشترك بين التسجيل وتعديل الملف الشخصي).
  static String label(String value) {
    final level = normalize(value);
    return levels.contains(level) ? 'edu_$level'.tr : value;
  }

  /// تاريخ الميلاد بصيغة الـ API: YYYY-MM-DD.
  static String formatApiDate(DateTime d) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}
