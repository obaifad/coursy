import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/data/repositories/favorites_repository.dart';
import 'package:my_app/core/locale/app_translations.dart';
import 'package:my_app/core/models/favorite_model.dart';
import 'package:my_app/core/services/favorites_service.dart';
import 'package:my_app/core/storage/token_storage.dart';
import 'package:my_app/core/utils/app_toast.dart';
import 'package:my_app/modules/favorites/controllers/favorites_controller.dart';
import 'package:my_app/modules/favorites/views/favorites_view.dart';
import 'package:my_app/routes/app_routes.dart';
import 'package:my_app/widgets/app_widgets.dart';
import 'package:my_app/widgets/course_favorite_button.dart';

import 'favorites_fakes.dart';
import 'layout/fakes.dart';
import 'layout/layout_harness.dart';

/// أخطاء المفضلة الستة من تقرير التحليل: مزامنة تمحو تعديلاً، إزالة فاشلة في شاشة المفضلة، ضغطات تضيع،
/// دورات تُجلب بطلبات منفصلة، والضيف الذي يسجّل دخوله.
void main() {
  setUpAll(loadAuditFonts);
  // رسائل الخطأ تُجمع هنا بدل إشعارات GetX (كانت تبقى فوق الاختبار التالي وتحجب أزراره).
  final toasts = <String>[];
  setUp(() {
    toasts.clear();
    AppToast.onShow = (title, message, kind) => toasts.add(message);
  });
  tearDown(() {
    AppToast.onShow = null;
    Get.reset();
  });

  Widget app(Widget home, {List<GetPage<dynamic>> pages = const []}) =>
      GetMaterialApp(translations: AppTranslations(), locale: const Locale('ar'), getPages: pages, home: home);

  group('1. a sync never overwrites a change made while it was running', () {
    testWidgets('an add made during the sync survives the older reply', (tester) async {
      final (service, repo) = await setupScriptedFavorites(loggedIn: true);
      repo.fetchGate = Completer<void>();
      final sync = service.syncFromApi(force: true); // يبدأ والخادم بلا الدورة 7
      await service.setCourseFavorite(7, true);
      expect(service.isCourseFavorite(7), isTrue);

      repo.fetchGate!.complete();
      await sync;
      expect(service.isCourseFavorite(7), isTrue, reason: 'the old list used to wipe it');
    });

    testWidgets('a removal made during the sync is not brought back', (tester) async {
      final (service, repo) = await setupScriptedFavorites(loggedIn: true);
      repo.serverList = [
        {'id': 1, 'course_id': 7},
      ];
      await service.syncFromApi(force: true);
      repo.fetchGate = Completer<void>();
      final sync = service.syncFromApi(force: true); // ردّه ما زال فيه الدورة 7
      await service.setCourseFavorite(7, false);

      repo.fetchGate!.complete();
      await sync;
      expect(service.isCourseFavorite(7), isFalse);
    });

    testWidgets('a pending request keeps its local state through a sync', (tester) async {
      final (service, repo) = await setupScriptedFavorites(loggedIn: true);
      repo.mutationGate = Completer<void>();
      final add = service.setCourseFavorite(7, true);
      await service.syncFromApi(force: true); // الخادم لم يستلم الإضافة بعد
      expect(service.isCourseFavorite(7), isTrue);
      repo.mutationGate!.complete();
      expect(await add, isTrue);
    });

    testWidgets('syncs started together share one request', (tester) async {
      final (service, repo) = await setupScriptedFavorites(loggedIn: true);
      repo.fetchGate = Completer<void>();
      final a = service.syncFromApi(force: true);
      final b = service.syncFromApi(force: true);
      final c = service.syncFromApi();
      repo.fetchGate!.complete();
      await Future.wait([a, b, c]);
      expect(repo.fetches, 1);
    });
  });

  group('4. optimistic, never loses a tap, gives up after a failure', () {
    testWidgets('changes at once everywhere, before the server answers', (tester) async {
      final (service, repo) = await setupScriptedFavorites(loggedIn: true);
      repo.mutationGate = Completer<void>();
      final done = service.setCourseFavorite(7, true);
      expect(service.isCourseFavorite(7), isTrue);
      expect(service.allCourseIds, [7]);
      repo.mutationGate!.complete();
      expect(await done, isTrue);
      expect(service.findCourse(7)!.id, 101, reason: 'the server id replaces the temporary one');
    });

    testWidgets('on → off during the request: the last wish is sent after it', (tester) async {
      final (service, repo) = await setupScriptedFavorites(loggedIn: true);
      repo.mutationGate = Completer<void>();
      final first = service.setCourseFavorite(7, true);
      final second = service.setCourseFavorite(7, false);
      expect(service.isCourseFavorite(7), isFalse);
      expect(repo.adds, 1);
      expect(repo.removes, 0, reason: 'one request at a time');

      repo.mutationGate!.complete();
      expect(await first, isFalse);
      expect(await second, isFalse);
      expect(repo.log, ['+7', '-7']);
      expect(service.isCourseFavorite(7), isFalse);
    });

    testWidgets('on → off → on during the request: no extra request', (tester) async {
      final (service, repo) = await setupScriptedFavorites(loggedIn: true);
      repo.mutationGate = Completer<void>();
      unawaited(service.setCourseFavorite(7, true));
      unawaited(service.setCourseFavorite(7, false));
      final last = service.setCourseFavorite(7, true);
      repo.mutationGate!.complete();
      expect(await last, isTrue);
      expect(repo.log, ['+7']);
    });

    testWidgets('a failure puts the confirmed state back and re-checks the server', (tester) async {
      final (service, repo) = await setupScriptedFavorites(loggedIn: true);
      await tester.pumpWidget(app(const Scaffold(body: SizedBox())));
      repo.failMutations = true;
      final result = await service.setCourseFavorite(7, true);
      expect(result, isFalse);
      expect(service.isCourseFavorite(7), isFalse);
      await tester.pump();
      expect(repo.fetches, 1, reason: 'quiet sync after a failure (the server may have done it late)');
      expect(toasts, ['fake offline'], reason: 'the user is told why the heart went back');
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    test('course add/remove give up after 10 seconds, not the general 45', () {
      expect(FavoritesRepository.mutationTimeout, const Duration(seconds: 10));
    });

    testWidgets('the heart answers every tap, even while a request runs', (tester) async {
      final (service, repo) = await setupScriptedFavorites(loggedIn: true);
      repo.mutationGate = Completer<void>();
      await tester.pumpWidget(app(const Scaffold(body: Center(child: CourseFavoriteButton(courseId: 7)))));
      final heart = find.byType(CourseFavoriteButton);

      // حركة القلب (نبضة وتبديل الأيقونة) تنتهي قبل الفحص؛ الطلب ما زال معلّقاً.
      await tester.tap(heart);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
      await tester.tap(heart);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget, reason: 'used to be ignored');

      repo.mutationGate!.complete();
      await tester.pumpAndSettle();
      expect(service.isCourseFavorite(7), isFalse);
      expect(repo.log, ['+7', '-7']);
    });
  });

  group('2. removing from the Favorites screen', () {
    Future<(ScriptedFavorites, FavoritesController)> openFavorites(WidgetTester tester) async {
      tester.view.physicalSize = const Size(360 * 2, 780 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final (_, repo) =
          await tester.runAsync(() => setupScriptedFavorites(loggedIn: true)) ?? (throw StateError('setup'));
      repo.serverList = [
        {'id': 1, 'course_id': 1},
      ];
      FavoritesController.ensureRegistered();
      final controller = Get.find<FavoritesController>();
      await tester.pumpWidget(
        app(
          Scaffold(
            body: Center(
              child: TextButton(onPressed: () => Get.to(() => const FavoritesView()), child: const Text('open')),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(CourseListCard), findsOneWidget);
      return (repo, controller);
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('a failed removal brings the card back, with no "removed" and no undo', (tester) async {
      final (repo, _) = await openFavorites(tester);
      repo.failMutations = true;
      tester.widget<CourseListCard>(find.byType(CourseListCard)).onFavoritePressed!();
      await tester.pump(const Duration(milliseconds: 260));
      await settle(tester);

      expect(find.byType(CourseListCard), findsOneWidget);
      final opacity = tester.widget<AnimatedOpacity>(
        find.ancestor(of: find.byType(CourseListCard), matching: find.byType(AnimatedOpacity)).first,
      );
      expect(opacity.opacity, 1, reason: 'the card used to stay invisible');
      expect(find.text('favorite_removed'.tr), findsNothing);
      expect(Get.find<FavoritesService>().isCourseFavorite(1), isTrue);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('undo adds the course back (it does not toggle)', (tester) async {
      final (repo, _) = await openFavorites(tester);
      tester.widget<CourseListCard>(find.byType(CourseListCard)).onFavoritePressed!();
      await tester.pump(const Duration(milliseconds: 260));
      await settle(tester);
      expect(find.text('favorite_removed'.tr), findsOneWidget);
      expect(find.byType(CourseListCard), findsNothing);

      await tester.tap(find.text('undo'.tr));
      await settle(tester);
      expect(repo.log, ['-1', '+1']);
      expect(find.byType(CourseListCard), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 8));
    });

    testWidgets('"removed" appears at once, before the server answers', (tester) async {
      final (repo, _) = await openFavorites(tester);
      repo.mutationGate = Completer<void>();
      tester.widget<CourseListCard>(find.byType(CourseListCard)).onFavoritePressed!();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('favorite_removed'.tr), findsOneWidget);
      expect(repo.removes, 0, reason: 'the request starts after the fade');

      await tester.pump(const Duration(milliseconds: 200));
      await settle(tester);
      expect(repo.removes, 1);
      expect(repo.log, isEmpty, reason: 'the server has not answered yet');
      expect(find.text('favorite_removed'.tr), findsOneWidget);

      repo.mutationGate!.complete();
      await settle(tester);
      expect(repo.log, ['-1']);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('"removed" disappears when the removal fails, and the card comes back', (tester) async {
      final (repo, _) = await openFavorites(tester);
      repo.mutationGate = Completer<void>();
      repo.failMutations = true;
      tester.widget<CourseListCard>(find.byType(CourseListCard)).onFavoritePressed!();
      await tester.pump(const Duration(milliseconds: 300));
      await settle(tester);
      expect(find.text('favorite_removed'.tr), findsOneWidget);

      repo.mutationGate!.complete();
      await settle(tester);
      expect(find.text('favorite_removed'.tr), findsNothing);
      expect(find.byType(CourseListCard), findsOneWidget);
      expect(Get.find<FavoritesService>().isCourseFavorite(1), isTrue);
      expect(toasts, ['fake offline']);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('undo during the fade sends nothing and keeps the card', (tester) async {
      final (repo, _) = await openFavorites(tester);
      tester.widget<CourseListCard>(find.byType(CourseListCard)).onFavoritePressed!();
      await tester.pump(const Duration(milliseconds: 100));
      // الإشعار ما زال ينزلق للداخل: نضغط «تراجع» مباشرة (حدّ الحالة: قبل بدء طلب الإزالة بعد 240 م.ث).
      tester.widget<SnackBarAction>(find.byType(SnackBarAction)).onPressed();
      await tester.pump(const Duration(milliseconds: 300));
      await settle(tester);
      expect(repo.adds + repo.removes, 0);
      expect(find.byType(CourseListCard), findsOneWidget);
      expect(Get.find<FavoritesService>().isCourseFavorite(1), isTrue);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('the controller reports whether the server removed it', (tester) async {
      final (repo, controller) = await openFavorites(tester);
      final course = controller.courses.first;
      repo.failMutations = true;
      expect(await tester.runAsync(() => controller.removeCourse(course)), isFalse);
      repo.failMutations = false;
      expect(await tester.runAsync(() => controller.removeCourse(course)), isTrue);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });
  });

  group('5. courses come from the favorites list itself', () {
    test('the embedded course is parsed', () {
      final f = FavoriteModel.fromJson({
        'id': 9,
        'course_id': 1,
        'course': {'id': 1, 'title_ar': 'دورة', 'title_en': 'Course'},
      });
      expect(f.course?.id, 1);
      // دورة مضمّنة لا تطابق المعرّف تُهمل.
      final wrong = FavoriteModel.fromJson({
        'id': 9,
        'course_id': 1,
        'course': {'id': 2, 'title_ar': 'أخرى'},
      });
      expect(wrong.course, isNull);
    });

    testWidgets('the Favorites screen shows them without one request per course', (tester) async {
      final (service, repo) = await setupScriptedFavorites(loggedIn: true);
      repo.serverList = [
        for (final id in [1, 2, 3])
          {
            'id': 10 + id,
            'course_id': id,
            'course': {'id': id, 'title_ar': 'دورة $id', 'title_en': 'Course $id'},
          },
      ];
      FavoritesController.ensureRegistered();
      final controller = Get.find<FavoritesController>();
      await controller.loadFavorites();
      expect(controller.courses.map((c) => c.id), unorderedEquals([1, 2, 3]));
      expect(FakeApi.count('fetchCourseById'), 0);
    });

    testWidgets('a favorite without an embedded course still falls back to its own request', (tester) async {
      final (_, repo) = await setupScriptedFavorites(loggedIn: true);
      repo.serverList = [
        {'id': 11, 'course_id': 1},
      ];
      FavoritesController.ensureRegistered();
      final controller = Get.find<FavoritesController>();
      await controller.loadFavorites();
      expect(controller.courses.map((c) => c.id), [1]);
      expect(FakeApi.count('fetchCourseById'), 1);
    });
  });

  group('6. a guest who logs in from the prompt gets the course added', () {
    Future<void> tapAsGuest(WidgetTester tester, {required bool logIn}) async {
      await tester.pumpWidget(
        app(
          const Scaffold(body: Center(child: CourseFavoriteButton(courseId: 7))),
          pages: [
            GetPage<dynamic>(
              name: AppRoutes.login,
              page: () => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    if (logIn) await Get.find<TokenStorage>().saveToken('t');
                    Get.back<void>();
                  },
                  child: const Text('fake-login'),
                ),
              ),
            ),
          ],
        ),
      );
      await tester.tap(find.byType(CourseFavoriteButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('login'.tr));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('fake-login'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
    }

    testWidgets('logs in → added without a second tap', (tester) async {
      final (service, repo) =
          await tester.runAsync(() => setupScriptedFavorites(loggedIn: false)) ?? (throw StateError('setup'));
      await tapAsGuest(tester, logIn: true);
      expect(service.isCourseFavorite(7), isTrue);
      expect(repo.log, ['+7']);
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    });

    testWidgets('comes back without logging in → nothing happens', (tester) async {
      final (service, repo) =
          await tester.runAsync(() => setupScriptedFavorites(loggedIn: false)) ?? (throw StateError('setup'));
      await tapAsGuest(tester, logIn: false);
      expect(service.isCourseFavorite(7), isFalse);
      expect(repo.adds, 0);
    });
  });
}
