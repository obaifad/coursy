import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/responsive/responsive.dart';
import '../theme/app_colors.dart';
import '../theme/app_fonts.dart';

/// لون النافذة حسب ما ستفعله: حذف أو إلغاء أو خروج، سؤال عادي، نجاح.
enum AppDialogTone {
  danger(AppColors.danger, AppColors.dangerSoft),
  primary(AppColors.primaryStrong, AppColors.surfaceVariant),
  success(AppColors.success, AppColors.successSoft);

  const AppDialogTone(this.color, this.soft);

  final Color color;
  final Color soft;
}

/// النافذة الموحّدة لكل التطبيق: أيقونة في دائرة، سؤال قصير، وزران يقول كل منهما ما سيحدث
/// («إلغاء الحجز» / «تراجع»، لا «تأكيد» / «إلغاء»).
class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.icon,
    required this.title,
    required this.confirmLabel,
    required this.onConfirm,
    this.message,
    this.detail,
    this.cancelLabel,
    this.onCancel,
    this.tone = AppDialogTone.primary,
  });

  final IconData icon;
  final String title;
  final String? message;

  /// ما تخصّه النافذة (الدورة، رقم المعهد…) بين النص والزرين.
  final Widget? detail;
  final String confirmLabel;
  final VoidCallback onConfirm;

  /// null = زر واحد بعرض النافذة.
  final String? cancelLabel;
  final VoidCallback? onCancel;
  final AppDialogTone tone;

  /// يسأل ويرجع true فقط إن ضُغط زر التنفيذ (الرجوع والضغط خارجها = false).
  static Future<bool> confirm({
    required IconData icon,
    required String title,
    required String confirmLabel,
    required String cancelLabel,
    String? message,
    Widget? detail,
    AppDialogTone tone = AppDialogTone.primary,
    bool barrierDismissible = true,
  }) async {
    final result = await Get.dialog<bool>(
      Builder(
        builder: (context) => AppDialog(
          icon: icon,
          title: title,
          message: message,
          detail: detail,
          tone: tone,
          confirmLabel: confirmLabel,
          onConfirm: () => Navigator.of(context).pop(true),
          cancelLabel: cancelLabel,
          onCancel: () => Navigator.of(context).pop(false),
        ),
      ),
      barrierDismissible: barrierDismissible,
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: math.min(400, ResponsiveModals.dialogMaxWidth(context))),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(color: tone.soft, shape: BoxShape.circle),
                  child: Icon(icon, size: 32, color: tone.color),
                ),
              ),
              const SizedBox(height: 14),
              Semantics(
                header: true,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppFonts.tajawal(
                    fontSize: AppTextSize.xl,
                    fontWeight: FontWeight.w800,
                    height: 1.35,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (message != null) ...[
                const SizedBox(height: 6),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: AppFonts.tajawal(fontSize: AppTextSize.md, height: 1.6, color: AppColors.textSecondary),
                ),
              ],
              if (detail != null) ...[const SizedBox(height: 14), detail!],
              const SizedBox(height: 18),
              _buttons(),
            ],
          ),
        ),
      ),
    );
  }

  static final TextStyle _labelStyle = AppFonts.tajawal(
    fontSize: AppTextSize.md,
    fontWeight: FontWeight.w800,
    height: 1.3,
  );
  static const EdgeInsets _buttonPadding = EdgeInsets.symmetric(horizontal: 10, vertical: 8);
  static const double _gap = 10;

  Widget _buttons() {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm));
    final confirm = FilledButton(
      onPressed: onConfirm,
      style: FilledButton.styleFrom(
        // النجاح أخضر في الأيقونة فقط، وزره بلون التطبيق.
        backgroundColor: tone == AppDialogTone.danger ? AppColors.danger : AppColors.primaryStrong,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 52),
        padding: _buttonPadding,
        shape: shape,
        textStyle: _labelStyle,
      ),
      child: Text(confirmLabel, textAlign: TextAlign.center),
    );
    final label = cancelLabel;
    if (label == null) return confirm;
    final cancel = TextButton(
      onPressed: onCancel,
      style: TextButton.styleFrom(
        backgroundColor: AppColors.surfaceVariant,
        foregroundColor: AppColors.primaryInk,
        minimumSize: const Size(0, 52),
        padding: _buttonPadding,
        shape: shape,
        textStyle: _labelStyle,
      ),
      child: Text(label, textAlign: TextAlign.center),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final each = (constraints.maxWidth - _gap) / 2 - _buttonPadding.horizontal;
        // نص طويل أو خط كبير: الزران فوق بعضهما بدل كسر الكلمة داخل زر ضيق.
        if (!_fits(context, confirmLabel, each) || !_fits(context, label, each)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              confirm,
              const SizedBox(height: _gap),
              cancel,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: confirm),
            const SizedBox(width: _gap),
            Expanded(child: cancel),
          ],
        );
      },
    );
  }

  static bool _fits(BuildContext context, String text, double width) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: _labelStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final fits = painter.width <= width;
    painter.dispose();
    return fits;
  }
}

/// سؤال الخروج من الحساب، نفسه في «حسابي» وصفحة تأكيد البريد أو الرقم.
Future<bool> confirmLogoutDialog() => AppDialog.confirm(
  icon: Icons.logout_rounded,
  tone: AppDialogTone.danger,
  title: 'logout_confirm_title'.tr,
  message: 'logout_confirm_message'.tr,
  confirmLabel: 'logout'.tr,
  cancelLabel: 'logout_stay'.tr,
);
