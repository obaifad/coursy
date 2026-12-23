import 'package:flutter/services.dart';

/// أين يصل رمز الاستعادة: رسالة SMS لرقم الهاتف، أو رسالة إلى البريد. القيم كما في الـ API.
enum ResetChannel {
  sms,
  email;

  static ResetChannel? fromApi(Object? value) => switch (value?.toString()) {
    'sms' => ResetChannel.sms,
    'email' => ResetChannel.email,
    _ => null,
  };
}

/// رقم أو بريد صالح وموحّد الصيغة، ومعه القناة التي يصل إليها الرمز.
class ResetIdentifier {
  const ResetIdentifier(this.value, this.channel);

  /// ما يُرسل للخادم: `09xxxxxxxx` (كما يُحفظ)، والبريد بأحرف صغيرة.
  final String value;
  final ResetChannel channel;

  static final _email = RegExp(r'^[^@\s]+@[^@\s.]+(\.[^@\s.]+)+$');
  static final _separators = RegExp(r'[\s\-().\u200e\u200f\u202a-\u202e\u2066-\u2069]');

  static ResetIdentifier? parseEmail(String input) {
    final value = asciiDigits(input).trim().toLowerCase();
    return value.length <= 255 && _email.hasMatch(value) ? ResetIdentifier(value, ResetChannel.email) : null;
  }

  static final _syrianMobile = RegExp(r'^(?:(?:\+|00)?9630?|0)?(9[0-9]{8})$');

  /// رقم سوري فقط، ويُرسل دائماً `09xxxxxxxx`. رقم ملصوق أو معبّأ تلقائياً بصيغة `+963…` أو `00963…`
  /// يتحوّل إليها، وكذلك الأرقام العربية. null إن لم يكن رقماً ممكناً.
  static ResetIdentifier? parsePhone(String input) {
    final match = _syrianMobile.firstMatch(asciiDigits(input).replaceAll(_separators, ''));
    return match == null ? null : ResetIdentifier('0${match[1]}', ResetChannel.sms);
  }

  /// نص ليس رقماً: فيه حرف أو @ (كُتب البريد في حقل الرقم).
  static bool looksLikeEmail(String input) => RegExp(r'[@\p{L}]', unicode: true).hasMatch(input);

  @override
  bool operator ==(Object other) => other is ResetIdentifier && other.value == value && other.channel == channel;

  @override
  int get hashCode => Object.hash(value, channel);
}

/// الأرقام العربية (٠-٩) والفارسية (۰-۹) إلى 0-9. طول النص لا يتغيّر.
String asciiDigits(String input) => input.replaceAllMapped(RegExp('[٠-٩۰-۹]'), (m) {
  final code = m[0]!.codeUnitAt(0);
  return String.fromCharCode(0x30 + code - (code >= 0x6F0 ? 0x6F0 : 0x660));
});

/// يحوّل الأرقام العربية أثناء الكتابة.
class AsciiDigitsFormatter extends TextInputFormatter {
  const AsciiDigitsFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: asciiDigits(newValue.text));
}

/// يوقف الكتابة عند 10 أرقام (`09xxxxxxxx`)، أو عند طول الصيغة الدولية إن بدأ بها. النص الملصوق الأطول
/// يبقى كما هو ليظهر خطؤه: قصّه كان سيحوّل رقماً خاطئاً إلى رقم صحيح لشخص آخر.
class PhoneLengthFormatter extends TextInputFormatter {
  const PhoneLengthFormatter();

  static int _maxLength(String compact) {
    if (compact.startsWith('+')) return 14; // +963 0 9xxxxxxxx
    if (compact.startsWith('00')) return 15;
    return 10;
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (ResetIdentifier.looksLikeEmail(newValue.text)) return newValue;
    final compact = asciiDigits(newValue.text).replaceAll(ResetIdentifier._separators, '');
    final typed = newValue.text.length - oldValue.text.length == 1;
    return typed && compact.length > _maxLength(compact) ? oldValue : newValue;
  }
}
