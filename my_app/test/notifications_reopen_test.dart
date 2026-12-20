import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/core/cache/memory_cache.dart';
import 'package:my_app/core/network/api_client.dart';
import 'package:my_app/core/network/api_endpoints.dart';
import 'package:my_app/core/session/remote_notification_sync.dart';
import 'package:my_app/modules/notifications/controllers/notifications_controller.dart';
import 'package:my_app/modules/notifications/views/notifications_view.dart';
import 'package:my_app/routes/app_pages.dart';
import 'package:my_app/routes/app_routes.dart';

import 'layout/fakes.dart';

const _fetch = 'fetchNotificationsPage';

/// المسار الحقيقي (بربطه) بصفحة بسيطة بدل الواجهة.
Widget _app() {
  final real = AppPages.pages.firstWhere((p) => p.name == AppRoutes.notifications);
  return GetMaterialApp(
    initialRoute: '/start',
    getPages: [
      GetPage(name: '/start', page: () => const Text('start')),
      GetPage(name: AppRoutes.notifications, page: () => const Text('notifications'), binding: real.binding),
    ],
  );
}

Future<void> _open(WidgetTester tester) async {
  Get.toNamed(AppRoutes.notifications);
  await tester.pumpAndSettle();
}

Future<void> _close(WidgetTester tester) async {
  Get.back();
  await tester.pumpAndSettle();
}

void main() {
  late DateTime now;

  setUp(() async {
    FakeApi.reset();
    await registerFakes(loggedIn: true, locale: 'ar');
    Get.put(MemoryCache());
    now = DateTime(2026, 12, 20, 12);
    MemoryCache.clock = () => now;
  });

  tearDown(() {
    MemoryCache.clock = DateTime.now;
    FakeApi.reset();
    Get.reset();
  });

  testWidgets('no refresh button in the header (pull to refresh stays)', (tester) async {
    Get.put(NotificationsController(), permanent: true);
    await tester.pumpWidget(const GetMaterialApp(home: NotificationsView()));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.refresh_rounded), findsNothing);
    expect(find.byType(RefreshIndicator), findsOneWidget);
  });

  testWidgets('reopening within 2 minutes shows the kept list with no request', (tester) async {
    await tester.pumpWidget(_app());
    await _open(tester);
    expect(FakeApi.count(_fetch), 1);
    final c = Get.find<NotificationsController>();
    expect(c.items, isNotEmpty);
    await _close(tester);

    expect(Get.isRegistered<NotificationsController>(), isTrue, reason: 'kept after leaving the screen');
    now = now.add(const Duration(seconds: 1));
    Get.toNamed(AppRoutes.notifications);
    await tester.pump();
    expect(c.isLoading.value, isFalse, reason: 'no skeleton: the list is already there');
    expect(c.items, isNotEmpty);
    await tester.pumpAndSettle();
    expect(FakeApi.count(_fetch), 1);
  });

  testWidgets('after 2 minutes the next open refreshes silently', (tester) async {
    await tester.pumpWidget(_app());
    await _open(tester);
    await _close(tester);

    now = now.add(NotificationsController.staleAfter);
    Get.toNamed(AppRoutes.notifications);
    await tester.pump();
    expect(Get.find<NotificationsController>().isLoading.value, isFalse);
    await tester.pumpAndSettle();
    expect(FakeApi.count(_fetch), 2);
  });

  testWidgets('a push while closed costs no request; the next open refreshes', (tester) async {
    await tester.pumpWidget(_app());
    await _open(tester);
    await _close(tester);

    await RemoteNotificationSync.onMessageReceived(const {'type': 'info'});
    await tester.pumpAndSettle();
    expect(FakeApi.count(_fetch), 1);

    await _open(tester);
    expect(FakeApi.count(_fetch), 2);
  });

  testWidgets('a push while the screen is open refreshes it at once', (tester) async {
    await tester.pumpWidget(_app());
    await _open(tester);

    await RemoteNotificationSync.onMessageReceived(const {'type': 'info'});
    await tester.pumpAndSettle();
    expect(FakeApi.count(_fetch), 2);
  });

  testWidgets('logout clears the kept list; the next open loads again', (tester) async {
    await tester.pumpWidget(_app());
    await _open(tester);
    await _close(tester);

    final c = Get.find<NotificationsController>();
    c.clearForLogout();
    expect(c.items, isEmpty);

    await _open(tester);
    expect(FakeApi.count(_fetch), 2);
    expect(c.items, isNotEmpty);
  });

  test('page one of notifications is kept on disk', () {
    expect(ApiClient.diskCachedPaths, contains(ApiEndpoints.studentNotifications));
  });
}
