import 'dart:async';

import 'package:get/get.dart';

import '../../../core/config/app_debug_log.dart';
import '../../../core/data/repositories/auth_repository.dart';
import '../../../core/data/repositories/profile_repository.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/session/session_refresh.dart';
import '../../../core/storage/token_storage.dart';
import '../../../routes/app_routes.dart';
import 'email_verification_controller.dart';
import 'phone_verification_controller.dart';

enum VerificationChannel { loading, failed, phone, email, addEmail }

/// التحقق الإجباري بعد إنشاء الحساب: رمز SMS إن كان الخادم يرسله، وإلا رمز بالبريد؛ والحساب بلا بريد
/// يضيف بريداً أولاً. لا تُفتح الرئيسية قبل نجاح الرمز ([TokenStorage.verificationPending]).
class AccountVerificationController extends GetxController {
  final TokenStorage _storage = Get.find();
  final ProfileRepository _profile = Get.find();

  final channel = VerificationChannel.loading.obs;
  String _email = '';
  bool _loggingOut = false;

  @override
  void onInit() {
    super.onInit();
    // نجاح الرمز (لا الخروج): الآن تبدأ مزامنة الحساب التي أُجّلت عند التسجيل.
    ever(_storage.verificationPending, (pending) {
      if (!pending && _storage.isLoggedIn) unawaited(_syncAfterVerification());
    });
    unawaited(load());
  }

  Future<void> _syncAfterVerification() async {
    try {
      await SessionRefresh.onLoginSuccess();
    } catch (e) {
      AppDebugLog.api('verification', 'post-verification sync failed: $e');
    }
  }

  /// الحالة من الخادم في كل فتح: قد يكون الحساب تأكد من جهاز آخر، أو تغيّر توفر الـ SMS.
  Future<void> load() async {
    channel.value = VerificationChannel.loading;
    try {
      final user = await _profile.fetchMe();
      if (isClosed) return;
      if (!_storage.verificationPending.value) {
        AppNavigation.goToRoot(tab: 2);
        return;
      }
      _email = user['email']?.toString().trim() ?? '';
      _storage.phoneVerificationAvailable.value ? _usePhone() : useEmail();
    } catch (_) {
      if (!isClosed) channel.value = VerificationChannel.failed;
    }
  }

  void _usePhone() {
    Get.put(PhoneVerificationController(mandatory: true, onLogout: logout, onUseEmail: useEmail));
    channel.value = VerificationChannel.phone;
  }

  void useEmail() => _email.isEmpty ? channel.value = VerificationChannel.addEmail : _openEmail();

  /// الرمز يُرسل عند الفتح: بلا زر يضغطه من ينتظر رسالة لم تُطلب بعد.
  void _openEmail() {
    Get.put(
      EmailVerificationController(
        initialEmail: _email,
        openedFromRegister: true,
        sendOnOpen: true,
        mandatory: true,
        onLogout: logout,
      ),
    );
    channel.value = VerificationChannel.email;
  }

  /// يُرجع أخطاء الحقول (`email` / `current_password`)، أو null بعد الحفظ وإرسال الرمز.
  Future<Map<String, String>?> addEmail(String value, String currentPassword) async {
    final errors = await _profile.changeEmail(value, currentPassword);
    if (errors != null || isClosed) return errors;
    _email = value.trim();
    _openEmail();
    return null;
  }

  Future<void> logout() async {
    if (_loggingOut) return;
    _loggingOut = true;
    try {
      await SessionRefresh.onLogout();
    } catch (e) {
      AppDebugLog.api('logout', 'local cleanup failed: $e');
    }
    try {
      await Get.find<AuthRepository>().logout();
    } finally {
      unawaited(Get.offAllNamed<void>(AppRoutes.login));
    }
  }

  @override
  void onClose() {
    if (Get.isRegistered<PhoneVerificationController>()) Get.delete<PhoneVerificationController>();
    if (Get.isRegistered<EmailVerificationController>()) Get.delete<EmailVerificationController>();
    super.onClose();
  }
}
