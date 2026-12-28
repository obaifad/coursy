import 'package:get/get.dart';

import '../locale/plural.dart';

/// مجموع الساعات على عدد الجلسات — فقط حين يعطي ساعات كاملة أو نصفاً؛ غير ذلك ليس طول جلسة حقيقياً.
String? courseSessionLength({required int hours, required int sessions}) {
  if (hours <= 0 || sessions <= 1 || (hours * 2) % sessions != 0) return null;
  final halves = hours * 2 ~/ sessions;
  if (halves == 0) return null;
  if (halves == 1) return 'half_hour'.tr;
  final whole = halves ~/ 2;
  if (halves.isEven) return pluralTr('hours_unit', whole);
  final base = whole == 1 ? 'one_hour_short'.tr : pluralTr('hours_unit', whole);
  return 'and_a_half'.trParams({'hours': base});
}
