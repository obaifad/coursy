import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/models/json_helpers.dart';
import '../modules/auth/widgets/register_form_widgets.dart';
import '../theme/app_colors.dart';
import '../theme/app_fonts.dart';
import 'app_selection_sheet.dart';
import 'gender_picker.dart';

/// ورقة تاريخ الميلاد بثلاث عجلات. [onClear] يُظهر «مسح التاريخ».
Future<void> showBirthDateSheet({
  required BuildContext context,
  required DateTime initial,
  required DateTime firstDate,
  required DateTime lastDate,
  required ValueChanged<DateTime> onConfirm,
  VoidCallback? onClear,
}) {
  return showAppFloatingSheet(
    context: context,
    builder: (_) => _BirthDateSheet(
      initial: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      onConfirm: onConfirm,
      onClear: onClear,
    ),
  );
}

/// حقل تاريخ الميلاد: يعرض «14 أيار 2007»، والضغط عليه يفتح ورقة بثلاث عجلات (يوم، شهر، سنة).
/// لا يُكتب باليد، فلا يمكن إدخال تاريخ غير حقيقي أو خارج المدى.
class BirthDateField extends StatelessWidget {
  const BirthDateField({
    super.key,
    required this.value,
    required this.onChanged,
    required this.firstDate,
    required this.lastDate,
    required this.initialDate,
    this.optional = false,
    this.canClear = false,
    this.errorText,
  });

  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime firstDate;
  final DateTime lastDate;

  /// ما تبدأ عنده العجلات حين لا تاريخ محفوظاً.
  final DateTime initialDate;
  final bool optional;

  /// يظهر «مسح التاريخ» في الورقة.
  final bool canClear;
  final String? errorText;

  void _open(BuildContext context) {
    FocusManager.instance.primaryFocus?.unfocus();
    showBirthDateSheet(
      context: context,
      initial: value ?? initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      onConfirm: onChanged,
      onClear: canClear && value != null ? () => onChanged(null) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final date = value;
    final hasError = errorText != null;
    final radius = BorderRadius.circular(AppRadius.sm);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldCaption(label: 'birth_date'.tr, optional: optional),
        Semantics(
          button: true,
          label: 'birth_date'.tr,
          child: Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(color: hasError ? AppColors.danger : AppColors.borderNeutral),
            ),
            child: InkWell(
              borderRadius: radius,
              onTap: () => _open(context),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(AppRadius.xs),
                        ),
                        child: const Icon(Icons.cake_outlined, color: AppColors.primaryInk, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          date == null ? 'pick_date'.tr : BirthDateFormat.full(date),
                          style: AppFonts.tajawal(
                            fontSize: AppTextSize.lg,
                            fontWeight: date == null ? FontWeight.w500 : FontWeight.w700,
                            color: date == null ? AppColors.textSecondary : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const Icon(Icons.expand_more_rounded, color: AppColors.primary),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 12, top: 6),
            child: Text(
              errorText!,
              style: AppFonts.tajawal(color: AppColors.dangerText, fontSize: AppTextSize.xs, height: 1.4),
            ),
          ),
      ],
    );
  }
}

abstract final class BirthDateFormat {
  static String full(DateTime date) => '${date.day} ${JsonHelpers.monthNames[date.month - 1]} ${date.year}';
}

class _BirthDateSheet extends StatefulWidget {
  const _BirthDateSheet({
    required this.initial,
    required this.firstDate,
    required this.lastDate,
    required this.onConfirm,
    required this.onClear,
  });

  final DateTime initial;
  final DateTime firstDate;
  final DateTime lastDate;
  final ValueChanged<DateTime> onConfirm;
  final VoidCallback? onClear;

  @override
  State<_BirthDateSheet> createState() => _BirthDateSheetState();
}

class _BirthDateSheetState extends State<_BirthDateSheet> {
  late int _year;

  // ما اختاره المستخدم؛ قد يزيد عن المتاح (31 ثم شباط)، ويعود إليه حين يتاح من جديد.
  late int _wantedMonth;
  late int _wantedDay;

  late final FixedExtentScrollController _years;
  late final FixedExtentScrollController _months;
  late final FixedExtentScrollController _days;

  int get _firstMonth => _year == widget.firstDate.year ? widget.firstDate.month : 1;
  int get _lastMonth => _year == widget.lastDate.year ? widget.lastDate.month : 12;
  int get _month => _wantedMonth.clamp(_firstMonth, _lastMonth);

  int get _firstDay => _year == widget.firstDate.year && _month == widget.firstDate.month ? widget.firstDate.day : 1;
  int get _lastDay => _year == widget.lastDate.year && _month == widget.lastDate.month
      ? widget.lastDate.day
      : DateTime(_year, _month + 1, 0).day;
  int get _day => _wantedDay.clamp(_firstDay, _lastDay);

  @override
  void initState() {
    super.initState();
    var date = widget.initial;
    if (date.isBefore(widget.firstDate)) date = widget.firstDate;
    if (date.isAfter(widget.lastDate)) date = widget.lastDate;
    _year = date.year;
    _wantedMonth = date.month;
    _wantedDay = date.day;
    _years = FixedExtentScrollController(initialItem: _year - widget.firstDate.year);
    _months = FixedExtentScrollController(initialItem: _month - _firstMonth);
    _days = FixedExtentScrollController(initialItem: _day - _firstDay);
  }

  @override
  void dispose() {
    _years.dispose();
    _months.dispose();
    _days.dispose();
    super.dispose();
  }

  void _change(VoidCallback change) {
    setState(change);
    // تغيّر عدد الأيام أو الأشهر: تُعاد العجلة إلى القيمة الفعلية.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _align(_months, _month - _firstMonth);
      _align(_days, _day - _firstDay);
    });
  }

  void _align(FixedExtentScrollController wheel, int item) {
    if (wheel.hasClients && !wheel.position.isScrollingNotifier.value && wheel.selectedItem != item) {
      wheel.jumpToItem(item);
    }
  }

  void _confirm() {
    Navigator.of(context).pop();
    widget.onConfirm(DateTime(_year, _month, _day));
  }

  @override
  Widget build(BuildContext context) {
    final scale = math.min(1.4, MediaQuery.textScalerOf(context).scale(AppTextSize.xl) / AppTextSize.xl);
    final extent = 42 * math.max<double>(1, scale);

    return AppFloatingSheetFrame(
      title: 'birth_date'.tr,
      titleIcon: Icons.cake_outlined,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SizedBox(
              height: extent * 5,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.4,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      height: extent,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _Wheel(
                            key: const ValueKey('birth_day'),
                            controller: _days,
                            extent: extent,
                            items: [for (var d = _firstDay; d <= _lastDay; d++) '$d'],
                            selected: _day - _firstDay,
                            onChanged: (i) => _change(() => _wantedDay = _firstDay + i),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: _Wheel(
                            key: const ValueKey('birth_month'),
                            controller: _months,
                            extent: extent,
                            items: JsonHelpers.monthNames.sublist(_firstMonth - 1, _lastMonth),
                            selected: _month - _firstMonth,
                            onChanged: (i) => _change(() => _wantedMonth = _firstMonth + i),
                          ),
                        ),
                        Expanded(
                          child: _Wheel(
                            key: const ValueKey('birth_year'),
                            controller: _years,
                            extent: extent,
                            items: [for (var y = widget.firstDate.year; y <= widget.lastDate.year; y++) '$y'],
                            selected: _year - widget.firstDate.year,
                            onChanged: (i) => _change(() => _year = widget.firstDate.year + i),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          RegisterGradientButton(label: 'confirm'.tr, onPressed: _confirm),
          if (widget.onClear != null)
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                widget.onClear!();
              },
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: Text(
                'clear_date'.tr,
                style: AppFonts.tajawal(
                  fontWeight: FontWeight.w700,
                  fontSize: AppTextSize.md,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Wheel extends StatelessWidget {
  const _Wheel({
    super.key,
    required this.controller,
    required this.extent,
    required this.items,
    required this.selected,
    required this.onChanged,
  });

  final FixedExtentScrollController controller;
  final double extent;
  final List<String> items;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return CupertinoPicker.builder(
      scrollController: controller,
      itemExtent: extent,
      diameterRatio: 1.6,
      squeeze: 1,
      selectionOverlay: null,
      childCount: items.length,
      // إعادة العجلة إلى القيمة الفعلية ليست اختياراً جديداً.
      onSelectedItemChanged: (i) {
        if (i != selected && i < items.length) onChanged(i);
      },
      itemBuilder: (context, i) => Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            items[i],
            maxLines: 1,
            style: AppFonts.tajawal(
              fontSize: AppTextSize.xl,
              fontWeight: i == selected ? FontWeight.w800 : FontWeight.w500,
              color: i == selected ? AppColors.primaryInk : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
