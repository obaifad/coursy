import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../routes/app_routes.dart';
import '../../widgets/app_dialog.dart';
import '../storage/token_storage.dart';

/// يتحقق من تسجيل الدخول قبل إجراءات تتطلب حساباً.
class AuthGuard {
  static bool get isLoggedIn => Get.find<TokenStorage>().isLoggedIn;

  /// [resumeAfterLogin]: إن سجّل الضيف دخوله من النافذة يرجع true فيكتمل الإجراء (مثل إضافة المفضلة) بلا ضغطة
  /// ثانية. افتراضياً false: الحجز والتقييم يبقيان كما هما (لا يُنفَّذان تلقائياً بعد الدخول).
  static Future<bool> requireLogin({String? message, bool resumeAfterLogin = false}) async {
    if (isLoggedIn) return true;
    final login = await AppDialog.confirm(
      icon: Icons.lock_open_rounded,
      title: 'login_required_title'.tr,
      message: message ?? 'login_required_default'.tr,
      confirmLabel: 'login'.tr,
      cancelLabel: 'later'.tr,
    );
    if (login) {
      await Get.toNamed(AppRoutes.login);
      if (resumeAfterLogin) return isLoggedIn;
    }
    return false;
  }

  /// ينفّذ [action] فقط إذا كان المستخدم مسجّل الدخول.
  static Future<void> runIfLoggedIn(Future<void> Function() action, {String? message}) async {
    if (await requireLogin(message: message)) await action();
  }

  /// ينفّذ [action] فقط إذا كان المستخدم مسجّل الدخول (متزامن).
  static Future<void> runIfLoggedInSync(void Function() action, {String? message}) async {
    if (await requireLogin(message: message)) action();
  }
}
