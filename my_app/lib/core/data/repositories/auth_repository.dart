import 'package:get/get.dart';

import '../../utils/reset_identifier.dart';
import '../../config/app_debug_log.dart';
import '../../config/app_flags.dart';
import '../../models/register_payload.dart';
import '../../network/api_client.dart';
import '../../network/api_endpoints.dart';
import '../../network/api_exception.dart';
import '../../network/json_parser.dart';
import '../../storage/token_storage.dart';

class OtpSendResult {
  OtpSendResult({required this.message, this.expiresInSeconds, this.resendAfterSeconds, this.debugCode});

  final String message;
  final int? expiresInSeconds;

  /// متى يُسمح بطلب رمز جديد (عدّاد «إعادة الإرسال»).
  final int? resendAfterSeconds;
  final String? debugCode;
}

/// رد «نسيت كلمة المرور»: القناة التي أرسل الخادم إليها فعلاً و[destination] مخفياً. [channel] null: لم يُرسل
/// شيء (الخادم الأقدم يرد 200 برسالة عامة لحساب غير موجود) فلا يُعرض «تم الإرسال».
class PasswordResetSent {
  const PasswordResetSent({this.channel, this.destination, this.resendAfterSeconds});

  final ResetChannel? channel;
  final String? destination;
  final int? resendAfterSeconds;
}

class AuthRepository extends GetxService {
  AuthRepository(this._client, this._tokenStorage);

  final ApiClient _client;
  final TokenStorage _tokenStorage;

  void _printTokenForDebug(String source, String token) {
    AppDebugLog.secret('AUTH TOKEN ($source): $token');
  }

  /// طباعة رمز OTP في التيرمنال للتجربة (بيئة local/testing).
  static void printOtpToTerminal({required String code, String? phone}) {
    AppDebugLog.otp('OTP phone=${phone ?? '—'} code=$code');
  }

  String _deviceName() {
    if (GetPlatform.isAndroid) return 'android';
    if (GetPlatform.isIOS) return 'ios';
    if (GetPlatform.isWindows) return 'windows';
    return 'flutter';
  }

  /// تسجيل دخول بالبريد ورقم الهاتف وكلمة المرور.
  /// [login] بريد إلكتروني أو رقم هاتف بأي صيغة شائعة (`0912345678` · `+963912345678` · `00963…`).
  /// الخادم يحدد الحساب بكلمة المرور (الهاتف غير فريد). الأخطاء: 422 `errors.login[0]`، 403 حساب موقوف، 429.
  Future<Map<String, dynamic>?> login({required String login, required String password}) async {
    final body = await _client.handle(
      () => _client.post(
        ApiEndpoints.studentLogin,
        data: {'login': login.trim(), 'password': password, 'device_name': _deviceName()},
      ),
      (data) => normalizeApiBody(data),
    );

    await _saveSessionFromBody(body);
    return extractUserMap(body);
  }

  /// يسأل الخادم قبل مغادرة الخطوة الأولى: هل الهاتف أو البريد مستخدم؟ يُرجع أخطاء الحقلين فقط.
  ///
  /// لا مسار مخصصاً على الخادم بعد، فتُستخدم قواعد `/student/register` نفسها بطلب ناقص عمداً: بلا اسم
  /// ولا كلمة مرور يردّ دائماً 422 ولا يُنشأ حساب. (يتشارك معه حدّ 5 طلبات في الدقيقة لكل IP.)
  /// تعذّر الفحص على الخادم (429، 5xx) لا يوقف التسجيل: الإرسال النهائي يفحص مجدداً. وانقطاع الاتصال يُرمى.
  Future<Map<String, String>> checkRegisterIdentity({required String phone, String email = ''}) async {
    try {
      await _client.handle(
        () => _client.post(
          ApiEndpoints.studentRegister,
          data: {'phone': phone.trim(), if (email.trim().isNotEmpty) 'email': email.trim()},
        ),
        (_) => null,
      );
    } on ApiException catch (e) {
      if (e.statusCode == null) rethrow;
      if (e.statusCode == 422) {
        return {
          for (final field in (e.fieldErrors ?? const <String, String>{}).entries)
            if (field.key == 'phone' || field.key == 'email') field.key: field.value,
        };
      }
    }
    return const {};
  }

  Future<bool> register(RegisterPayload payload) async {
    final body = await _client.handle(
      () => _client.post(ApiEndpoints.studentRegister, data: payload.toJson()),
      (data) => normalizeApiBody(data),
    );

    final token = extractToken(body);
    if (token != null && token.isNotEmpty) {
      await _saveSessionFromBody(body, justRegistered: true);
      _printTokenForDebug('register', token);
      return true;
    }
    return false;
  }

  Future<OtpSendResult> sendMobileVerificationCode() async {
    return _client.handle(() => _client.post(ApiEndpoints.studentMobileVerificationSend), (data) {
      final map = normalizeApiBody(data);
      if (map is! Map<String, dynamic>) {
        return OtpSendResult(message: 'otp_sent_default'.tr);
      }
      final debugCode = map['verification_code']?.toString();
      if (debugCode != null && debugCode.isNotEmpty) {
        printOtpToTerminal(code: debugCode, phone: _tokenStorage.userPhone.value);
      }
      int? seconds(String key) => map[key] is int ? map[key] as int : int.tryParse(map[key]?.toString() ?? '');
      return OtpSendResult(
        message: map['message']?.toString() ?? 'otp_sent_success'.tr,
        expiresInSeconds: seconds('expires_in_seconds'),
        resendAfterSeconds: seconds('resend_after_seconds'),
        debugCode: debugCode,
      );
    });
  }

  Future<Map<String, dynamic>?> verifyMobileCode(String code) async {
    return _client.handle(
      () => _client.post(ApiEndpoints.studentMobileVerificationVerify, data: {'code': code.trim()}),
      (data) {
        final normalized = normalizeApiBody(data);
        final user = extractUserMap(normalized);
        if (user != null) {
          final token = _tokenStorage.token;
          if (token != null) {
            _tokenStorage.markPhoneVerified();
          }
        }
        return user;
      },
    );
  }

  /// يرسل رمز تأكيد من 6 أرقام إلى بريد الطالب المسجّل (التوكن يحدد الطالب، بلا جسم).
  Future<OtpSendResult> sendEmailVerificationCode() {
    return _client.handle(() => _client.post(ApiEndpoints.studentEmailVerificationSend), (data) {
      final map = normalizeApiBody(data);
      if (map is! Map) return OtpSendResult(message: 'email_code_sent'.tr);
      int? seconds(String key) => map[key] is int ? map[key] as int : int.tryParse(map[key]?.toString() ?? '');
      final debugCode = map['verification_code']?.toString();
      if (debugCode != null && debugCode.isNotEmpty) AppDebugLog.otp('EMAIL OTP code=$debugCode');
      return OtpSendResult(
        message: map['message']?.toString() ?? 'email_code_sent'.tr,
        expiresInSeconds: seconds('expires_in_seconds'),
        resendAfterSeconds: seconds('resend_after_seconds'),
        debugCode: debugCode,
      );
    });
  }

  /// يتحقق من الرمز. 422 = رمز خاطئ أو منتهٍ. يحفظ الحالة محلياً عند النجاح.
  Future<void> verifyEmailCode(String code) async {
    await _client.handle(
      () => _client.post(ApiEndpoints.studentEmailVerificationVerify, data: {'code': code.trim()}),
      (data) => normalizeApiBody(data),
    );
    await _tokenStorage.saveEmailVerified(true);
  }

  Future<void> _saveSessionFromBody(dynamic body, {bool justRegistered = false}) async {
    final token = extractToken(body);
    if (token == null || token.isEmpty) {
      throw ApiException('error_no_login_token'.tr);
    }
    final user = extractUserMap(body);
    final name = extractUserDisplayName(body);
    final phone = user?['phone']?.toString();
    final studentId = extractStudentIdFromBody(body) ?? extractStudentId(user);
    // الحالة الفعلية من الخادم (null = لم يُرسلها) — كانت تُحفظ true دائماً فيتعطّل التحقق.
    await _tokenStorage.saveSession(
      token: token,
      name: name,
      phone: phone,
      verifiedPhone: phoneVerificationStatus(user),
      studentId: studentId,
      verificationRequired: requiresVerification(
        user,
        since: AppFlags.verificationRequiredSince,
        justRegistered: justRegistered,
      ),
    );
    if (userHasEmail(user) == false) {
      await _tokenStorage.saveNoEmail();
    } else if (userHasEmail(user) == true) {
      _tokenStorage.hasEmail.value = true;
    }
    _printTokenForDebug('auth', token);
  }

  /// يطلب رمز استعادة (6 أرقام) على قناة [identifier] وحدها: SMS للرقم، والبريد للبريد.
  Future<PasswordResetSent> requestPasswordReset(ResetIdentifier identifier) {
    return _client.handle(
      () => _client.post(
        ApiEndpoints.studentPasswordForgot,
        data: {'login': identifier.value, 'channel': identifier.channel.name},
      ),
      (data) {
        final body = normalizeApiBody(data);
        if (body is! Map) return const PasswordResetSent();
        final destination = body['destination']?.toString().trim() ?? '';
        return PasswordResetSent(
          channel: ResetChannel.fromApi(body['channel']),
          destination: destination.isEmpty || destination == 'null' ? null : destination,
          resendAfterSeconds: int.tryParse('${body['resend_after_seconds']}'),
        );
      },
    );
  }

  /// يعيّن كلمة مرور جديدة بالرمز ([identifier] نفس ما أُرسل به الرمز). الخادم يسجّل خروج الطالب من كل الأجهزة.
  Future<void> resetPassword({
    required ResetIdentifier identifier,
    required String code,
    required String password,
    required String passwordConfirmation,
  }) async {
    await _client.handle(
      () => _client.post(
        ApiEndpoints.studentPasswordReset,
        data: {
          'login': identifier.value,
          'channel': identifier.channel.name,
          'code': code,
          'password': password,
          'password_confirmation': passwordConfirmation,
        },
      ),
      (data) => data,
    );
  }

  /// كلمة مرور جديدة لطالب داخل حسابه. الجلسة الحالية تبقى، وباقي الأجهزة تخرج. الأخطاء: 422 على
  /// `current_password` أو `password`، و429.
  Future<void> changePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) async {
    await _client.handle(
      () => _client.post(
        ApiEndpoints.studentPasswordChange,
        data: {
          'current_password': currentPassword,
          'password': password,
          'password_confirmation': passwordConfirmation,
        },
      ),
      (data) => null,
    );
  }

  /// حذف الحساب نهائياً بعد التحقق من كلمة المرور. الخادم يلغي كل الجلسات ويحذف توكنات الأجهزة.
  /// يرمي فقط إن رفض الخادم الحذف؛ مسح الجلسة المحلية بعده في [clearLocalSession] (فشله لا يعني فشل الحذف).
  Future<void> deleteAccount(String password) async {
    await _client.handle(
      () => _client.delete(ApiEndpoints.studentAccount, data: {'password': password}),
      (data) => null,
    );
  }

  Future<void> clearLocalSession() => _tokenStorage.clearSession();

  Future<void> logout() async {
    try {
      await _client.handle(() => _client.post(ApiEndpoints.studentLogout), (data) => normalizeApiBody(data));
    } catch (_) {
      try {
        await _client.handle(() => _client.post(ApiEndpoints.logout), (data) => normalizeApiBody(data));
      } catch (_) {}
    } finally {
      await _tokenStorage.clearSession();
    }
  }
}
