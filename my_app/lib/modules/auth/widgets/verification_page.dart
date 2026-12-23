import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/locale/plural.dart';
import '../../../core/responsive/responsive.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../theme/app_system_ui.dart';
import '../../../widgets/design_system.dart';
import 'verification_orbit.dart';

/// القالب الواحد لشاشات التأكيد (الرقم والبريد): رسمة بمدارات، العنوان والوجهة مع «تغيير…»، ثم خانات
/// الرمز وعدّاد إعادة الإرسال، والزر ثابت أسفل الشاشة. الشاشتان تختلفان في النصوص والرسمة فقط.
///
/// عرض فقط: الشاشة تقرأ متحكّمها داخل Obx وتمرّر القيم.
class VerificationPage extends StatelessWidget {
  const VerificationPage({
    super.key,
    required this.glyph,
    required this.title,
    this.message = '',
    this.placeholder,
    this.value = '',
    this.step,
    this.onLeave,
    this.confirmLogout = false,
    this.change,
    this.code,
    this.error,
    this.resend,
    this.button,
    this.secondary,
    this.body,
  });

  final VerificationGlyph glyph;
  final String title;

  /// نص رمادي، و[value] غامق مكان [placeholder] فيه.
  final String message;
  final String? placeholder;
  final String value;

  /// 0 = قبل إرسال رمز، 1 = إدخال الرمز، null = بلا مؤشر خطوات.
  final int? step;

  /// زر الأعلى. null: بلا زر.
  final VoidCallback? onLeave;

  /// التحقق الإجباري بلا صفحة سابقة: زر الأعلى يخرج من الحساب، بعد التأكيد.
  final bool confirmLogout;
  final VerificationLink? change;
  final Widget? code;
  final String? error;
  final VerificationResend? resend;
  final VerificationButton? button;
  final VerificationLink? secondary;

  /// محتوى إضافي تحت العنوان (تحميل، أو خطأ الاتصال).
  final Widget? body;

  @override
  Widget build(BuildContext context) {
    // فوق الـ Scaffold: داخله تُصفَّر مساحة لوحة المفاتيح بعد تصغير الجسم.
    final typing = context.keyboardInset > 0;
    return AppStatusBar(
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.surfaceVariant, AppColors.surfaceSoft, AppColors.card],
              stops: [0, 0.34, 0.6],
            ),
          ),
          child: SafeArea(
            child: AppMaxWidth(
              maxWidth: ResponsiveModals.dialogMaxWidth(context),
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20, vertical: typing ? 6 : 12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _TopBar(step: step, onLeave: onLeave, confirmLogout: confirmLogout),
                              // أثناء الكتابة تختفي الرسمة: الخانات والزر يبقيان فوق لوحة المفاتيح.
                              if (!typing)
                                VerificationOrbit(
                                  height: (constraints.maxHeight - 420).clamp(170.0, 280.0),
                                  glyph: glyph,
                                ),
                              _heading(typing),
                              if (code != null) Padding(padding: const EdgeInsets.only(top: 6), child: code),
                              if (error != null) VerificationError(error!),
                              if (resend != null) _ResendLine(resend: resend!, compact: typing),
                              if (body != null) body!,
                            ],
                          ),
                          _actions(typing),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _heading(bool compact) => Column(
    children: [
      Text(
        title,
        textAlign: TextAlign.center,
        style: AppFonts.tajawal(
          fontSize: compact ? AppTextSize.xxl : AppTextSize.display,
          fontWeight: FontWeight.w800,
          height: 1.3,
          color: AppColors.textPrimary,
        ),
      ),
      if (message.isNotEmpty) ...[
        const SizedBox(height: 4),
        _EmphasizedText(text: message, placeholder: placeholder, value: value),
      ],
      if (change != null)
        TextButton(
          onPressed: change!.onPressed,
          child: Text(change!.label, style: _linkStyle),
        ),
    ],
  );

  Widget _actions(bool compact) => Padding(
    padding: EdgeInsets.only(top: compact ? 4 : 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (button != null) _PillButton(button!),
        // لوحة المفاتيح مفتوحة: الزر وحده.
        if (!compact && secondary != null) ...[
          const SizedBox(height: 6),
          TextButton(
            onPressed: secondary!.onPressed,
            child: Text(
              secondary!.label,
              textAlign: TextAlign.center,
              style: AppFonts.tajawal(
                fontSize: AppTextSize.md,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class VerificationLink {
  const VerificationLink(this.label, this.onPressed);
  final String label;
  final VoidCallback? onPressed;
}

class VerificationButton {
  const VerificationButton(this.label, this.onPressed, {this.loading = false});
  final String label;
  final VoidCallback onPressed;
  final bool loading;
}

class VerificationResend {
  const VerificationResend({required this.seconds, required this.sending, required this.onPressed});
  final int seconds;
  final bool sending;
  final VoidCallback onPressed;
}

/// يسأل قبل الخروج من الحساب ثم ينفّذه.
Future<void> confirmVerificationLogout(BuildContext context, VoidCallback? onLogout) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('logout_confirm_title'.tr),
      content: Text('logout_confirm_message'.tr),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text('cancel'.tr)),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: Text('logout'.tr),
        ),
      ],
    ),
  );
  if (confirmed ?? false) onLogout?.call();
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.step, required this.onLeave, required this.confirmLogout});
  final int? step;
  final VoidCallback? onLeave;
  final bool confirmLogout;

  @override
  Widget build(BuildContext context) {
    if (onLeave == null) return const SizedBox(height: 48);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        DecoratedBox(
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: AppColors.shadowPrimary, blurRadius: 16, offset: Offset(0, 5))],
          ),
          child: Material(
            color: AppColors.card,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: IconButton(
              tooltip: confirmLogout ? 'logout'.tr : MaterialLocalizations.of(context).backButtonTooltip,
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              onPressed: confirmLogout ? () => confirmVerificationLogout(context, onLeave) : onLeave,
              // ينعكس تلقائياً في العربية فيشير لليمين.
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: AppColors.textPrimary),
            ),
          ),
        ),
        if (step != null)
          Flexible(
            child: Text(
              'verify_step_of'.trParams({'n': '${step! + 1}'}),
              style: AppFonts.tajawal(
                fontSize: AppTextSize.md,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
      ],
    );
  }
}

/// خطأ الإرسال أو الرمز، تحت الخانات.
class VerificationError extends StatelessWidget {
  const VerificationError(this.error, {super.key});
  final String error;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Semantics(
      liveRegion: true,
      child: Text(
        error,
        textAlign: TextAlign.center,
        style: AppFonts.tajawal(
          fontSize: AppTextSize.md,
          fontWeight: FontWeight.w700,
          height: 1.4,
          color: AppColors.dangerText,
        ),
      ),
    ),
  );
}

class _ResendLine extends StatelessWidget {
  const _ResendLine({required this.resend, required this.compact});
  final VerificationResend resend;
  final bool compact;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    // بارتفاع الزر دائماً: لا قفزة حين يتحوّل العدّاد إلى زر.
    constraints: BoxConstraints(minHeight: compact ? 48 : 56),
    child: Center(child: _content()),
  );

  Widget _content() {
    if (resend.sending) return _EmphasizedText(text: 'sending_otp'.tr);
    final seconds = resend.seconds;
    if (seconds > 0) {
      return _EmphasizedText(text: pluralTr('otp_resend_in', seconds), placeholder: '$seconds', value: '$seconds');
    }
    return TextButton(
      onPressed: resend.onPressed,
      child: Text('resend_otp'.tr, style: _linkStyle),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton(this.button);
  final VerificationButton button;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(AppRadius.full));
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(colors: [AppColors.primaryDark, AppColors.primaryStrong]),
        boxShadow: [BoxShadow(color: AppColors.shadowPrimaryStrong, blurRadius: 20, offset: Offset(0, 10))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
          button: true,
          child: InkWell(
            borderRadius: radius,
            onTap: button.loading ? null : button.onPressed,
            child: SizedBox(
              height: 56,
              child: Center(
                child: button.loading
                    ? const SizedBox(width: 22, height: 22, child: AppInlineLoader(color: Colors.white))
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          button.label,
                          maxLines: 1,
                          style: AppFonts.tajawal(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: AppTextSize.xl,
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// رمز التطوير تحت الخانات (نسخة debug فقط).
class VerificationDebugHint extends StatelessWidget {
  const VerificationDebugHint(this.hint, {super.key});
  final String? hint;

  @override
  Widget build(BuildContext context) => hint == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            hint!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.successText, fontWeight: FontWeight.w700),
          ),
        );
}

TextStyle get _linkStyle =>
    AppFonts.tajawal(fontSize: AppTextSize.md, fontWeight: FontWeight.w800, color: AppColors.primaryInk);

/// نص رمادي و[value] غامق مكان [placeholder] فيه (الرقم، البريد، أو الثواني).
class _EmphasizedText extends StatelessWidget {
  const _EmphasizedText({required this.text, this.placeholder, this.value = ''});

  final String text;
  final String? placeholder;
  final String value;

  @override
  Widget build(BuildContext context) {
    final parts = placeholder == null ? [text] : text.split(placeholder!);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: parts.first),
          if (parts.length > 1) ...[
            TextSpan(
              text: value,
              style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.textPrimary),
            ),
            TextSpan(text: parts.skip(1).join(placeholder!)),
          ],
        ],
      ),
      textAlign: TextAlign.center,
      style: AppFonts.tajawal(
        fontSize: AppTextSize.md,
        fontWeight: FontWeight.w500,
        height: 1.5,
        color: AppColors.textSecondary,
      ),
    );
  }
}
