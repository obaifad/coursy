import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/widgets/clipped_text.dart';
import 'package:my_app/core/data/repositories/auth_repository.dart';
import 'package:my_app/core/data/repositories/reference_repository.dart';
import 'package:my_app/core/locale/app_translations.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/core/models/register_payload.dart';
import 'package:my_app/core/network/api_client.dart';
import 'package:my_app/core/network/api_exception.dart';
import 'package:my_app/core/storage/token_storage.dart';
import 'package:my_app/modules/auth/controllers/auth_controller.dart';
import 'package:my_app/modules/auth/views/register_view.dart';
import 'package:my_app/modules/auth/widgets/register_form_widgets.dart';

import 'layout/fakes.dart';

/// كل حقول التسجيل: الخطأ يظهر تحت حقله ويختفي مع أول تعديل، والتسميات تطابق ما هو إجباري فعلاً.
class _RejectingAuth extends AuthRepository {
  _RejectingAuth(super.client, super.tokens, this.errors);

  final Map<String, String> errors;

  @override
  Future<Map<String, String>> checkRegisterIdentity({required String phone, String email = ''}) async => {};

  @override
  Future<bool> register(RegisterPayload payload) async =>
      throw ApiException('rejected', statusCode: 422, fieldErrors: errors);
}

class _FailingReferences extends ReferenceRepository {
  _FailingReferences(super.client);

  bool failing = true;

  @override
  Future<List<NamedEntity>> fetchUniversities() async {
    if (failing) throw ApiException('offline', statusCode: 503);
    return [
      NamedEntity.fromJson({'id': 1, 'name': 'جامعة دمشق'}),
    ];
  }

  @override
  Future<List<NamedEntity>> fetchStudentSpecializations() async => [
    NamedEntity.fromJson({'id': 1, 'name': 'هندسة المعلوماتية'}),
  ];
}

void main() {
  setUp(() => Get.locale = const Locale('ar'));
  tearDown(Get.reset);

  Future<AuthController> open(WidgetTester tester, {Map<String, String> serverErrors = const {}}) async {
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await registerFakes(loggedIn: false, locale: 'ar');
    replaceFake<AuthRepository>(_RejectingAuth(Get.find<ApiClient>(), Get.find<TokenStorage>(), serverErrors));
    final c = Get.put(AuthController());
    await tester.pumpWidget(
      GetMaterialApp(translations: AppTranslations(), locale: const Locale('ar'), home: const RegisterView()),
    );
    await tester.pump(const Duration(milliseconds: 500));
    return c;
  }

  Future<void> tapText(WidgetTester tester, String key) async {
    await tester.tap(find.text(key.tr));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Finder field(TextEditingController text) => find.byWidgetPredicate((w) => w is TextField && w.controller == text);
  Finder labelled(String label) =>
      find.byWidgetPredicate((w) => w is InputDecorator && (w.decoration.label as ClippedText?)?.data == label);
  String? errorOf(WidgetTester tester, Finder decorated) {
    final own = decorated.evaluate().single.widget;
    final decorator = own is InputDecorator
        ? own
        : tester.widget<InputDecorator>(find.descendant(of: decorated, matching: find.byType(InputDecorator)));
    return decorator.decoration.errorText;
  }

  Future<void> toStepTwo(WidgetTester tester, AuthController c) async {
    c.firstNameController.text = 'أحمد';
    c.lastNameController.text = 'علي';
    c.phoneController.text = '0933123456';
    await tapText(tester, 'next');
    expect(c.registerStep.value, 1);
  }

  Future<void> toStepThree(WidgetTester tester, AuthController c) async {
    await toStepTwo(tester, c);
    c.registerPasswordController.text = 'abcdef';
    c.confirmPasswordController.text = 'abcdef';
    await tapText(tester, 'next');
    expect(c.registerStep.value, 2);
  }

  testWidgets('step 1: each error clears on the first character, and only that one', (tester) async {
    final c = await open(tester);
    c.emailController.text = 'not-an-email';
    await tapText(tester, 'next');
    final first = field(c.firstNameController);
    final last = field(c.lastNameController);
    final phone = field(c.phoneController);
    final email = field(c.emailController);
    expect(errorOf(tester, first), 'أدخل الاسم الأول');
    expect(errorOf(tester, last), 'أدخل اسم العائلة');
    expect(errorOf(tester, phone), 'enter_valid_phone'.tr);
    expect(errorOf(tester, email), 'enter_valid_email'.tr);
    expect(c.registerStepError.value, 'أدخل الاسم الأول');

    // لمس الحقل وحده لا يخفي خطأه.
    await tester.tap(phone);
    await tester.pump();
    expect(errorOf(tester, phone), isNotNull);

    await tester.enterText(first, 'أ');
    await tester.pump();
    expect(errorOf(tester, first), isNull);
    expect(errorOf(tester, last), isNotNull);
    expect(errorOf(tester, phone), isNotNull);
    expect(c.registerStepError.value, isNot('أدخل الاسم الأول'), reason: 'the banner follows');

    await tester.enterText(last, 'ع');
    await tester.pump();
    expect(errorOf(tester, last), isNull);
    expect(errorOf(tester, phone), isNotNull);

    await tester.enterText(phone, '0');
    await tester.pump();
    expect(errorOf(tester, phone), isNull);
    expect(errorOf(tester, email), isNotNull);

    await tester.enterText(email, 'a');
    await tester.pump();
    expect(errorOf(tester, email), isNull);
    expect(c.registerStepError.value, isNull, reason: 'nothing left to fix');
    expect(tester.widget<TextField>(email).focusNode!.hasFocus, isTrue, reason: 'typing is not interrupted');
  });

  testWidgets('step 2: password errors clear on typing and come back on Next', (tester) async {
    final c = await open(tester);
    await toStepTwo(tester, c);
    await tapText(tester, 'next');
    final password = field(c.registerPasswordController);
    final confirm = field(c.confirmPasswordController);
    expect(errorOf(tester, password), 'enter_password'.tr);
    expect(errorOf(tester, confirm), 'confirm_password_required'.tr);

    await tester.enterText(password, 'a');
    await tester.pump();
    expect(errorOf(tester, password), isNull);
    expect(errorOf(tester, confirm), 'confirm_password_required'.tr);
    await tester.enterText(confirm, 'b');
    await tester.pump();
    expect(errorOf(tester, confirm), isNull);

    await tapText(tester, 'next');
    expect(errorOf(tester, password), 'password_min_6'.tr);
    expect(errorOf(tester, confirm), 'password_mismatch'.tr);
    await tester.enterText(password, 'ab');
    await tester.pump();
    expect(errorOf(tester, password), isNull);
    expect(errorOf(tester, confirm), isNull, reason: 'the mismatch may be fixed from either field');
  });

  testWidgets('step 2: gender and birth date say optional; a wrong typed date is not dropped silently', (tester) async {
    final c = await open(tester);
    await toStepTwo(tester, c);
    expect(find.text('الجنس (اختياري)'), findsOneWidget);
    final date = find.byType(TypedDateField);
    expect(labelled('تاريخ الميلاد (اختياري)'), findsOneWidget);
    c.registerPasswordController.text = 'abcdef';
    c.confirmPasswordController.text = 'abcdef';

    await tester.enterText(find.descendant(of: date, matching: find.byType(TextField)), '99/99/2000');
    await tester.pump();
    await tapText(tester, 'next');
    expect(c.registerStep.value, 1);
    expect(errorOf(tester, date), isNotNull);

    await tester.enterText(find.descendant(of: date, matching: find.byType(TextField)), '01/09/200');
    await tester.pump();
    expect(errorOf(tester, date), isNull);
    await tester.enterText(find.descendant(of: date, matching: find.byType(TextField)), '01/09/2000');
    await tester.pump();
    await tapText(tester, 'next');
    expect(c.registerStep.value, 2);
    expect(c.birthDate.value, DateTime(2000, 9));
  });

  testWidgets('step 3: university and specialization are required, not optional; errors clear on choosing', (
    tester,
  ) async {
    final c = await open(tester);
    await toStepThree(tester, c);
    c.setEducationLevel('Bachelor');
    await tester.pump();
    final city = labelled('المدينة *');
    final university = labelled('الجامعة *');
    final specialization = labelled('الاختصاص *');
    expect(university, findsOneWidget);
    expect(specialization, findsOneWidget);
    expect(find.textContaining('الجامعة (اختياري)'), findsNothing);
    expect(find.textContaining('الاختصاص (اختياري)'), findsNothing);
    expect(labelled('المستوى التعليمي (اختياري)'), findsOneWidget);
    expect(labelled('اهتماماتك (اختياري)'), findsOneWidget);

    await tapText(tester, 'create_account');
    expect(errorOf(tester, city), 'اختر المدينة');
    expect(errorOf(tester, university), 'اختر الجامعة');
    expect(errorOf(tester, specialization), 'اختر الاختصاص');
    expect(find.text('terms_required'.tr), findsOneWidget, reason: 'under the checkbox');

    // الاختيار من الورقة نفسها كما يفعل المستخدم.
    await tester.tap(university);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('جامعة دمشق').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(c.selectedUniversityId.value, 1);
    expect(errorOf(tester, university), isNull);
    expect(errorOf(tester, specialization), isNotNull);

    c.setSpecialization(1);
    c.setCity(1);
    await tester.pump();
    expect(errorOf(tester, specialization), isNull);
    expect(errorOf(tester, city), isNull);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(find.text('terms_required'.tr), findsNothing);
    expect(c.registerFieldErrors, isEmpty);
  });

  testWidgets('step 3: high school or diploma asks for neither, and drops their errors', (tester) async {
    final c = await open(tester);
    await toStepThree(tester, c);
    c.setEducationLevel('Master');
    await tapText(tester, 'create_account');
    expect(c.registerFieldErrors.keys, containsAll(['university', 'specialization']));
    c.setEducationLevel('Diploma');
    await tester.pump();
    expect(c.registerFieldErrors.keys, isNot(anyOf(contains('university'), contains('specialization'))));
    expect(labelled('الجامعة *'), findsNothing);
  });

  testWidgets('universities that failed to load stay required and offer a retry', (tester) async {
    await open(tester);
    Get.delete<AuthController>(force: true);
    final references =
        replaceFake<ReferenceRepository>(_FailingReferences(Get.find<ApiClient>())) as _FailingReferences;
    final c = Get.put(AuthController());
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      GetMaterialApp(translations: AppTranslations(), locale: const Locale('ar'), home: const RegisterView()),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await toStepThree(tester, c);
    c.setEducationLevel('Bachelor');
    await tapText(tester, 'create_account');
    expect(c.registerFieldErrors.keys, containsAll(['university', 'specialization']));
    references.failing = false;
    await tapText(tester, 'retry');
    expect(labelled('الجامعة *'), findsOneWidget);
  });

  testWidgets('a server error goes back to the step of its field and clears on typing', (tester) async {
    final c = await open(tester, serverErrors: {'first_name': 'الاسم غير مقبول'});
    await toStepThree(tester, c);
    c.setCity(1);
    c.setAcceptedTerms(true);
    await tapText(tester, 'create_account');
    expect(c.registerStep.value, 0);
    final first = field(c.firstNameController);
    expect(errorOf(tester, first), 'الاسم غير مقبول');
    await tester.enterText(first, 'محمد');
    await tester.pump();
    expect(errorOf(tester, first), isNull);
  });

  testWidgets('logging out leaves nothing of the previous person in the form', (tester) async {
    final c = await open(tester);
    c
      ..setCity(1)
      ..setGender('male')
      ..setBirthDate(DateTime(2000))
      ..setEducationLevel('Bachelor')
      ..setUniversity(1)
      ..setSpecialization(1)
      ..setCategoryIds([1])
      ..setAcceptedTerms(true)
      ..resetAfterLogout();
    expect([
      c.selectedCityId.value,
      c.selectedGender.value,
      c.birthDate.value,
      c.selectedEducationLevel.value,
      c.selectedUniversityId.value,
      c.selectedSpecializationId.value,
    ], everyElement(isNull));
    expect(c.selectedCategoryIds, isEmpty);
    expect(c.acceptedTerms.value, isFalse);
  });
}
