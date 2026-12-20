import 'package:flutter/services.dart';

/// كتابة التاريخ باليد: «يوم/شهر/سنة» مع إدخال «/» تلقائياً، ويُقبل أيضاً «سنة/شهر/يوم» (مثل 2000/9/1).
/// الأرقام العربية (٠-٩) والفاصلات «-» و«.» تتحوّل إلى أرقام لاتينية و«/».
abstract final class TypedDate {
  static const _arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  static const _persianDigits = '۰۱۲۳۴۵۶۷۸۹';

  /// يحوّل النص المكتوب إلى صيغة مرتّبة أثناء الكتابة (بلا «/» زائدة في النهاية).
  static String format(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final ar = _arabicDigits.indexOf(ch);
      final fa = _persianDigits.indexOf(ch);
      if (ar >= 0) {
        buffer.write(ar);
      } else if (fa >= 0) {
        buffer.write(fa);
      } else if (RegExp(r'\d').hasMatch(ch)) {
        buffer.write(ch);
      } else if ('/-.\\ ،,'.contains(ch)) {
        buffer.write('/');
      }
    }
    final raw = buffer.toString().replaceAll(RegExp(r'/+'), '/').replaceFirst(RegExp(r'^/'), '');

    final groups = <String>[];
    var current = '';
    // null: لم يتّضح بعد (أول خانة 19xx/20xx قد تكون سنة أو يوماً 19/20).
    bool? yearFirst;
    int limit(int index) {
      if (index == 0) return yearFirst == true ? 4 : 2;
      if (index == 1) return 2;
      return yearFirst == true ? 2 : 4;
    }

    void push() {
      groups.add(current);
      current = '';
    }

    for (final ch in raw.split('')) {
      if (ch == '/') {
        if (current.isEmpty || groups.length >= 2) continue;
        if (groups.isEmpty) yearFirst = current.length == 4;
        push();
        continue;
      }
      if (groups.isEmpty && yearFirst == null) {
        final maybeYear = current.length >= 2 && (current.startsWith('19') || current.startsWith('20'));
        if (current.length < 2 || (maybeYear && current.length < 4)) {
          current += ch;
          continue;
        }
        if (maybeYear) {
          // رقم خامس بلا «/»: كانت «يوم شهر» (مثل 2005 1990 → 20/05/1990).
          yearFirst = false;
          final dayMonth = current;
          current = dayMonth.substring(0, 2);
          push();
          current = dayMonth.substring(2);
        } else {
          yearFirst = false;
        }
      }
      if (current.length >= limit(groups.length)) {
        if (groups.length >= 2) continue; // اكتمل آخر جزء: لا أرقام زائدة.
        push();
      }
      current += ch;
    }
    // «/» كتبها المستخدم بعد جزء مكتمل تبقى ظاهرة (وإلا يضيع الفاصل قبل الجزء التالي).
    final keepTrailingSlash = raw.endsWith('/') && current.isEmpty && groups.isNotEmpty && groups.length <= 2;
    return [...groups, if (current.isNotEmpty) current].join('/') + (keepTrailingSlash ? '/' : '');
  }

  /// تاريخ صالح من النص (يوم/شهر/سنة أو سنة/شهر/يوم)، أو null إن لم يكتمل أو لم يكن تاريخاً حقيقياً.
  static DateTime? parse(String text) {
    final parts = format(text).split('/');
    if (parts.length == 3 && parts.every((p) => p.isNotEmpty)) {
      final yearFirst = parts[0].length == 4;
      if (yearFirst || parts[2].length == 4) {
        final date = _build(
          int.parse(yearFirst ? parts[0] : parts[2]),
          int.parse(parts[1]),
          int.parse(yearFirst ? parts[2] : parts[0]),
        );
        if (date != null) return date;
      }
    }
    // ثمانية أرقام متتالية بالسنة أولاً (20000901): تُقرأ سنة/شهر/يوم.
    final digits = parts.join();
    if (digits.length == 8 && (digits.startsWith('19') || digits.startsWith('20'))) {
      return _build(
        int.parse(digits.substring(0, 4)),
        int.parse(digits.substring(4, 6)),
        int.parse(digits.substring(6)),
      );
    }
    return null;
  }

  static DateTime? _build(int y, int m, int d) {
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    final date = DateTime(y, m, d);
    // 31/2 يصبح 3/3 في DateTime — ليس تاريخاً حقيقياً.
    if (date.year != y || date.month != m || date.day != d) return null;
    return date;
  }

  /// الصيغة المعروضة بعد الانتهاء: 01/09/2000.
  static String display(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year.toString().padLeft(4, '0')}';
}

/// يرتّب النص أثناء الكتابة ([TypedDate.format]) ويضع المؤشر في نهايته.
class TypedDateInputFormatter extends TextInputFormatter {
  const TypedDateInputFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    // الحذف يبقى كما هو (وإلا لا يُمسح «/»).
    if (newValue.text.length < oldValue.text.length) return newValue;
    final text = TypedDate.format(newValue.text);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
