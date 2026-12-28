import 'dart:async';

import 'package:get/get.dart';

import '../../modules/root/controllers/root_controller.dart';
import '../../routes/app_routes.dart';
import '../bindings/root_binding.dart';
import '../config/app_flags.dart';
import '../storage/token_storage.dart';

/// تنقل آمن إلى الشاشة الرئيسية مع تسجيل RootBinding دائماً.
abstract final class AppNavigation {
  static void ensureRootBinding() {
    RootBinding().dependencies();
  }

  /// حساب جديد لم يُدخل رمز التحقق بعد.
  static bool get verificationPending =>
      Get.isRegistered<TokenStorage>() &&
      Get.find<TokenStorage>().isLoggedIn &&
      Get.find<TokenStorage>().verificationPending.value;

  /// المدخل الوحيد للرئيسية (بعد الدخول، الإقلاع، الإشعارات…)، فشرط التحقق هنا يشملها كلها.
  static void goToRoot({int? tab}) {
    if (verificationPending) {
      if (Get.currentRoute != AppRoutes.accountVerification) Get.offAllNamed(AppRoutes.accountVerification);
      return;
    }
    ensureRootBinding();
    final root = Get.find<RootController>();
    if (Get.currentRoute != AppRoutes.root) {
      Get.offAllNamed(AppRoutes.root);
    }
    final targetTab = tab ?? root.currentIndex.value;
    if (root.currentIndex.value != targetTab) {
      root.changeTab(targetTab);
    } else {
      root.refreshTabData(targetTab);
    }
  }

  static void switchToTab(int index) {
    ensureRootBinding();
    Get.find<RootController>().changeTab(index);
  }

  /// «استكشف الدورات» من صفحة فوق الرئيسية (البحث، الإشعارات…): نرجع إلى الرئيسية الموجودة
  /// (بلا إعادة بنائها) ثم تبويب الدورات.
  static void openCoursesTab() {
    if (Get.currentRoute != AppRoutes.root) {
      Get.until((route) => route.settings.name == AppRoutes.root || route.isFirst);
    }
    switchToTab(0);
  }

  /// تصفّح التطبيق كضيف بدون تسجيل — يفتح الصفحة الرئيسية دائماً، ويُتذكَّر للإقلاع التالي.
  static void enterAsGuest() {
    if (Get.isRegistered<TokenStorage>()) unawaited(Get.find<TokenStorage>().rememberGuest());
    goToRoot(tab: 2);
  }

  /// «زيارة كضيف» في الدخول والتسجيل: يعود إلى الصفحة التي كان يتصفّحها قبلهما (دورة، معهد…)، وإن لم يكن تحتهما
  /// شيء (أول فتح للتطبيق) فإلى الرئيسية.
  static void leaveAuthAsGuest() {
    var found = false;
    Get.until((route) {
      found = !const {AppRoutes.login, AppRoutes.register, AppRoutes.forgotPassword}.contains(route.settings.name);
      return found || route.isFirst;
    });
    if (!found) return enterAsGuest();
    if (Get.isRegistered<TokenStorage>()) unawaited(Get.find<TokenStorage>().rememberGuest());
  }

  /// هل يفتح الإقلاع الرئيسية (مسجّل، أو ضيف اختار التصفّح من قبل) أم شاشة الدخول؟
  static bool get opensHomeAtLaunch {
    final storage = Get.find<TokenStorage>();
    return !AppFlags.requireLogin || storage.isLoggedIn || storage.browsesAsGuest;
  }
}
