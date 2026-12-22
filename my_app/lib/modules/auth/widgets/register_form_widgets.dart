import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../../theme/app_fonts.dart';
import '../../../core/locale/locale_rebuild.dart';
import '../../../core/models/app_models.dart';
import '../../../widgets/app_selection_sheet.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/app_widgets.dart';
import '../../../widgets/design_system.dart';
import '../../../widgets/interest_picker_sheet.dart';
import 'login_page_metrics.dart';
import '../../../core/utils/typed_date.dart';
import '../../../theme/app_motion.dart';

/// خلفية ناعمة متدرجة لشاشة التسجيل.
abstract final class RegisterDecor {
  static const LinearGradient background = LinearGradient(
    colors: [Color(0xFFF3F1FF), Color(0xFFE9E6FF), AppColors.surfaceSoft],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // نص أبيض فوق طرفي التدرّج بتباين ≥ 5.4:1 (كان primaryLight يعطي 3.2:1 فقط).
  static const LinearGradient button = LinearGradient(
    colors: [AppColors.primaryStrong, AppColors.primaryInk],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static List<BoxShadow> get cardShadow => const [
    BoxShadow(color: AppColors.shadowPrimary, blurRadius: 28, offset: Offset(0, 14)),
    BoxShadow(color: AppColors.shadowNeutral, blurRadius: 10, offset: Offset(0, 4)),
  ];

  static TextStyle heading(BuildContext context) {
    return AppFonts.tajawal(fontSize: AppTextSize.xxl, fontWeight: FontWeight.w800, color: AppColors.textPrimary);
  }

  static TextStyle subheading(BuildContext context) {
    return AppFonts.tajawal(
      fontSize: AppTextSize.md,
      fontWeight: FontWeight.w500,
      color: AppColors.textSecondary,
      height: 1.4,
    );
  }

  static TextStyle sectionLabel() {
    return AppFonts.tajawal(
      fontSize: AppTextSize.sm,
      fontWeight: FontWeight.w700,
      color: AppColors.primaryInk,
      letterSpacing: 0.2,
    );
  }

  static InputDecoration fieldDecoration({
    required String label,
    String? hint,
    String? errorText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    bool focused = false,
  }) {
    final borderColor = focused ? AppColors.primary : AppColors.borderNeutral;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      errorText: errorText,
      floatingLabelBehavior: FloatingLabelBehavior.auto,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: focused ? AppColors.primary.withValues(alpha: 0.04) : Colors.white,
      labelStyle: AppFonts.tajawal(
        fontWeight: FontWeight.w700,
        color: focused ? AppColors.primaryInk : AppColors.textSecondary,
      ),
      floatingLabelStyle: AppFonts.tajawal(fontWeight: FontWeight.w700, color: AppColors.primaryInk),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: const BorderSide(color: AppColors.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: BorderSide(color: AppColors.danger, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    );
  }
}

/// غلاف أبيض بعرض ثابت — يُستخدم على الموبايل فقط عند الحاجة.
class AuthUnifiedShell extends StatelessWidget {
  const AuthUnifiedShell({super.key, required this.metrics, required this.child});

  final LoginPageMetrics metrics;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: metrics.maxContentWidth),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.md),
            boxShadow: RegisterDecor.cardShadow,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: metrics.horizontalPadding, vertical: metrics.formVerticalPadding),
            child: child,
          ),
        ),
      ),
    );
  }
}

class RegisterFloatingCard extends StatelessWidget {
  const RegisterFloatingCard({super.key, required this.child, this.elevated = true});

  final Widget child;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    if (!elevated) return child;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: RegisterDecor.cardShadow,
      ),
      child: child,
    );
  }
}

class RegisterSegmentedProgress extends StatelessWidget {
  const RegisterSegmentedProgress({super.key, required this.currentStep});
  final int currentStep;

  static const _labels = ['register_step_personal', 'register_step_security', 'register_step_interests'];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: List.generate(3, (i) {
            final active = i <= currentStep;
            final current = i == currentStep;
            return Expanded(
              child: Padding(
                padding: EdgeInsetsDirectional.only(start: i == 0 ? 0 : 4, end: i == 2 ? 0 : 4),
                child: AnimatedContainer(
                  duration: AppMotion.normal,
                  curve: Curves.easeOutCubic,
                  height: 6,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    gradient: active
                        ? (current
                              ? RegisterDecor.button
                              : const LinearGradient(colors: [AppColors.primaryLight, AppColors.primaryLight]))
                        : null,
                    color: active ? null : AppColors.indicatorFill,
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 14),
        Row(
          children: List.generate(3, (i) {
            final active = i == currentStep;
            final done = i < currentStep;
            return Expanded(
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: AppMotion.normal,
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: active || done ? AppColors.primary : AppColors.indicatorFill,
                      border: Border.all(color: active ? AppColors.primary : Colors.transparent, width: 2),
                    ),
                    child: Center(
                      child: done
                          ? const Icon(Icons.check_rounded, color: Colors.white, size: 16)
                          : Text(
                              '${i + 1}',
                              style: AppFonts.tajawal(
                                color: active ? Colors.white : AppColors.textSecondary,
                                fontWeight: FontWeight.w700,
                                fontSize: AppTextSize.sm,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _labels[i].tr,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.tajawal(
                      fontSize: AppTextSize.xs,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? AppColors.primaryInk : AppColors.textSecondary,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ],
    );
  }
}

class RegisterFloatingField extends StatefulWidget {
  const RegisterFloatingField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.errorText,
    this.keyboardType,
    this.obscureText = false,
    this.inputFormatters,
    this.textInputAction,
    this.prefixIcon,
    this.suffixIcon,
    this.onChanged,
    this.onSubmitted,
    this.readOnly = false,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? errorText;
  final TextInputType? keyboardType;
  final bool obscureText;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final ValueChanged<String>? onChanged;

  /// زر «تم» في لوحة المفاتيح (مثلاً كلمة مرور الدخول ترسل النموذج).
  final ValueChanged<String>? onSubmitted;
  final bool readOnly;

  @override
  State<RegisterFloatingField> createState() => _RegisterFloatingFieldState();
}

class _RegisterFloatingFieldState extends State<RegisterFloatingField> {
  final _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  void _onFocusChanged() => setState(() => _focused = _focusNode.hasFocus);

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      focusNode: _focusNode,
      keyboardType: widget.keyboardType,
      obscureText: widget.obscureText,
      inputFormatters: widget.inputFormatters,
      textInputAction: widget.textInputAction,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      readOnly: widget.readOnly,
      style: AppFonts.tajawal(fontWeight: FontWeight.w700, fontSize: AppTextSize.lg),
      decoration: RegisterDecor.fieldDecoration(
        label: widget.label,
        hint: widget.hint,
        errorText: widget.errorText,
        focused: _focused,
        prefixIcon: widget.prefixIcon == null
            ? null
            : Icon(widget.prefixIcon, color: _focused ? AppColors.primary : AppColors.textSecondary),
        suffixIcon: widget.suffixIcon,
      ),
    );
  }
}

class RegisterGradientButton extends StatelessWidget {
  const RegisterGradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.success = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool success;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading && !success;
    return AnimatedOpacity(
      opacity: enabled || loading || success ? 1 : 0.65,
      duration: AppMotion.fast,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: (enabled || loading || success)
              ? RegisterDecor.button
              : const LinearGradient(colors: [Color(0xFFB8B5E8), Color(0xFFB8B5E8)]),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          boxShadow: (enabled || loading || success)
              ? const [BoxShadow(color: AppColors.shadowPrimaryStrong, blurRadius: 16, offset: Offset(0, 8))]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: enabled ? onPressed : null,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: SizedBox(
              height: 52,
              child: Center(
                child: loading
                    ? const SizedBox(width: 22, height: 22, child: AppInlineLoader(color: Colors.white))
                    : success
                    ? const Icon(Icons.check_rounded, color: Colors.white, size: 28)
                    // FittedBox: نص طويل + تكبير خط الجهاز على شاشة ضيقة قد لا يتسع بسطر واحد
                    // ضمن الارتفاع الثابت (52) — نصغّره بدل قصّه على سطرين.
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: AppFonts.tajawal(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: AppTextSize.lg,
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

class RegisterGhostButton extends StatelessWidget {
  const RegisterGhostButton({super.key, required this.label, required this.onPressed, this.primaryText = false});

  final String label;
  final VoidCallback? onPressed;
  final bool primaryText;

  @override
  Widget build(BuildContext context) {
    final color = primaryText ? AppColors.primary : AppColors.textSecondary;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        foregroundColor: color,
        side: BorderSide(color: primaryText ? AppColors.primary.withValues(alpha: 0.35) : AppColors.borderNeutral),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
        backgroundColor: Colors.transparent,
      ),
      child: Text(
        label,
        style: AppFonts.tajawal(fontWeight: FontWeight.w700, fontSize: AppTextSize.lg, color: color),
      ),
    );
  }
}

class RegisterChoiceChip extends StatelessWidget {
  const RegisterChoiceChip({super.key, required this.label, required this.selected, required this.onTap, this.leading});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.fast,
      curve: Curves.easeOut,
      child: Material(
        color: selected ? AppColors.primaryStrong : AppColors.indicatorFill,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 8)],
                Text(
                  label,
                  style: AppFonts.tajawal(
                    fontWeight: FontWeight.w700,
                    fontSize: AppTextSize.sm,
                    color: selected ? Colors.white : AppColors.textBody,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showCityPickerSheet({
  required BuildContext context,
  required List<CityModel> cities,
  required int? initialSelected,
  required ValueChanged<int> onPick,
}) {
  return showAppSelectionSheet<int>(
    context: context,
    title: 'pick_city'.tr,
    titleIcon: Icons.location_city_outlined,
    selected: initialSelected,
    onSelected: onPick,
    options: [
      for (final city in cities)
        AppSheetOption<int>(value: city.id, label: city.name, icon: Icons.location_city_rounded),
    ],
  );
}

class RegisterCityPicker extends StatelessWidget {
  const RegisterCityPicker({
    super.key,
    required this.cities,
    required this.selectedId,
    required this.onChanged,
    this.loading = false,
    this.errorText,
    this.onReload,
  });

  final List<CityModel> cities;
  final int? selectedId;
  final ValueChanged<int> onChanged;
  final bool loading;
  final String? errorText;
  final VoidCallback? onReload;

  @override
  Widget build(BuildContext context) {
    return LocaleRebuild(
      builder: (context) {
        final label = '${'city'.tr} *';

        if (loading && cities.isEmpty) {
          return Skeletonizer(
            enabled: true,
            child: InputDecorator(
              decoration: RegisterDecor.fieldDecoration(
                label: label,
                prefixIcon: const Icon(Icons.location_city_outlined, color: AppColors.primary),
              ),
              child: Text('loading_cities'.tr, style: AppFonts.tajawal(color: AppColors.textSecondary)),
            ),
          );
        }

        if (cities.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InputDecorator(
                decoration: RegisterDecor.fieldDecoration(
                  label: label,
                  errorText: errorText ?? 'connection_error'.tr,
                  prefixIcon: const Icon(Icons.location_city_outlined, color: AppColors.primary),
                ),
                child: Text('pick_city'.tr, style: AppFonts.tajawal(color: AppColors.textSecondary)),
              ),
              if (onReload != null) ...[
                const SizedBox(height: 8),
                RegisterGhostButton(label: 'reload_cities'.tr, onPressed: onReload),
              ],
            ],
          );
        }

        final selected = cities.where((c) => c.id == selectedId).firstOrNull;

        return InkWell(
          onTap: () {
            showCityPickerSheet(context: context, cities: cities, initialSelected: selectedId, onPick: onChanged);
          },
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: InputDecorator(
            decoration: RegisterDecor.fieldDecoration(
              label: label,
              errorText: errorText,
              prefixIcon: const Icon(Icons.location_city_outlined, color: AppColors.primary),
              suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textSecondary),
            ),
            child: Text(
              selected?.name ?? 'pick_city'.tr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.tajawal(
                fontWeight: FontWeight.w700,
                color: selected == null ? AppColors.textSecondary : AppColors.textPrimary,
              ),
            ),
          ),
        );
      },
    );
  }
}

class RegisterInterestPicker extends StatelessWidget {
  const RegisterInterestPicker({
    super.key,
    required this.categories,
    required this.selectedIds,
    required this.onApply,
    this.loading = false,
    this.errorText,
    this.onReload,
  });

  final List<CategoryModel> categories;
  final List<int> selectedIds;
  final ValueChanged<List<int>> onApply;
  final bool loading;
  final String? errorText;
  final VoidCallback? onReload;

  @override
  Widget build(BuildContext context) {
    return LocaleRebuild(
      builder: (context) {
        if (loading) {
          return Skeletonizer(
            enabled: true,
            child: InputDecorator(
              decoration: RegisterDecor.fieldDecoration(
                label: 'interests_optional'.tr,
                prefixIcon: const Icon(Icons.interests_rounded, color: AppColors.primary),
              ),
              child: Text('pick_interests'.tr, style: AppFonts.tajawal(color: AppColors.textSecondary)),
            ),
          );
        }

        if (categories.isEmpty) {
          // لا تصنيفات في الخادم بعد (والحقل اختياري): نخفيه بدل «تعذر الاتصال بالخادم» — الخطأ يظهر
          // فقط حين فشل التحميل فعلاً.
          if (errorText == null && selectedIds.isEmpty) return const SizedBox.shrink();
          final summary = selectedIds.isEmpty ? 'pick_interests'.tr : interestSelectionSummary(categories, selectedIds);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InputDecorator(
                decoration: RegisterDecor.fieldDecoration(
                  label: 'interests_optional'.tr,
                  errorText: errorText,
                  prefixIcon: const Icon(Icons.interests_rounded, color: AppColors.primary),
                ),
                child: Text(
                  summary,
                  style: AppFonts.tajawal(
                    color: selectedIds.isEmpty ? AppColors.textSecondary : AppColors.textPrimary,
                    fontWeight: selectedIds.isEmpty ? FontWeight.w400 : FontWeight.w700,
                  ),
                ),
              ),
              if (onReload != null) ...[
                const SizedBox(height: 8),
                RegisterGhostButton(label: 'reload_interests'.tr, onPressed: onReload),
              ],
            ],
          );
        }

        final summary = interestSelectionSummary(categories, selectedIds);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () {
                showInterestPickerSheet(
                  context: context,
                  categories: categories,
                  initialSelected: selectedIds.toSet(),
                  onApply: (ids) => onApply(ids.toList()),
                );
              },
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: InputDecorator(
                decoration: RegisterDecor.fieldDecoration(
                  label: 'interests_optional'.tr,
                  errorText: errorText,
                  prefixIcon: const Icon(Icons.interests_rounded, color: AppColors.primary),
                  suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textSecondary),
                ),
                child: Text(
                  summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.tajawal(
                    fontWeight: FontWeight.w700,
                    color: selectedIds.isEmpty ? AppColors.textSecondary : AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            // إشعارات الدورات الجديدة تتبع الاهتمامات فقط (لا المدينة): بلا اهتمامات لا يصل أيّ منها.
            const InterestsNotifyHint(),
          ],
        );
      },
    );
  }
}

/// سطر تحت حقل الاهتمامات: الخادم يرسل إشعار «دورة جديدة» لمن اختار تصنيفها فقط.
class InterestsNotifyHint extends StatelessWidget {
  const InterestsNotifyHint({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 6, start: 4, end: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppFirstLineIcon(
            Icons.notifications_active_outlined,
            size: 15,
            color: AppColors.textSecondary,
            textStyle: AppFonts.tajawal(fontSize: 13, height: 1.4),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'interests_notify_hint'.tr,
              style: AppFonts.tajawal(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class RegisterInterestChips extends StatelessWidget {
  const RegisterInterestChips({
    super.key,
    required this.categories,
    required this.selectedIds,
    required this.onToggle,
    this.loading = false,
  });

  final List<CategoryModel> categories;
  final List<int> selectedIds;
  final ValueChanged<int> onToggle;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return LocaleRebuild(
      builder: (context) {
        if (loading) {
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(
              5,
              (_) => Container(
                width: 96,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.indicatorFill,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
              ),
            ),
          );
        }

        if (categories.isEmpty) return const SizedBox.shrink();

        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: categories.map((category) {
            final selected = selectedIds.contains(category.id);
            return RegisterChoiceChip(
              label: category.name,
              selected: selected,
              leading: CategoryIcon(category: category, size: 22, borderRadius: BorderRadius.circular(AppRadius.xs)),
              onTap: () => onToggle(category.id),
            );
          }).toList(),
        );
      },
    );
  }
}

/// حقل التاريخ: يُكتب باليد («يوم/شهر/سنة»، تُضاف «/» تلقائياً، ويُقبل «2000/9/1» أيضاً) ويترتّب عند الانتهاء،
/// وأيقونة التقويم تفتح التقويم للاختيار. كان الحقل يفتح نافذة Flutter فقط، وكتابة التاريخ فيها ترفض
/// أي صيغة غير صيغة اللغة بالضبط («التنسيق غير صالح»).
class TypedDateField extends StatefulWidget {
  const TypedDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.firstDate,
    required this.lastDate,
    this.onInvalidChanged,
    this.initialPickerDate,
    this.errorText,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  /// true: في الحقل نص ليس تاريخاً صحيحاً ضمن المدى ([onChanged] يعيد null له وللحقل الفارغ معاً).
  final ValueChanged<bool>? onInvalidChanged;
  final DateTime firstDate;
  final DateTime lastDate;
  final DateTime? initialPickerDate;
  final String? errorText;

  @override
  State<TypedDateField> createState() => _TypedDateFieldState();
}

class _TypedDateFieldState extends State<TypedDateField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.value == null ? '' : TypedDate.display(widget.value!),
  );
  final FocusNode _focus = FocusNode();
  String? _localError;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant TypedDateField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final value = widget.value;
    // قيمة من الخارج (التقويم أو بيانات محفوظة) تختلف عمّا في الحقل: نعرضها.
    if (value != null && TypedDate.parse(_text.text) != value && !_focus.hasFocus) {
      _text.text = TypedDate.display(value);
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  bool _inRange(DateTime d) => !d.isBefore(widget.firstDate) && !d.isAfter(widget.lastDate);

  void _onChanged(String text) {
    final date = TypedDate.parse(text);
    final valid = date != null && _inRange(date);
    widget.onChanged(valid ? date : null);
    widget.onInvalidChanged?.call(!valid && text.trim().isNotEmpty);
    // الخطأ يختفي مع أول تعديل كبقية الحقول، ويعود عند الخروج إن بقي التاريخ غير صحيح.
    if (_localError != null) setState(() => _localError = null);
  }

  /// عند الخروج من الحقل: يترتّب التاريخ الصحيح (01/09/2000)، ويظهر الخطأ لغير الصحيح.
  void _onFocusChange() {
    if (_focus.hasFocus) return;
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _localError = null);
      return;
    }
    final date = TypedDate.parse(text);
    setState(() {
      if (date == null) {
        _localError = 'date_invalid'.tr;
      } else if (!_inRange(date)) {
        _localError = 'date_out_of_range'.tr;
      } else {
        _localError = null;
        _text.text = TypedDate.display(date);
      }
    });
  }

  Future<void> _pick() async {
    _focus.unfocus();
    final current = TypedDate.parse(_text.text);
    final initial = current != null && _inRange(current) ? current : (widget.initialPickerDate ?? widget.lastDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(widget.lastDate) ? widget.lastDate : initial,
      firstDate: widget.firstDate,
      lastDate: widget.lastDate,
      // الكتابة في الحقل نفسه؛ نافذة Flutter للتقويم فقط (كتابتها كانت ترفض الصيغ المألوفة).
      initialEntryMode: DatePickerEntryMode.calendarOnly,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _localError = null;
      _text.text = TypedDate.display(picked);
    });
    widget.onChanged(picked);
    widget.onInvalidChanged?.call(false);
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _text,
      focusNode: _focus,
      keyboardType: TextInputType.datetime,
      // الأرقام من اليسار إلى اليمين حتى بالعربية: «01/09/2000».
      textDirection: TextDirection.ltr,
      textAlign: Directionality.of(context) == TextDirection.rtl ? TextAlign.right : TextAlign.left,
      inputFormatters: [LengthLimitingTextInputFormatter(12), const TypedDateInputFormatter()],
      onChanged: _onChanged,
      onSubmitted: (_) => _focus.unfocus(),
      style: AppFonts.tajawal(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
      decoration: RegisterDecor.fieldDecoration(
        label: widget.label,
        hint: 'date_typed_hint'.tr,
        errorText: _localError ?? widget.errorText,
        prefixIcon: IconButton(
          tooltip: 'pick_date'.tr,
          icon: const Icon(Icons.calendar_today_rounded, color: AppColors.primary),
          onPressed: _pick,
        ),
      ),
    );
  }
}
