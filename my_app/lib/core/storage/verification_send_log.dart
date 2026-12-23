import 'package:get_storage/get_storage.dart';

/// آخر رمز تحقق أُرسل لكل قناة، على القرص: من يخرج ليقرأ الرمز من بريده قد يُغلق النظام تطبيقه. عند العودة
/// يُعرض حقل الرمز نفسه بدل إرسال رمز جديد يُبطل ما وصله (ويستهلك حدّ الخادم ورصيد الـ SMS).
abstract final class VerificationSendLog {
  static const _key = 'verification_send_log';

  /// صلاحية الرمز على الخادم.
  static const codeLifetime = Duration(minutes: 10);

  static String _normalize(String target) => target.trim().toLowerCase();

  static Future<void> record(
    String channel,
    String target, {
    required DateTime now,
    required int resendAfterSeconds,
  }) async {
    try {
      final box = GetStorage();
      await box.write(_key, {
        ...?box.read<Map<dynamic, dynamic>>(_key),
        channel: {
          'target': _normalize(target),
          'sent': now.millisecondsSinceEpoch,
          'resend': now.add(Duration(seconds: resendAfterSeconds)).millisecondsSinceEpoch,
        },
      });
    } catch (_) {}
  }

  /// ثواني الانتظار الباقية لإعادة الإرسال (0 = متاحة) إن كان الرمز المُرسل إلى [target] ما زال صالحاً،
  /// أو null إن لم يُرسل له رمز صالح.
  static int? resendSecondsFor(String channel, String target, {required DateTime now}) {
    try {
      final entry = GetStorage().read<Map<dynamic, dynamic>>(_key)?[channel];
      if (entry is! Map || entry['target'] != _normalize(target)) return null;
      final age = now.millisecondsSinceEpoch - (entry['sent'] as int);
      if (age < 0 || age >= codeLifetime.inMilliseconds) return null;
      final wait = (entry['resend'] as int) - now.millisecondsSinceEpoch;
      return wait <= 0 ? 0 : (wait / 1000).ceil();
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() async {
    try {
      await GetStorage().remove(_key);
    } catch (_) {}
  }
}
