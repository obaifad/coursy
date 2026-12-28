part of '../design_system.dart';

/// زر الرجوع في كل التطبيق: دائرة بيضاء وسهم داكن، فوق أي خلفية. مساحة اللمس 48.
///
/// الشاشات ذات [AppBar] العادي تأخذه من السمة نفسها ([AppBackCircle] في `actionIconTheme`).
class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key, this.onPressed, this.tooltip});

  /// null = إغلاق الشاشة الحالية.
  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip ?? MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      icon: const AppBackCircle(),
    );
  }
}

/// رسم زر الرجوع وحده (بلا لمس).
class AppBackCircle extends StatelessWidget {
  const AppBackCircle({super.key});

  static const double size = 40;

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Color(0x1F1A1A2E), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: SizedBox.square(
        dimension: size,
        // arrow_back ينعكس مع اتجاه اللغة: → بالعربية.
        child: Icon(Icons.arrow_back_rounded, size: 22, color: AppColors.textPrimary),
      ),
    );
  }
}
