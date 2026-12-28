import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/api_client.dart';
import '../services/push_notification_service.dart';
import 'locale_refresh.dart';
import 'locale_request_guard.dart';

/// إدارة لغة التطبيق (عربي / إنجليزي) + RTL/LTR + Accept-Language للـ API.
class LocaleController extends GetxService {
  static const _storageKey = 'app_locale';

  /// نسخة من اللغة في SharedPreferences يقرؤها الفحص الخلفي (Workmanager) لإشعاراته —
  /// GetStorage لا يُستخدم من الـ isolate الخلفي.
  static const backgroundLocaleKey = 'app_locale';

  late final GetStorage _box;

  final RxString code = 'ar'.obs;

  Locale get locale => Locale(code.value);
  bool get isRtl => code.value == 'ar';

  Future<void> init() async {
    _box = GetStorage();
    final saved = _box.read<String>(_storageKey);
    final initial = (saved == 'en' || saved == 'ar') ? saved! : 'ar';
    code.value = initial;
    Get.updateLocale(Locale(initial));
    if (Get.isRegistered<ApiClient>()) {
      Get.find<ApiClient>().dio.options.headers['Accept-Language'] = initial;
    }
    unawaited(_mirrorForBackground(initial));
  }

  Future<void> _mirrorForBackground(String value) async {
    try {
      await SharedPreferencesAsync().setString(backgroundLocaleKey, value);
    } catch (_) {
      // غير حرج — الإشعارات الخلفية تستخدم العربية افتراضياً.
    }
  }

  Future<void> setLocale(String newCode) async {
    if (newCode != 'ar' && newCode != 'en') return;
    if (newCode == code.value) return;
    await _box.write(_storageKey, newCode);
    unawaited(_mirrorForBackground(newCode));
    await _apply(newCode, refreshData: true);
    // لا إشعار: الواجهة كلها تتبدّل أمام المستخدم — هذا أوضح دليل.
  }

  Future<void> _apply(String newCode, {required bool refreshData}) async {
    code.value = newCode;
    Get.updateLocale(Locale(newCode));

    if (Get.isRegistered<ApiClient>()) {
      Get.find<ApiClient>().dio.options.headers['Accept-Language'] = newCode;
    }

    if (refreshData) {
      if (Get.isRegistered<ApiClient>()) {
        Get.find<ApiClient>().cancelInFlightReads('locale_changed');
      }
      if (Get.isRegistered<LocaleRequestGuard>()) {
        Get.find<LocaleRequestGuard>().bump();
      }
      try {
        await LocaleRefresh.reloadAll();
      } catch (_) {
        // شاشة فشل تحديثها (انقطاع مثلاً) تعرض خطأها بنفسها؛ تغيير اللغة نفسه تمّ — لا نُسقط تأكيده.
      }
      // الخادم يحفظ لغة كل جهاز ليرسل إشعاراته بها: نعيد تسجيل التوكن باللغة الجديدة.
      if (Get.isRegistered<PushNotificationService>()) {
        unawaited(Get.find<PushNotificationService>().syncDeviceTokenIfLoggedIn(force: true));
      }
    }
  }
}
