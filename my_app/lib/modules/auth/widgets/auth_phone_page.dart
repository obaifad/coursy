import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import 'login_hero_header.dart';
import 'login_page_metrics.dart';
import 'register_form_widgets.dart';

/// هيكل شاشتي الدخول والتسجيل على الهاتف: رأس بعرض الشاشة وبطاقة طافية فوق حافته.
class AuthPhonePage extends StatelessWidget {
  const AuthPhonePage({super.key, required this.metrics, required this.header, required this.child});

  final LoginPageMetrics metrics;
  final LoginHeroHeader header;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // شريط الحالة يبقى بنفسجياً حتى بعد تمرير الرأس، فتبقى أيقوناته البيضاء مقروءة.
        ColoredBox(
          color: LoginHeroHeader.topColor,
          child: SizedBox(width: double.infinity, height: MediaQuery.paddingOf(context).top),
        ),
        Expanded(
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: metrics.maxContentWidth),
                      child: child,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// زران تحت البطاقة: متجاوران، وفوق بعض إذا لم يتسع أحد النصين (خط كبير أو شاشة ضيقة).
class AuthButtonPair extends StatelessWidget {
  const AuthButtonPair({super.key, required this.first, required this.second});

  final RegisterGhostButton first;
  final RegisterGhostButton second;

  static const double _gap = 10;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = (constraints.maxWidth - _gap) / 2 - RegisterGhostButton.compactPadding * 2 - 2;
        final sideBySide = [first, second].every((button) => _width(context, button.label) <= room);
        if (!sideBySide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              first,
              const SizedBox(height: _gap),
              second,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: first),
            const SizedBox(width: _gap),
            Expanded(child: second),
          ],
        );
      },
    );
  }

  double _width(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: RegisterGhostButton.labelStyle(AppColors.primaryInk)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }
}
