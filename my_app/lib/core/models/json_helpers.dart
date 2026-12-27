import 'package:get/get.dart';

import '../locale/locale_controller.dart';
import '../locale/plural.dart';

/// مساعدات تحويل JSON مشتركة (مطابقة لـ Laravel API).
abstract final class JsonHelpers {
  static int parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  static int? parseIntOrNull(dynamic value) {
    if (value == null) return null;
    final v = parseInt(value);
    return v == 0 && value != 0 && value != '0' ? null : v;
  }

  static double parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  static double? parseDoubleOrNull(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  /// تقييم الدورة من الحقل المباشر أو متوسط التقييمات المضمّنة.
  static double resolveCourseRating(Map<String, dynamic> json, {double fallback = 0}) {
    final direct = parseDoubleOrNull(
      json['average_rating'] ??
          json['rating'] ??
          json['avg_rating'] ??
          json['reviews_average'] ??
          json['averageRating'] ??
          json['reviews_avg'],
    );
    if (direct != null && direct > 0) return direct;

    if (json['reviews'] is List) {
      final reviews = json['reviews'] as List;
      var sum = 0.0;
      var count = 0;
      for (final item in reviews) {
        if (item is Map && item['rating'] != null) {
          sum += parseDouble(item['rating']);
          count++;
        }
      }
      if (count > 0) return sum / count;
    }

    return fallback;
  }

  /// تقييم المعهد من الحقل المباشر أو متوسط التقييمات المضمّنة.
  static double resolveInstituteRating(Map<String, dynamic> json) {
    final direct = parseDoubleOrNull(
      json['average_rating'] ??
          json['rating'] ??
          json['avg_rating'] ??
          json['reviews_average'] ??
          json['averageRating'] ??
          json['reviews_avg'],
    );
    if (direct != null && direct > 0) return direct;

    final stats = json['stats'];
    if (stats is Map) {
      final statsMap = Map<String, dynamic>.from(stats);
      final fromStats = parseDoubleOrNull(
        statsMap['average_rating'] ?? statsMap['rating'] ?? statsMap['avg_rating'] ?? statsMap['reviews_average'],
      );
      if (fromStats != null && fromStats > 0) return fromStats;
    }

    if (json['reviews'] is List) {
      final reviews = json['reviews'] as List;
      var sum = 0.0;
      var count = 0;
      for (final item in reviews) {
        if (item is Map && item['rating'] != null) {
          sum += parseDouble(item['rating']);
          count++;
        }
      }
      if (count > 0) return sum / count;
    }

    return 0;
  }

  static bool parseBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value == 1;
    if (value is String) return value == '1' || value.toLowerCase() == 'true';
    return false;
  }

  static String formatSyrianPrice(dynamic price, {dynamic discount}) {
    final discountNum = discount != null ? parseDouble(discount) : 0;
    final priceNum = parseDouble(price);
    final value = discountNum > 0 ? discountNum : priceNum;
    if (value <= 0) return '—';
    return '${groupThousands(value.round())} ${'currency_syp'.tr}';
  }

  /// 1500000 → 1,500,000
  static String groupThousands(int value) {
    final digits = value.abs().toString();
    final buffer = StringBuffer(value < 0 ? '-' : '');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  static String levelLabel(String? level) {
    switch (level?.toLowerCase()) {
      case 'beginner':
        return 'level_beginner'.tr;
      case 'intermediate':
        return 'level_intermediate'.tr;
      case 'advanced':
        return 'level_advanced'.tr;
      default:
        return level ?? '—';
    }
  }

  static String studyTypeLabel(String? type) {
    switch (type?.toLowerCase()) {
      case 'online':
        return 'study_online'.tr;
      case 'offline':
        return 'study_offline'.tr;
      case 'hybrid':
        return 'study_hybrid'.tr;
      default:
        return type ?? '—';
    }
  }

  static String durationLabel({int? hours, int? sessions}) {
    if (hours != null && hours > 0) return pluralTr('hours_unit', hours);
    if (sessions != null && sessions > 0) return pluralTr('sessions_unit', sessions);
    return '—';
  }

  static String weekdayLabel(String? day) {
    switch (day?.toLowerCase()) {
      case 'monday':
        return 'day_monday'.tr;
      case 'tuesday':
        return 'day_tuesday'.tr;
      case 'wednesday':
        return 'day_wednesday'.tr;
      case 'thursday':
        return 'day_thursday'.tr;
      case 'friday':
        return 'day_friday'.tr;
      case 'saturday':
        return 'day_saturday'.tr;
      case 'sunday':
        return 'day_sunday'.tr;
      default:
        return day ?? '—';
    }
  }

  static String formatDisplayDate(String? value) {
    if (value == null || value.trim().isEmpty) return '—';
    final parts = value.split('T').first.split('-');
    if (parts.length != 3) return value;
    return '${parts[2]}/${parts[1]}/${parts[0]}';
  }

  static const _monthsAr = [
    'كانون الثاني',
    'شباط',
    'آذار',
    'نيسان',
    'أيار',
    'حزيران',
    'تموز',
    'آب',
    'أيلول',
    'تشرين الأول',
    'تشرين الثاني',
    'كانون الأول',
  ];
  static const _monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  /// أسماء الأشهر الاثني عشر بلغة الواجهة.
  static List<String> get monthNames => isArabicLocale() ? _monthsAr : _monthsEn;

  /// «22 تشرين الأول» / «22 Oct» — اليوم واسم الشهر بلغة الواجهة (أسماء الأشهر الشامية بالعربية).
  static String? formatDayMonth(String? value) {
    final date = tryParseDateOnly(value);
    if (date == null) return null;
    return '${date.day} ${monthNames[date.month - 1]}';
  }

  /// [formatDayMonth] مع السنة إن لم تكن السنة الحالية: «17 نيسان 2027» (بدونها يبدو الموعد قد مضى).
  static String? formatShortDate(String? value, {DateTime? now}) {
    final date = tryParseDateOnly(value);
    if (date == null) return null;
    final day = formatDayMonth(value)!;
    return date.year == (now ?? DateTime.now()).year ? day : '$day ${date.year}';
  }

  /// مدى تاريخين كـ [formatShortDate]؛ السنة المشتركة تُكتب مرة واحدة في آخره.
  static String? formatShortDateRange(String? start, String? end, {DateTime? now}) {
    final from = tryParseDateOnly(start);
    final to = tryParseDateOnly(end);
    if (from == null) return formatShortDate(end, now: now);
    if (to == null) return formatShortDate(start, now: now);
    if (from.year == to.year) return '${formatDayMonth(start)} – ${formatShortDate(end, now: now)}';
    return '${formatDayMonth(start)} ${from.year} – ${formatDayMonth(end)} ${to.year}';
  }

  /// «24 كانون الأول 2026» / «24 December 2026» — نفس شكل «24 كانون الأول» في رأس الدورة مع السنة.
  static String formatFullDate(String? value) {
    final date = tryParseDateOnly(value);
    if (date == null) return formatDisplayDate(value);
    return '${date.day} ${monthNames[date.month - 1]} ${date.year}';
  }

  /// يحلّل تاريخاً من API (YYYY-MM-DD أو ISO-8601) للمقارنة اليومية.
  static DateTime? tryParseDateOnly(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final datePart = value.trim().split('T').first.trim();
    final parts = datePart.split('-');
    if (parts.length == 3) {
      final year = int.tryParse(parts[0]);
      final month = int.tryParse(parts[1]);
      final day = int.tryParse(parts[2]);
      if (year != null && month != null && day != null) {
        return DateTime(year, month, day);
      }
    }
    return DateTime.tryParse(value.trim());
  }

  static String paymentStatusLabel(String? status) {
    if (status == null || status.trim().isEmpty) return '—';
    switch (status.trim().toLowerCase()) {
      case 'paid':
      case 'completed':
        return 'payment_status_paid'.tr;
      case 'partial':
        return 'payment_status_partial'.tr;
      case 'unpaid':
        return 'payment_status_unpaid'.tr;
      case 'pending':
        return 'payment_status_pending'.tr;
      case 'failed':
        return 'payment_status_failed'.tr;
      case 'cancelled':
      case 'canceled':
        return 'payment_status_cancelled'.tr;
      default:
        return status;
    }
  }

  /// يصحّح تبديل خط العرض/الطول الشائع في بيانات سوريا (~33°N، ~36°E).
  static ({double lat, double lng})? normalizeLatLng(double? lat, double? lng) {
    if (lat == null || lng == null) return null;
    var latitude = lat;
    var longitude = lng;
    if (latitude.abs() > 90 || longitude.abs() > 180) return null;
    if (latitude > 34 && longitude < 34) {
      final swap = latitude;
      latitude = longitude;
      longitude = swap;
    }
    return (lat: latitude, lng: longitude);
  }

  static bool looksLikeCoordinates(String value) {
    return RegExp(r'^-?\d+\.?\d*\s*,\s*-?\d+\.?\d*$').hasMatch(value.trim());
  }

  static bool containsArabicScript(String value) {
    return RegExp(r'[\u0600-\u06FF]').hasMatch(value);
  }

  static bool isArabicLocale() {
    if (Get.isRegistered<LocaleController>()) {
      return Get.find<LocaleController>().code.value == 'ar';
    }
    return Get.locale?.languageCode != 'en';
  }

  /// يستخرج حقلين عربي/إنجليزي من JSON (مثل name_ar / name_en / name).
  static ({String ar, String en}) bilingualText(Map<String, dynamic> json, [String key = 'name']) {
    final ar = json['${key}_ar']?.toString().trim() ?? '';
    final en = json['${key}_en']?.toString().trim() ?? '';
    final generic = json[key]?.toString().trim() ?? '';

    if (ar.isNotEmpty || en.isNotEmpty) {
      return (
        ar: ar.isNotEmpty ? ar : (containsArabicScript(generic) ? generic : ''),
        en: en.isNotEmpty ? en : (!containsArabicScript(generic) ? generic : ''),
      );
    }
    if (generic.isEmpty) return (ar: '', en: '');
    if (containsArabicScript(generic)) return (ar: generic, en: '');
    return (ar: '', en: generic);
  }

  static String pickLocalized({required String ar, required String en, String fallback = ''}) {
    final primary = isArabicLocale() ? ar : en;
    final secondary = isArabicLocale() ? en : ar;
    if (primary.isNotEmpty) return primary;
    if (secondary.isNotEmpty) return secondary;
    return fallback;
  }

  static String localizedText(Map<String, dynamic> json, String key) {
    final isAr = Get.locale?.languageCode == 'ar';
    final primary = json[isAr ? '${key}_ar' : '${key}_en']?.toString();
    final secondary = json[isAr ? '${key}_en' : '${key}_ar']?.toString();
    if (primary != null && primary.trim().isNotEmpty) return primary.trim();
    final direct = json[key]?.toString();
    if (direct != null && direct.trim().isNotEmpty) return direct.trim();
    if (secondary != null && secondary.trim().isNotEmpty) return secondary.trim();
    return '';
  }
}
