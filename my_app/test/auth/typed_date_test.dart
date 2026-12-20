import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/locale/app_translations.dart';
import 'package:my_app/core/utils/typed_date.dart';
import 'package:my_app/modules/auth/widgets/register_form_widgets.dart';

/// كتابة تاريخ الميلاد باليد: «/» تلقائية، صيغتان مقبولتان، أرقام عربية، ورفض التواريخ غير الحقيقية.
void main() {
  group('TypedDate.format while typing', () {
    test('adds the slashes for day/month/year', () {
      expect(TypedDate.format('0'), '0');
      expect(TypedDate.format('01'), '01');
      expect(TypedDate.format('010'), '01/0');
      expect(TypedDate.format('01092000'), '01/09/2000');
      expect(TypedDate.format('010920001'), '01/09/2000', reason: 'no extra digits');
    });

    test('keeps a year-first date as typed, key by key (the case from the screenshot)', () {
      var text = '';
      for (final ch in '2000/9/1'.split('')) {
        text = TypedDate.format(text + ch);
      }
      expect(text, '2000/9/1');
      expect(TypedDate.parse(text), DateTime(2000, 9, 1));
    });

    test('a day of 19 or 20 typed without slashes stays a day', () {
      expect(TypedDate.format('20051990'), '20/05/1990');
      expect(TypedDate.parse('20051990'), DateTime(1990, 5, 20));
      expect(TypedDate.format('19121985'), '19/12/1985');
    });

    test('eight digits year-first still parse', () {
      expect(TypedDate.parse('20000901'), DateTime(2000, 9, 1));
    });

    test('Arabic digits and other separators', () {
      expect(TypedDate.format('١/٩/٢٠٠٠'), '1/9/2000');
      expect(TypedDate.format('1-9-2000'), '1/9/2000');
      expect(TypedDate.format('1.9.2000'), '1/9/2000');
    });
  });

  group('TypedDate.parse', () {
    test('both orders give the same date', () {
      expect(TypedDate.parse('1/9/2000'), DateTime(2000, 9, 1));
      expect(TypedDate.parse('01/09/2000'), DateTime(2000, 9, 1));
      expect(TypedDate.parse('2000/9/1'), DateTime(2000, 9, 1));
    });

    test('incomplete or impossible dates are null', () {
      expect(TypedDate.parse('01/09'), isNull);
      expect(TypedDate.parse('01/09/20'), isNull);
      expect(TypedDate.parse('31/02/2000'), isNull);
      expect(TypedDate.parse('01/13/2000'), isNull);
    });

    test('displayed as 01/09/2000', () {
      expect(TypedDate.display(DateTime(2000, 9, 1)), '01/09/2000');
    });
  });

  group('TypedDateField', () {
    Future<List<DateTime?>> pump(WidgetTester tester) async {
      final values = <DateTime?>[];
      Get.locale = const Locale('ar');
      await tester.pumpWidget(
        GetMaterialApp(
          translations: AppTranslations(),
          locale: const Locale('ar'),
          home: Scaffold(
            body: Column(
              children: [
                TypedDateField(
                  label: 'birth_date'.tr,
                  value: null,
                  firstDate: DateTime(1950),
                  lastDate: DateTime(2016),
                  onChanged: values.add,
                ),
                const TextField(key: Key('other')),
              ],
            ),
          ),
        ),
      );
      return values;
    }

    testWidgets('typing 2000/9/1 gives the date and tidies to 01/09/2000 on leaving the field', (tester) async {
      final values = await pump(tester);
      await tester.enterText(find.byType(TypedDateField), '2000/9/1');
      expect(values.last, DateTime(2000, 9, 1));
      await tester.tap(find.byKey(const Key('other')));
      await tester.pump();
      expect(find.text('01/09/2000'), findsOneWidget);
      expect(find.text('date_invalid'.tr), findsNothing);
    });

    testWidgets('an impossible date shows an error after leaving the field', (tester) async {
      final values = await pump(tester);
      await tester.enterText(find.byType(TypedDateField), '31/02/2000');
      expect(values.last, isNull);
      await tester.tap(find.byKey(const Key('other')));
      await tester.pump();
      expect(find.text('date_invalid'.tr), findsOneWidget);
    });

    testWidgets('a date outside the range is not accepted', (tester) async {
      final values = await pump(tester);
      await tester.enterText(find.byType(TypedDateField), '01/01/2020');
      expect(values.last, isNull);
      await tester.tap(find.byKey(const Key('other')));
      await tester.pump();
      expect(find.text('date_out_of_range'.tr), findsOneWidget);
    });

    testWidgets('the calendar icon opens the calendar only (no broken typing mode)', (tester) async {
      await pump(tester);
      await tester.tap(find.byIcon(Icons.calendar_today_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(CalendarDatePicker), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsNothing, reason: 'no switch to the input mode');
    });
  });
}
