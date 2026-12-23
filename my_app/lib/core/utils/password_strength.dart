enum PasswordStrength { tooShort, weak, medium, strong }

/// تقدير بسيط من الطول وتنوّع الأحرف (أي لغة). نصيحة للمستخدم لا شرط.
PasswordStrength passwordStrength(String password, {int minLength = 6}) {
  if (password.length < minLength) return PasswordStrength.tooShort;
  // «aaaaaaaaaa» و«1212121212» طويلة لكنها سهلة.
  if (password.split('').toSet().length < 4) return PasswordStrength.weak;
  final kinds = [
    RegExp(r'\p{Nd}', unicode: true),
    RegExp(r'\p{Lu}', unicode: true),
    RegExp(r'[\p{Ll}\p{Lo}]', unicode: true),
    RegExp(r'[^\p{L}\p{Nd}]', unicode: true),
  ].where((kind) => kind.hasMatch(password)).length;
  final score = kinds + (password.length >= 8 ? 1 : 0) + (password.length >= 12 ? 1 : 0);
  if (score >= 4) return PasswordStrength.strong;
  return score >= 3 ? PasswordStrength.medium : PasswordStrength.weak;
}
