import 'dart:convert';

import 'package:get/get.dart';

import '../models/json_helpers.dart';

/// يوحّد جسم الاستجابة (نص JSON، HTML، Map من Dio).
dynamic normalizeApiBody(dynamic body) {
  if (body == null) return null;
  if (body is String) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('<')) {
      throw const FormatException('Non-JSON response from server');
    }
    return jsonDecode(trimmed);
  }
  return body;
}

Map<String, dynamic>? coerceMap(dynamic item) {
  if (item is Map<String, dynamic>) return item;
  if (item is Map) return Map<String, dynamic>.from(item);
  return null;
}

/// استخراج بيانات من استجابات Laravel (تصفح + كائن واحد).
List<Map<String, dynamic>> extractListMap(dynamic body) {
  final normalized = normalizeApiBody(body);
  if (normalized == null) return [];

  if (normalized is List) {
    return normalized.map(coerceMap).whereType<Map<String, dynamic>>().toList();
  }

  if (normalized is Map) {
    final map = Map<String, dynamic>.from(normalized);
    for (final key in ['data', 'cities', 'items', 'results', 'tags']) {
      final list = map[key];
      if (list is List) {
        return list.map(coerceMap).whereType<Map<String, dynamic>>().toList();
      }
    }
  }
  return [];
}

PaginatedMeta? extractPagination(dynamic body) {
  if (body is! Map<String, dynamic>) return null;
  if (body['current_page'] == null) return null;
  return PaginatedMeta(
    currentPage: JsonHelpers.parseInt(body['current_page']),
    lastPage: JsonHelpers.parseInt(body['last_page']),
    total: JsonHelpers.parseInt(body['total']),
    nextPageUrl: body['next_page_url']?.toString(),
  );
}

Map<String, dynamic>? extractObjectMap(dynamic body) {
  if (body is! Map<String, dynamic>) return null;
  if (body.containsKey('current_page')) return null;
  final data = body['data'];
  if (data is Map<String, dynamic> && !data.containsKey('current_page')) {
    return data;
  }
  return body;
}

String? extractToken(dynamic body) {
  if (body is! Map) return null;
  final map = Map<String, dynamic>.from(body);
  const keys = ['token', 'access_token', 'accessToken', 'plainTextToken'];
  for (final key in keys) {
    final v = map[key];
    if (v is String && v.isNotEmpty) return v;
  }
  final data = map['data'];
  if (data is Map) {
    final nested = Map<String, dynamic>.from(data);
    for (final key in keys) {
      final v = nested[key];
      if (v is String && v.isNotEmpty) return v;
    }
  }
  return null;
}

Map<String, dynamic>? extractUserMap(dynamic body) {
  if (body is! Map) return null;
  final map = Map<String, dynamic>.from(body);
  if (map['user'] is Map) return Map<String, dynamic>.from(map['user'] as Map);
  if (map['student'] is Map) return Map<String, dynamic>.from(map['student'] as Map);
  if (map['data'] is Map) {
    final data = Map<String, dynamic>.from(map['data'] as Map);
    if (data['user'] is Map) return Map<String, dynamic>.from(data['user'] as Map);
    if (data['student'] is Map) return Map<String, dynamic>.from(data['student'] as Map);
  }
  return null;
}

/// معرّف الطالب لجدول enrollments / favorites (ليس بالضرورة نفس user.id).
int? extractStudentId(Map<String, dynamic>? map) {
  if (map == null) return null;
  for (final key in ['student_id', 'studentId']) {
    final v = JsonHelpers.parseIntOrNull(map[key]);
    if (v != null && v > 0) return v;
  }
  if (map['student'] is Map) {
    final nested = Map<String, dynamic>.from(map['student'] as Map);
    final fromNested = extractStudentId(nested);
    if (fromNested != null) return fromNested;
  }
  if (map['student_profile'] is Map) {
    final profile = Map<String, dynamic>.from(map['student_profile'] as Map);
    final fromProfile = extractStudentId(profile);
    if (fromProfile != null) return fromProfile;
  }
  return JsonHelpers.parseIntOrNull(map['id']);
}

int? extractStudentIdFromBody(dynamic body) {
  final normalized = normalizeApiBody(body);
  if (normalized is! Map) return null;
  final map = Map<String, dynamic>.from(normalized);
  final direct = extractStudentId(map);
  if (direct != null) return direct;
  return extractStudentId(extractUserMap(normalized));
}

bool isPhoneVerified(Map<String, dynamic>? user) => phoneVerificationStatus(user) ?? false;

/// حالة التحقق من الهاتف كما يرسلها الخادم: true/false، أو null إن لم يُرسل الحقل أصلاً
/// (لا نفترض "غير مُتحقَّق" بلا دليل — وإلا ظهر طلب التحقق لمستخدمين مُتحقَّقين).
bool? phoneVerificationStatus(Map<String, dynamic>? user) {
  if (user == null || !user.containsKey('phone_verified_at')) return null;
  final v = user['phone_verified_at'];
  return v != null && v.toString().isNotEmpty && v.toString() != 'null';
}

/// حالة تأكيد البريد (`email_verified_at`) بنفس منطق الهاتف: null إن لم يُرسل الخادم الحقل.
bool? emailVerificationStatus(Map<String, dynamic>? user) {
  if (user == null || !user.containsKey('email_verified_at')) return null;
  // حساب بلا بريد (البريد اختياري عند التسجيل): لا شيء يُؤكَّد، فلا نعرض «أكّد بريدك».
  if (user.containsKey('email')) {
    final email = user['email']?.toString().trim() ?? '';
    if (email.isEmpty || email == 'null') return null;
  }
  final v = user['email_verified_at'];
  return v != null && v.toString().isNotEmpty && v.toString() != 'null';
}

/// هل يجب إدخال رمز تحقق قبل الرئيسية؟ لا هاتف ولا بريد مؤكد، والحساب منشأ الآن ([justRegistered])
/// أو منذ [since] حسب `created_at`.
bool requiresVerification(Map<String, dynamic>? user, {required DateTime since, bool justRegistered = false}) {
  if (phoneVerificationStatus(user) == true || emailVerificationStatus(user) == true) return false;
  if (justRegistered) return true;
  final createdAt = DateTime.tryParse(user?['created_at']?.toString() ?? '');
  return createdAt != null && !createdAt.isBefore(since);
}

/// `phone_verification_available` من `/student/me` (بجانب `user`، أو داخل `data`). غيابه = false.
bool phoneVerificationAvailableIn(dynamic body) {
  if (body is! Map) return false;
  final direct = body['phone_verification_available'];
  if (direct != null) return direct == true || direct == 1 || direct.toString() == 'true';
  final data = body['data'];
  return data is Map ? phoneVerificationAvailableIn(data) : false;
}

/// هل في المستخدم بريد؟ null إن لم يُرسل الخادم الحقل.
bool? userHasEmail(Map<String, dynamic>? user) {
  if (user == null || !user.containsKey('email')) return null;
  final email = user['email']?.toString().trim() ?? '';
  return email.isNotEmpty && email != 'null';
}

/// حقول المستخدم/الطالب من استجابة الملف الشخصي أو /student/me.
Map<String, dynamic> extractProfileUserMap(dynamic body) {
  return mergeProfileUserData(body);
}

Map<String, dynamic>? extractNestedStudentProfile(Map<String, dynamic> map) {
  for (final key in ['student_profile', 'studentProfile', 'profile']) {
    final value = map[key];
    if (value is Map) return Map<String, dynamic>.from(value);
  }
  return null;
}

List<int> extractPreferredCategoryIds(dynamic preferred) {
  if (preferred == null) return [];
  if (preferred is! List) return [];

  final ids = <int>[];
  for (final item in preferred) {
    if (item is Map) {
      final map = Map<String, dynamic>.from(item);
      final pivot = map['pivot'];
      if (pivot is Map) {
        final pivotMap = Map<String, dynamic>.from(pivot);
        final pivotId = JsonHelpers.parseIntOrNull(
          pivotMap['tag_id'] ??
              pivotMap['preferred_tag_id'] ??
              pivotMap['category_id'] ??
              pivotMap['preferred_category_id'],
        );
        if (pivotId != null && pivotId > 0) {
          ids.add(pivotId);
          continue;
        }
      }
      final id = JsonHelpers.parseIntOrNull(map['id'] ?? map['tag_id'] ?? map['category_id']);
      if (id != null && id > 0) ids.add(id);
      continue;
    }
    final id = int.tryParse(item.toString());
    if (id != null && id > 0) ids.add(id);
  }
  return ids;
}

/// يستخرج معرّفات الاهتمامات (تصنيفات) من استجابة الملف الشخصي.
/// مفاتيح الـ tags لا تُقرأ: معرّفاتها قائمة مختلفة عن التصنيفات.
List<int> extractPreferredInterestIds(Map<String, dynamic> source) {
  for (final key in ['preferred_categories', 'preferred_category_ids', 'category_ids', 'categories']) {
    final ids = extractPreferredCategoryIds(source[key]);
    if (ids.isNotEmpty) return ids;
  }
  return [];
}

/// يدمج user + student_profile من أشكال استجابة Laravel المختلفة.
Map<String, dynamic> mergeProfileUserData(dynamic body) {
  final normalized = normalizeApiBody(body);
  if (normalized is! Map) return {};

  Map<String, dynamic> root = Map<String, dynamic>.from(normalized);
  if (root['data'] is Map<String, dynamic>) {
    root = Map<String, dynamic>.from(root['data'] as Map);
  }

  Map<String, dynamic> user = {};
  if (root['user'] is Map) {
    user = Map<String, dynamic>.from(root['user'] as Map);
  } else if (root['student'] is Map) {
    user = Map<String, dynamic>.from(root['student'] as Map);
  } else if (root.containsKey('first_name') || root.containsKey('phone')) {
    user = Map<String, dynamic>.from(root);
  }

  final profileSources = <Map<String, dynamic>>[
    if (user.isNotEmpty) user,
    root,
    if (normalized is Map<String, dynamic>) normalized,
  ];

  Map<String, dynamic>? mergedProfile;
  for (final source in profileSources) {
    final profile = extractNestedStudentProfile(source);
    if (profile == null) continue;
    mergedProfile = mergedProfile == null ? profile : {...mergedProfile, ...profile};
  }

  if (mergedProfile != null) {
    user['student_profile'] = mergedProfile;
  }

  return user;
}

String? extractUserDisplayName(dynamic body) {
  if (body is! Map) return null;
  final map = Map<String, dynamic>.from(body);
  Map<String, dynamic>? user;
  if (map['user'] is Map) {
    user = Map<String, dynamic>.from(map['user'] as Map);
  } else if (map['data'] is Map) {
    final data = Map<String, dynamic>.from(map['data'] as Map);
    if (data['user'] is Map) user = Map<String, dynamic>.from(data['user'] as Map);
    if (data['student'] is Map) user = Map<String, dynamic>.from(data['student'] as Map);
  }
  if (user == null) return null;
  final first = user['first_name']?.toString() ?? '';
  final last = user['last_name']?.toString() ?? '';
  final full = '$first $last'.trim();
  if (full.isNotEmpty) return full;
  return user['name']?.toString();
}

String messageFromErrorBody(dynamic body, {String? fallback}) {
  final fields = fieldErrorsFromBody(body);
  if (fields.isNotEmpty) return fields.values.first;
  if (body is Map) {
    final message = body['message'];
    if (message is String && isDisplayableServerMessage(message)) return message.trim();
  }
  return fallback ?? 'error_unexpected'.tr;
}

/// رسالة الخادم صالحة للعرض؟ الفارغة (`{"message":""}`) تُظهر تنبيهاً بلا نص، و
/// `No query results for model [App\Models\Course] 99` (404 من Laravel) نص تقني بالإنجليزية —
/// في الحالتين نعرض النص الاحتياطي.
bool isDisplayableServerMessage(String? message) {
  final text = message?.trim() ?? '';
  return text.isNotEmpty &&
      !text.startsWith('No query results') &&
      !_genericHttpPhrases.contains(text.toLowerCase().replaceAll('.', ''));
}

String? errorCodeFromBody(dynamic body) {
  if (body is! Map) return null;
  final code = body['code'];
  if (code is String && code.isNotEmpty) return code;
  // بعض المسارات ترسل الرمز في `error` (مثل `no_reset_channel`)؛ يُقبل فقط إن كان رمزاً لا جملة.
  final error = body['error'];
  return error is String && RegExp(r'^[a-z0-9_]+$').hasMatch(error) ? error : null;
}

Map<String, String> fieldErrorsFromBody(dynamic body) {
  if (body is! Map) return {};
  final errors = body['errors'];
  if (errors is! Map) return {};

  final result = <String, String>{};
  for (final entry in errors.entries) {
    final value = entry.value;
    String? text;
    if (value is List && value.isNotEmpty) {
      text = value.first?.toString().trim();
    } else if (value is String) {
      text = value.trim();
    }
    // رسالة فارغة لا تُعرض (تبقى رسالة الخادم العامة أو النص الاحتياطي).
    if (text != null && text.isNotEmpty) result[entry.key.toString()] = text;
  }
  return result;
}

class PaginatedMeta {
  PaginatedMeta({required this.currentPage, required this.lastPage, required this.total, this.nextPageUrl});

  final int currentPage;
  final int lastPage;
  final int total;
  final String? nextPageUrl;

  bool get hasMore => nextPageUrl != null && nextPageUrl!.isNotEmpty;
}

/// عبارات Laravel العامة لأخطاء 5xx (بالإنجليزية ولا تشرح شيئاً) — نعرض بدلها نصنا المترجم.
const _genericHttpPhrases = {
  'server error',
  'internal server error',
  'service unavailable',
  'bad gateway',
  'gateway timeout',
};
