import 'package:flutter/material.dart';

import '../../../core/responsive/responsive.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_fonts.dart';
import '../../../theme/app_system_ui.dart';
import '../../../widgets/clipped_text.dart';
import '../../../widgets/design_system.dart';
import '../../auth/widgets/login_hero_header.dart';

/// رأس «تعديل الملف الشخصي» و«الإعدادات»: زر الرجوع والعنوان ثابتان فوق المحتوى، وخلفهما شريط الحالة.
class ProfileTopBar extends StatelessWidget {
  const ProfileTopBar({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: LoginHeroHeader.topColor,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, MediaQuery.paddingOf(context).top + 4, 12, 4),
        child: Row(
          children: [
            const AppBackButton(),
            Expanded(
              child: Semantics(
                header: true,
                child: ClippedText(
                  title,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: AppFonts.tajawal(fontSize: AppTextSize.xl, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ),
            const SizedBox(width: 48),
          ],
        ),
      ),
    );
  }
}

/// صفحة بهذا الرأس: خلفيته تمرّ وراء [header] (نص أبيض، اختياري) وتنزل قليلاً خلف أول بطاقة.
class ProfileHeaderPage extends StatelessWidget {
  const ProfileHeaderPage({
    super.key,
    required this.title,
    required this.children,
    this.header,
    this.listKey,
    this.maxWidth,
    this.bottomPadding,
  });

  final String title;
  final Widget? header;
  final List<Widget> children;

  /// يتغيّر مع خطوات الصفحة فتبدأ كل خطوة من أعلاها.
  final Key? listKey;
  final double? maxWidth;
  final double? bottomPadding;

  static const double _cardOverlap = 48;

  @override
  Widget build(BuildContext context) {
    Widget constrained(Widget child) => AppMaxWidth(
      maxWidth: maxWidth,
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: child),
    );
    return AppStatusBar(
      lightIcons: true,
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: Column(
          children: [
            ProfileTopBar(title: title),
            Expanded(
              child: ListView(
                key: listKey,
                physics: const ClampingScrollPhysics(),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.only(bottom: bottomPadding ?? AppLayout.scrollBottomInset(context)),
                children: [
                  CustomPaint(
                    painter: const ProfileHeaderPainter(_cardOverlap),
                    child: header == null
                        ? const SizedBox(height: 8)
                        : constrained(Padding(padding: const EdgeInsets.only(top: 8, bottom: 20), child: header)),
                  ),
                  for (final child in children) constrained(child),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// خلفية الرأس البنفسجية، وتنزل [overlap] تحته خلف أول بطاقة.
class ProfileHeaderPainter extends CustomPainter {
  const ProfileHeaderPainter(this.overlap);

  final double overlap;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & Size(size.width, size.height + overlap);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        rect,
        bottomLeft: const Radius.circular(AppRadius.lg),
        bottomRight: const Radius.circular(AppRadius.lg),
      ),
      Paint()..shader = LoginHeroHeader.gradient.createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant ProfileHeaderPainter oldDelegate) => oldDelegate.overlap != overlap;
}

/// تكملة لون الرأس خلف أعلى أول بطاقة فقط (لا بطول الصفحة).
class ProfileBackdropPainter extends CustomPainter {
  const ProfileBackdropPainter(this.height);

  final double height;

  @override
  void paint(Canvas canvas, Size size) => ProfileHeaderPainter(height).paint(canvas, Size(size.width, 0));

  @override
  bool shouldRepaint(covariant ProfileBackdropPainter oldDelegate) => oldDelegate.height != height;
}

/// شريط أبيض ثابت أسفل الصفحة للزر الأساسي.
class PageBottomBar extends StatelessWidget {
  const PageBottomBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.card,
        boxShadow: [
          BoxShadow(color: AppColors.shadowPrimary, blurRadius: 18, offset: Offset(0, -6)),
          BoxShadow(color: AppColors.shadowNeutral, blurRadius: 8, offset: Offset(0, -2)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: AppMaxWidth(
          maxWidth: ResponsiveModals.dialogMaxWidth(context),
          child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: child),
        ),
      ),
    );
  }
}

/// بطاقة بيضاء فيها أسطر بينها خط رفيع، وفوقها عنوان اختياري.
class ProfileRowsCard extends StatelessWidget {
  const ProfileRowsCard({super.key, required this.children, this.title});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(6, 18, 6, 8),
            child: Semantics(header: true, child: Text(title!, style: AppTypography.sectionTitle())),
          ),
        Material(
          color: AppColors.card,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(
            borderRadius: AppCorners.md,
            side: BorderSide(color: AppColors.borderNeutral),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, child) in children.indexed) ...[
                if (i > 0) const Divider(height: 1, thickness: 1, indent: 14, endIndent: 14, color: AppColors.surface),
                child,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// مربع الأيقونة في بداية السطر.
class ProfileRowIcon extends StatelessWidget {
  const ProfileRowIcon(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(AppRadius.xs)),
      child: Icon(icon, color: AppColors.primaryInk, size: 20),
    );
  }
}
