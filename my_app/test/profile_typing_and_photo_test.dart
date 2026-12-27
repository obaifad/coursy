import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide FormData;
import 'package:my_app/core/data/repositories/profile_repository.dart';
import 'package:my_app/core/locale/app_translations.dart';
import 'package:my_app/core/network/api_client.dart';
import 'package:my_app/core/utils/app_toast.dart';
import 'package:my_app/modules/profile/controllers/profile_controller.dart';

import 'layout/fakes.dart';

/// خادم وهمي: يمكن تأخير القراءة ([readGate]) والحفظ ([saveGate])، ورفض الصورة ([photoStatus]).
class _Server implements HttpClientAdapter {
  Map<String, dynamic> user = {
    'id': 1,
    'first_name': 'سامر',
    'last_name': 'الخطيب',
    'phone': '0999123456',
    'gender': 'male',
    'student_profile': {
      'education_level': 'Bachelor',
      'university_id': 1,
      'specialization_id': 1,
      'preferred_categories': [3, 5],
    },
  };
  Completer<void>? readGate;
  Completer<void>? saveGate;
  int waitingReads = 0;
  int photoStatus = 200;
  int photoUploads = 0;
  int saves = 0;

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    var status = 200;
    Object body = {'data': user};
    if (o.data is FormData) {
      photoUploads++;
      status = photoStatus;
      if (status == 422) body = {'message': 'الصورة كبيرة جداً'};
    } else if (o.method == 'PATCH') {
      saves++;
      final sent = o.data as Map;
      await saveGate?.future;
      user = {
        ...user,
        for (final key in ['first_name', 'last_name'])
          if (sent.containsKey(key)) key: sent[key],
      };
      body = {'data': user};
    } else {
      final before = {'data': user};
      waitingReads++;
      await readGate?.future;
      waitingReads--;
      body = before; // الرد كما كان وقت إرسال الطلب
    }
    return ResponseBody.fromBytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Server server;
  late ProfileController c;
  late List<(String, ToastKind)> toasts;

  setUp(() async {
    final tokens = await registerFakes(loggedIn: true, locale: 'ar');
    Get.addTranslations(AppTranslations().keys);
    Get.locale = const Locale('ar');
    toasts = [];
    AppToast.onShow = (title, _, kind) => toasts.add((title, kind));
    server = _Server();
    final client = Get.find<ApiClient>()..dio.httpClientAdapter = server;
    replaceFake<ProfileRepository>(ProfileRepository(client, tokens));
  });
  tearDown(() {
    AppToast.onShow = null;
    Get.reset();
  });

  /// ينتظر الحدث نفسه لا وقتاً ثابتاً: الاختبارات تعمل بالتوازي وقد يبطؤ الجهاز.
  Future<void> until(bool Function() ready) async {
    for (var i = 0; i < 1000 && !ready(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(ready(), isTrue, reason: 'timed out waiting');
  }

  group('typing while the profile is loading', () {
    test('first load: the typed name survives and still counts as unsaved', () async {
      server.readGate = Completer<void>();
      c = Get.put(ProfileController());
      await until(() => server.waitingReads > 0);
      c.firstNameController.text = 'عمر';
      server.readGate!.complete();
      await until(() => c.lastNameController.text == 'الخطيب');

      expect(c.firstNameController.text, 'عمر');
      expect(c.lastNameController.text, 'الخطيب', reason: 'untouched fields still get the server value');
      expect(c.selectedCategoryIds, [3, 5]);
      expect(c.hasChanges.value, isTrue, reason: 'the save button must stay enabled');
      expect(c.pendingChangesCount.value, 1);

      await c.saveProfile();
      expect(server.user['first_name'], 'عمر');
      expect(c.hasChanges.value, isFalse);
    });

    test('a slow refresh keeps text, choices and the cursor', () async {
      c = Get.put(ProfileController());
      await c.openForEdit();
      server.readGate = Completer<void>();
      final refresh = c.refreshForEdit();
      await until(() => server.waitingReads > 0);
      c.lastNameController.value = const TextEditingValue(
        text: 'الأحمد',
        selection: TextSelection.collapsed(offset: 2),
      );
      c.setGender('female');
      c.toggleCategoryId(3);
      c.toggleCategoryId(9);
      server.user = {...server.user, 'first_name': 'سمير'};
      server.readGate!.complete();
      await refresh;

      expect(c.lastNameController.text, 'الأحمد');
      expect(c.lastNameController.selection.baseOffset, 2);
      expect(c.selectedGender.value, 'female');
      expect(c.selectedCategoryIds, [5, 9], reason: 'one removed and one added on top of the server list');
      expect(c.pendingChangesCount.value, 3);
    });

    test('text typed while a save is running stays unsaved instead of disappearing', () async {
      c = Get.put(ProfileController());
      await c.openForEdit();
      c.firstNameController.text = 'عمر';
      server.saveGate = Completer<void>();
      final save = c.saveProfile();
      await until(() => server.saves == 1);
      c.lastNameController.text = 'الأحمد';
      server.saveGate!.complete();
      await save;

      expect(c.firstNameController.text, 'عمر');
      expect(c.lastNameController.text, 'الأحمد');
      expect(c.pendingChangesCount.value, 1);
      expect(c.saveSucceeded.value, isFalse);
    });

    test('a load that started before a save does not bring the old name back', () async {
      c = Get.put(ProfileController());
      await c.openForEdit();
      final slow = server.readGate = Completer<void>();
      final oldLoad = c.loadProfile();
      await until(() => server.waitingReads > 0);
      server.readGate = null;
      c.firstNameController.text = 'عمر';
      await c.saveProfile();
      slow.complete();
      await oldLoad;
      expect(c.firstNameController.text, 'عمر');
      expect(c.hasChanges.value, isFalse);
    });

    test('opening the page again starts from the saved values', () async {
      c = Get.put(ProfileController());
      await c.openForEdit();
      c.firstNameController.text = 'متروك';
      await c.openForEdit();
      expect(c.firstNameController.text, 'سامر');
      expect(c.hasChanges.value, isFalse);
    });

    test('a load that finishes after logout does not fill the form', () async {
      c = Get.put(ProfileController());
      await c.openForEdit();
      server.readGate = Completer<void>();
      final load = c.loadProfile();
      await until(() => server.waitingReads > 0);
      c.clearForLogout();
      server.readGate!.complete();
      await load;
      expect(c.firstNameController.text, isEmpty);
      expect(c.currentEmail, isEmpty);
    });
  });

  group('profile photo', () {
    late Directory dir;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('avatar');
      final photo = File('${dir.path}/a.png');
      await photo.writeAsBytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      c = Get.put(ProfileController());
      await c.openForEdit();
      c.pickedAvatarPath.value = photo.path;
      c.avatarDirty.value = true;
      c.firstNameController.text = 'عمر';
    });
    tearDown(() => dir.delete(recursive: true));

    test('a failed upload is reported, the details are saved and the photo can be retried', () async {
      server.photoStatus = 500;
      await c.saveProfile();
      expect(server.photoUploads, 1);
      expect(server.user['first_name'], 'عمر');
      expect(toasts, [('avatar_upload_failed'.tr, ToastKind.warning)]);
      expect(c.saveSucceeded.value, isFalse);
      expect(c.pendingChangesCount.value, 1, reason: 'only the photo is left');

      toasts.clear();
      server.photoStatus = 200;
      await c.saveProfile();
      expect(server.photoUploads, 2);
      expect(toasts, [('profile_saved'.tr, ToastKind.success)]);
      expect(c.hasChanges.value, isFalse);
      expect(c.saveSucceeded.value, isTrue);
    });

    test('a photo that uploads is reported as saved', () async {
      await c.saveProfile();
      expect(toasts, [('profile_saved'.tr, ToastKind.success)]);
      expect(c.avatarDirty.value, isFalse);
    });
  });
}
