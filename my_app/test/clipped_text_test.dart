import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:my_app/modules/auth/controllers/auth_controller.dart';
import 'package:my_app/modules/auth/views/auth_views.dart';
import 'package:my_app/theme/app_theme.dart';
import 'package:my_app/widgets/clipped_text.dart';

import 'layout/fakes.dart';
import 'layout/layout_harness.dart';

/// لمس نص مقصوص بـ«…» كان يُغلق التطبيق (SIGTRAP في المحرك). فشل هذه الاختبارات قد يظهر
/// «did not complete»: الانهيار يُنهي عملية الاختبار نفسها.
void main() {
  setUpAll(loadAuditFonts);
  tearDown(Get.reset);

  // هذه القيم تُسقط المحرك مع Text العادي.
  const crashing = '0912345678 أو you@mail.com';
  const style = TextStyle(fontFamily: 'Tajawal', fontSize: 13);

  Widget page(Widget child) => MaterialApp(
    theme: AppTheme.lightTheme,
    home: Scaffold(
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Center(child: child),
      ),
    ),
  );

  void touchAll(WidgetTester tester, Rect area) {
    for (var x = area.left - 2; x < area.right + 2; x += 0.5) {
      tester.hitTestOnBinding(Offset(x, area.center.dy));
    }
  }

  testWidgets('touching any point of a cut text is safe', (tester) async {
    for (var width = 155.0; width <= 165; width += 0.5) {
      await tester.pumpWidget(
        page(
          SizedBox(
            width: width,
            child: const ClippedText(crashing, maxLines: 1, style: style),
          ),
        ),
      );
      expect(tester.renderObject<RenderParagraph>(find.text(crashing)).didExceedMaxLines, isTrue);
      touchAll(tester, tester.getRect(find.text(crashing)));
    }
  });

  testWidgets('a hint too long for its field is safe', (tester) async {
    for (var width = 155.0; width <= 165; width += 0.5) {
      await tester.pumpWidget(
        page(
          SizedBox(
            width: width,
            child: const TextField(
              style: style,
              decoration: InputDecoration(hintText: crashing, contentPadding: EdgeInsets.zero),
            ),
          ),
        ),
      );
      expect(tester.widget<Text>(find.text(crashing)).overflow, TextOverflow.clip);
      touchAll(tester, tester.getRect(find.text(crashing)));
    }
  });

  testWidgets('the text still receives taps, like Text', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      page(
        GestureDetector(
          onTap: () => taps++,
          child: const SizedBox(width: 80, child: ClippedText('Coursy course title', maxLines: 1)),
        ),
      ),
    );
    await tester.tap(find.text('Coursy course title').hitTestable());
    expect(taps, 1);
  });

  testWidgets('the login example fits on narrow phones', (tester) async {
    addTearDown(tester.view.reset);
    for (final locale in ['ar', 'en']) {
      for (final width in [320.0, 360.0, 411.0]) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 640);
        await tester.runAsync(() => registerFakes(loggedIn: false, locale: locale));
        Get.put(AuthController());
        await tester.pumpWidget(
          auditApp(child: const LoginView(), locale: locale, scale: 1.3, boundaryKey: GlobalKey()),
        );
        await tester.showKeyboard(find.byType(TextField).first);
        await tester.pump(const Duration(milliseconds: 600));
        final hint = tester.renderObject<RenderParagraph>(find.text('0912345678'));
        expect(hint.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(hint.size.width + 0.01));
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      }
    }
  });

  test('no unguarded «…» in lib/', () {
    final found = <String>[];
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart') || file.path.endsWith('clipped_text.dart')) continue;
      final source = file.readAsStringSync();
      for (final m in RegExp(r'\bText(?:\.rich)?\(').allMatches(source)) {
        if (m.start > 0 && RegExp(r'\w').hasMatch(source[m.start - 1])) continue;
        var depth = 0, end = m.end - 1;
        do {
          if (source[end] == '(') depth++;
          if (source[end] == ')') depth--;
          end++;
        } while (depth > 0 && end < source.length);
        if (source.substring(m.start, end).contains('TextOverflow.ellipsis')) {
          found.add('${file.path}:${source.substring(0, m.start).split('\n').length}');
        }
      }
      for (final m in RegExp(
        r'\blabelText:|\bhintStyle:(?![^;]{0,220}overflow: TextOverflow\.clip)',
      ).allMatches(source)) {
        found.add('${file.path}:${source.substring(0, m.start).split('\n').length} (field)');
      }
    }
    expect(found, isEmpty, reason: 'use ClippedText (see its doc comment)');
  });
}
