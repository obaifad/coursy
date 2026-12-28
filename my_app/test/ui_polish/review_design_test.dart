import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/modules/auth/widgets/register_form_widgets.dart';
import 'package:my_app/modules/courses/controllers/course_details_controller.dart';
import 'package:my_app/modules/courses/views/course_details_view.dart';
import 'package:my_app/widgets/contact_icons.dart';
import 'package:my_app/widgets/review_card.dart';
import 'package:my_app/widgets/review_widgets.dart';

import '../layout/fakes.dart';
import '../layout/layout_harness.dart';

/// شكل التقييم الموحّد: الكتابة والتعديل، تقييمي، الشكر، القائمة؛ وأيقونتا الاتصال وواتساب.
void main() {
  setUpAll(loadAuditFonts);
  tearDown(Get.reset);

  const shots = String.fromEnvironment('SHOTS');
  final boundary = GlobalKey();

  Future<void> shoot(WidgetTester tester, String name) async {
    if (shots.isEmpty) return;
    await tester.runAsync(() async {
      final object = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await object.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    String locale = 'ar',
    double width = 360,
    double scale = 1,
    double height = 1500,
  }) async {
    Get.locale = Locale(locale);
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(auditApp(locale: locale, scale: scale, boundaryKey: boundary, child: child));
    await tester.pump(const Duration(milliseconds: 400));
  }

  ReviewModel review(int id, String name, int rating, {String? course, int student = 0}) => ReviewModel(
    id: id,
    rating: rating,
    comment: '',
    studentName: name,
    studentId: student,
    courseTitle: course,
    type: course == null ? 'institute' : 'course',
  );

  for (final (width, scale, locale) in [
    (360.0, 1.0, 'ar'),
    (360.0, 1.0, 'en'),
    (320.0, 1.3, 'ar'),
    (320.0, 1.3, 'en'),
  ]) {
    testWidgets('every review state fits @ $width x$scale $locale', (tester) async {
      const gap = SizedBox(height: 14);
      await show(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                RatingPickerCard(
                  question: 'institute_rate_question'.tr,
                  rating: 0,
                  onRating: (_) {},
                  submitLabel: 'submit_review'.tr,
                  onSubmit: () {},
                  note: 'review_final_note'.tr,
                ),
                gap,
                RatingPickerCard(
                  question: 'institute_review_edit_title'.tr,
                  rating: 4,
                  onRating: (_) {},
                  submitLabel: 'institute_review_save'.tr,
                  onSubmit: () {},
                  onCancel: () {},
                ),
                gap,
                MyReviewCard(
                  title: 'institute_your_review'.tr,
                  rating: 4,
                  editLabel: 'institute_review_edit'.tr,
                  deleteLabel: 'institute_review_delete'.tr,
                  onEdit: () {},
                  onDelete: () {},
                ),
                gap,
                ReviewThanksCard(note: 'review_locked_note'.tr, rating: 5),
                gap,
                ReviewsListCard(
                  children: [
                    ReviewTile(review: review(1, 'سارة الأحمد', 4), showCourse: true, isMine: true, onReport: () {}),
                    ReviewTile(
                      review: review(2, 'أحمد خ.', 5, course: 'الفيزياء مع علي بدوي - مكثفة بكالوريا علمي'),
                      showCourse: true,
                      onReport: () {},
                    ),
                  ],
                ),
                gap,
                Row(children: const [WhatsAppIcon(size: 40), SizedBox(width: 20), CallIcon(size: 40)]),
              ],
            ),
          ),
        ),
        locale: locale,
        width: width,
        scale: scale,
        height: 1700,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('review_you'.tr), findsOneWidget);
      expect(find.byType(PopupMenuButton<int>), findsOneWidget, reason: 'my own review cannot be reported');
      expect(find.text('rating_word_4'.tr), findsNWidgets(2));
      await shoot(tester, 'states-$locale-${width.toInt()}');
    });
  }

  testWidgets('nothing can be sent before choosing the stars', (tester) async {
    var rating = 0;
    var sent = 0;
    await show(
      tester,
      Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => RatingPickerCard(
            question: 'q',
            rating: rating,
            onRating: (v) => setState(() => rating = v),
            submitLabel: 'submit_review'.tr,
            onSubmit: () => sent++,
          ),
        ),
      ),
    );
    expect(tester.widget<RegisterGradientButton>(find.byType(RegisterGradientButton)).onPressed, isNull);
    await tester.tap(find.text('submit_review'.tr), warnIfMissed: false);
    expect(sent, 0);
    await tester.tap(find.byTooltip('rate_n_of_5'.trParams({'n': '3'})));
    await tester.pump();
    expect(find.text('rating_word_3'.tr), findsOneWidget);
    await tester.tap(find.text('submit_review'.tr));
    expect(sent, 1);
  });

  group('course reviews tab', () {
    Future<CourseDetailsController> open(
      WidgetTester tester, {
      required bool loggedIn,
      void Function(CourseDetailsController)? set,
    }) async {
      await registerFakes(loggedIn: loggedIn, locale: 'ar');
      final c = Get.put(CourseDetailsController(), tag: 'r');
      await show(tester, const CourseDetailsView(controllerTag: 'r'));
      c.course.value = CourseModel.fromJson({'id': 1, 'title_ar': 'الفيزياء', 'price': '10500'});
      c.isLoading.value = false;
      c.isCheckingEnrollment.value = false;
      c.reviews.clear();
      set?.call(c);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('tab_reviews'.tr));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      return c;
    }

    testWidgets('guest without reviews: one card that says when', (tester) async {
      await open(tester, loggedIn: false);
      expect(find.byType(NoReviewsCard), findsOneWidget);
      expect(find.byType(RatingPickerCard), findsNothing);
    });

    testWidgets('completed: picker starts empty and warns it is final; then the thanks card', (tester) async {
      final c = await open(tester, loggedIn: true, set: (c) => c.isEnrolled.value = true);
      expect(c.courseRating.value, 0);
      expect(find.text('review_final_note'.tr), findsOneWidget);
      expect(find.byType(NoReviewsCard), findsNothing);
      await shoot(tester, 'course-pick');

      final mine = review(5, 'سارة الأحمد', 4, course: 'الفيزياء', student: 9);
      c.reviews.assignAll([mine, review(6, 'لين م.', 5, course: 'الفيزياء')]);
      c.myReview.value = mine;
      c.hasSubmittedReview.value = true;
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(ReviewThanksCard), findsOneWidget);
      expect(find.byType(RatingPickerCard), findsNothing);
      expect(find.text('review_you'.tr), findsOneWidget);
      expect(tester.takeException(), isNull);
      await shoot(tester, 'course-done');
    });

    testWidgets('booked but not completed: when it opens', (tester) async {
      await open(
        tester,
        loggedIn: true,
        set: (c) {
          c.isEnrolled.value = false;
          c.hasCourseEnrollment.value = true;
        },
      );
      expect(find.text('review_completed_required'.tr), findsOneWidget);
      expect(find.byType(RatingPickerCard), findsNothing);
    });
  });
}
