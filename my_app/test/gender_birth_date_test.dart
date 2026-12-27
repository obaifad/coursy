import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/locale/app_translations.dart';
import 'package:my_app/widgets/birth_date_field.dart';
import 'package:my_app/widgets/gender_picker.dart';

/// بطاقتا الجنس وحقل تاريخ الميلاد بالعجلات: اختيار، إلغاء، ولا تاريخ غير حقيقي أو خارج المدى.
void main() {
  Future<void> pump(WidgetTester tester, Widget child, {Size size = const Size(360, 640), double scale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('ar'),
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: Directionality(textDirection: TextDirection.rtl, child: app!),
        ),
        home: Scaffold(
          body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: child),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<List<DateTime?>> pumpDate(
    WidgetTester tester, {
    DateTime? value,
    bool canClear = false,
    Size size = const Size(360, 640),
    double scale = 1,
  }) async {
    final values = <DateTime?>[];
    var current = value;
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => BirthDateField(
          value: current,
          firstDate: DateTime(1950),
          lastDate: DateTime(2016, 5, 10),
          initialDate: DateTime(2008),
          canClear: canClear,
          onChanged: (d) {
            values.add(d);
            setState(() => current = d);
          },
        ),
      ),
      size: size,
      scale: scale,
    );
    return values;
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byType(BirthDateField));
    await tester.pumpAndSettle();
  }

  /// يدير عجلة إلى عنصر كما يفعل السحب: تتوقف فيُبلَّغ عن الاختيار.
  Future<void> turn(WidgetTester tester, String wheel, int item) async {
    final picker = tester.widget<CupertinoPicker>(
      find.descendant(of: find.byKey(ValueKey(wheel)), matching: find.byType(CupertinoPicker)),
    );
    picker.scrollController!.animateToItem(item, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.text('confirm'.tr));
    await tester.pumpAndSettle();
  }

  group('gender', () {
    testWidgets('picks, switches, and a second tap clears only where allowed', (tester) async {
      for (final canClear in [true, false]) {
        String? value;
        await pump(
          tester,
          StatefulBuilder(
            builder: (context, setState) =>
                GenderPicker(value: value, canClear: canClear, onChanged: (v) => setState(() => value = v)),
          ),
        );
        await tester.tap(find.text('ذكر'));
        await tester.pumpAndSettle();
        expect(value, 'male');
        await tester.tap(find.text('أنثى'));
        await tester.pumpAndSettle();
        expect(value, 'female');
        await tester.tap(find.text('أنثى'));
        await tester.pumpAndSettle();
        expect(value, canClear ? isNull : 'female');
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('fits a narrow phone with very large text', (tester) async {
      await pump(
        tester,
        GenderPicker(value: 'male', optional: true, onChanged: (_) {}),
        size: const Size(320, 568),
        scale: 2,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('birth date', () {
    testWidgets('empty field invites to pick; the wheels start at the suggested date', (tester) async {
      final values = await pumpDate(tester);
      expect(find.text('اختر التاريخ'), findsOneWidget);
      await open(tester);
      await confirm(tester);
      expect(values, [DateTime(2008)]);
      expect(find.text('1 كانون الثاني 2008'), findsOneWidget);
    });

    testWidgets('each wheel changes its own part', (tester) async {
      final values = await pumpDate(tester, value: DateTime(2007, 5, 14));
      expect(find.text('14 أيار 2007'), findsOneWidget);
      await open(tester);
      await turn(tester, 'birth_year', 2005 - 1950);
      await turn(tester, 'birth_month', 8);
      await turn(tester, 'birth_day', 20);
      await confirm(tester);
      expect(values, [DateTime(2005, 9, 21)]);
    });

    testWidgets('31 becomes the last day of a shorter month, and comes back', (tester) async {
      final values = await pumpDate(tester, value: DateTime(2007, 1, 31));
      await open(tester);
      await turn(tester, 'birth_month', 1);
      await confirm(tester);
      expect(values.last, DateTime(2007, 2, 28));

      await tester.pumpWidget(const SizedBox.shrink());
      final again = await pumpDate(tester, value: DateTime(2007, 1, 31));
      await open(tester);
      await turn(tester, 'birth_month', 1);
      await turn(tester, 'birth_month', 2);
      await confirm(tester);
      expect(again.last, DateTime(2007, 3, 31));
    });

    testWidgets('never goes past the last allowed date', (tester) async {
      final values = await pumpDate(tester, value: DateTime(2007, 12, 31));
      await open(tester);
      await turn(tester, 'birth_year', 2016 - 1950);
      await confirm(tester);
      expect(values.last, DateTime(2016, 5, 10));
    });

    testWidgets('clear is offered only where allowed and only with a date', (tester) async {
      final values = await pumpDate(tester, value: DateTime(2007, 5, 14), canClear: true);
      await open(tester);
      await tester.tap(find.text('clear_date'.tr));
      await tester.pumpAndSettle();
      expect(values, [null]);
      await open(tester);
      expect(find.text('clear_date'.tr), findsNothing);
      await confirm(tester);

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpDate(tester, value: DateTime(2007, 5, 14));
      await open(tester);
      expect(find.text('clear_date'.tr), findsNothing);
    });

    testWidgets('closing without confirming changes nothing', (tester) async {
      final values = await pumpDate(tester, value: DateTime(2007, 5, 14));
      await open(tester);
      await turn(tester, 'birth_year', 10);
      await tester.tapAt(const Offset(180, 20));
      await tester.pumpAndSettle();
      expect(values, isEmpty);
    });

    for (final (size, scale) in const [
      (Size(320, 568), 1.0),
      (Size(320, 568), 2.0),
      (Size(360, 300), 1.0),
      (Size(820, 1180), 1.0),
    ]) {
      testWidgets('the sheet fits ${size.width}x${size.height} x$scale', (tester) async {
        final values = await pumpDate(tester, value: DateTime(2007, 5, 14), canClear: true, size: size, scale: scale);
        await open(tester);
        expect(tester.takeException(), isNull);
        await confirm(tester);
        expect(values, [DateTime(2007, 5, 14)]);
      });
    }
  });
}
