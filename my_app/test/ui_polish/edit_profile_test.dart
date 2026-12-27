import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:my_app/widgets/app_selection_sheet.dart';
import 'package:my_app/widgets/gender_picker.dart';
import 'package:my_app/core/locale/plural.dart';
import 'package:my_app/core/storage/token_storage.dart';
import 'package:my_app/modules/auth/widgets/register_form_widgets.dart';
import 'package:my_app/modules/profile/controllers/profile_controller.dart';
import 'package:my_app/modules/profile/views/profile_views.dart';

import '../layout/fakes.dart';
import '../layout/layout_harness.dart';

Future<ProfileController> _pumpEditProfile(
  WidgetTester tester, {
  bool emailVerified = true,
  Size size = const Size(390, 1400),
  double scale = 1,
  String locale = 'ar',
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  Get.locale = Locale(locale);
  final tokens = await registerFakes(loggedIn: true, locale: locale);
  await tokens.saveEmailVerified(emailVerified);
  final controller = Get.put(ProfileController());
  await tester.pumpWidget(
    auditApp(child: const EditProfileView(), locale: locale, scale: scale, boundaryKey: GlobalKey()),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
  return controller;
}

Finder get _saveButton => find.widgetWithText(RegisterGradientButton, 'save_changes'.tr);

Future<void> _openRow(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAuditFonts);

  testWidgets('the save button shows only while there are unsaved changes, and counts them', (tester) async {
    final c = await _pumpEditProfile(tester);
    expect(c.pendingChangesCount.value, 0);
    expect(_saveButton, findsNothing);

    c.firstNameController.text = 'عمر';
    await tester.pumpAndSettle();
    expect(find.text('تغيير واحد غير محفوظ'), findsOneWidget);
    expect(tester.widget<RegisterGradientButton>(_saveButton).onPressed, isNotNull);

    c.setGender('female');
    await tester.pumpAndSettle();
    expect(find.text('تغييران غير محفوظين'), findsOneWidget);

    // التراجع عن التعديل يُخفي الزر من جديد.
    c.firstNameController.text = 'عبد الرحمن';
    c.setGender('male');
    await tester.pumpAndSettle();
    expect(c.pendingChangesCount.value, 0);
    expect(_saveButton, findsNothing);
  });

  testWidgets('name: edited in a sheet, applied only with "done", never empty', (tester) async {
    final c = await _pumpEditProfile(tester);
    await _openRow(tester, 'name_label'.tr);
    final first = find.widgetWithText(RegisterFloatingField, 'first_name_label'.tr);
    await tester.enterText(first, '');
    await tester.tap(find.text('done'.tr));
    await tester.pumpAndSettle();
    expect(find.text('enter_first_name'.tr), findsOneWidget);
    expect(c.pendingChangesCount.value, 0);

    await tester.enterText(first, ' عمر ');
    expect(c.firstNameController.text, 'عبد الرحمن', reason: 'not before done');
    await tester.tap(find.text('done'.tr));
    await tester.pumpAndSettle();
    expect(c.firstNameController.text, 'عمر');
    expect(find.text('عمر ${c.lastNameController.text}'), findsNWidgets(2), reason: 'the header and the row');
    expect(c.pendingChangesCount.value, 1);
  });

  testWidgets('name: closing the sheet without "done" changes nothing', (tester) async {
    final c = await _pumpEditProfile(tester);
    await _openRow(tester, 'name_label'.tr);
    await tester.enterText(find.widgetWithText(RegisterFloatingField, 'last_name_label'.tr), 'آخر');
    await tester.tapAt(const Offset(195, 10));
    await tester.pumpAndSettle();
    expect(c.pendingChangesCount.value, 0);
  });

  testWidgets('gender: one tap picks and closes', (tester) async {
    final c = await _pumpEditProfile(tester);
    await _openRow(tester, 'gender'.tr);
    await tester.tap(find.text('female'.tr));
    await tester.pumpAndSettle();
    expect(c.selectedGender.value, 'female');
    expect(find.byType(GenderPicker), findsNothing);
    expect(find.text('female'.tr), findsOneWidget);
  });

  testWidgets('birth date: opens on the saved date and offers no clearing', (tester) async {
    final c = await _pumpEditProfile(tester);
    expect(find.text('5 آذار 2000'), findsOneWidget);
    await _openRow(tester, 'birth_date'.tr);
    expect(find.text('clear_date'.tr), findsNothing);
    await tester.tap(find.text('confirm'.tr));
    await tester.pumpAndSettle();
    expect(c.pendingChangesCount.value, 0);
  });

  testWidgets('education level: a stage without a university hides its two rows', (tester) async {
    final c = await _pumpEditProfile(tester);
    expect(find.text('university_label'.tr), findsOneWidget);
    await _openRow(tester, 'education_level_label'.tr);
    await tester.tap(find.text(c.educationLevelLabel('secondary')));
    await tester.pumpAndSettle();
    expect(c.selectedEducationLevel.value, 'secondary');
    expect(find.text('university_label'.tr), findsNothing);
    expect(find.text('specialization_label'.tr), findsNothing);
  });

  testWidgets('the account rows show phone and email with verification badges', (tester) async {
    final c = await _pumpEditProfile(tester);
    expect(find.text('0999123456'), findsOneWidget);
    // الجلسة الوهمية: الهاتف غير موثّق، والبريد موثّق.
    expect(find.text('غير موثّق'), findsOneWidget);
    expect(Get.find<TokenStorage>().phoneVerified.value, isFalse);
    expect(c.email.value, isNull);
    expect(find.text('email_not_set'.tr), findsOneWidget);

    c.email.value = 'student@mail.com';
    await tester.pump();
    expect(find.text('student@mail.com'), findsOneWidget);
    expect(find.text('موثّق'), findsOneWidget);

    Get.find<TokenStorage>().phoneVerificationAvailable.value = true;
    await tester.pump();
    expect(find.text('verify_now'.tr), findsOneWidget);
    expect(find.text('غير موثّق'), findsNothing);
  });

  testWidgets('interests: the row names the first one and counts the rest', (tester) async {
    final c = await _pumpEditProfile(tester);
    expect(c.selectedCategoryIds.length, 2);
    expect(find.textContaining('+1'), findsOneWidget);
    await _openRow(tester, 'interests_short'.tr);
    expect(find.text(pluralTr('interests_selected_count', 2)), findsOneWidget);
  });

  for (final (size, scale, locale) in const [
    (Size(320, 568), 1.0, 'ar'),
    (Size(320, 568), 2.0, 'ar'),
    (Size(360, 640), 1.3, 'en'),
    (Size(360, 300), 1.0, 'ar'),
    (Size(820, 1180), 1.0, 'ar'),
  ]) {
    testWidgets('fits ${size.width}x${size.height} x$scale $locale, sheets included', (tester) async {
      final c = await _pumpEditProfile(tester, size: size, scale: scale, locale: locale);
      c.email.value = 'a.very.long.student.address@university-of-damascus.example.com';
      c.firstNameController.text = 'اسم';
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final label in ['name_label', 'gender', 'birth_date', 'university_label']) {
        await _openRow(tester, label.tr);
        expect(tester.takeException(), isNull, reason: label);
        Navigator.of(tester.element(find.byType(AppFloatingSheetFrame))).pop();
        await tester.pumpAndSettle();
      }
    });
  }
}
