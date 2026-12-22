/// إعدادات التطبيق.
abstract final class AppFlags {
  /// true = يجب تسجيل الدخول أو إنشاء حساب قبل الدخول للتطبيق.
  static const bool requireLogin = true;

  // التحقق من الهاتف بالـ SMS لم يعد ثابتاً هنا: الخادم يفعّله ويوقفه عبر `phone_verification_available`
  // في `/student/me` (انظر TokenStorage.phoneVerificationAvailable).

  /// تأكيد البريد الإلكتروني (اختياري): بعد إنشاء الحساب، ومن «حسابي» حين يكون البريد غير مؤكد.
  /// الخادم ينشر `/student/email-verification/send` و`/verify` ويرسل `email_verified_at` دائماً في
  /// `/student/me`؛ إن غاب الحقل تبقى الحالة «غير معروفة» فلا يظهر خيار التأكيد.
  static const bool emailVerificationEnabled = true;

  /// التحقق برمز إجباري قبل الرئيسية للحسابات المنشأة منذ هذا التاريخ (`created_at` من الخادم).
  /// الحسابات الأقدم غير المؤكدة تبقى تعمل كما كانت.
  static final DateTime verificationRequiredSince = DateTime.utc(2026, 12, 22);
}
