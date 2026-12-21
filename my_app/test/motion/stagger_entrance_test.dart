import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/widgets/motion/stagger_entrance.dart';

Widget _app(Widget child, {bool reduce = false}) => MaterialApp(
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
      child: Scaffold(body: child),
    ),
  ),
);

Widget _list(int count, {Key? key}) => StaggerGroup(
  key: key,
  child: Column(
    children: [
      for (var i = 0; i < count; i++)
        StaggerEntrance(
          index: i,
          child: SizedBox(height: 20, child: Text('item $i')),
        ),
    ],
  ),
);

double _opacityOf(WidgetTester tester, String text) {
  final finder = find.ancestor(of: find.text(text), matching: find.byType(Opacity));
  if (finder.evaluate().isEmpty) return 1;
  return tester.widget<Opacity>(finder.first).opacity;
}

void main() {
  testWidgets('cards enter one after another, then settle with no wrappers', (tester) async {
    await tester.pumpWidget(_app(_list(4)));
    await tester.pump(const Duration(milliseconds: 120));
    final first = _opacityOf(tester, 'item 0');
    final last = _opacityOf(tester, 'item 3');
    expect(first, greaterThan(last), reason: 'the first card is ahead of the last');
    expect(last, lessThan(1));

    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 4; i++) {
      expect(_opacityOf(tester, 'item $i'), 1);
    }
    expect(find.byType(Opacity), findsNothing);
  });

  testWidgets('cards built after the window (scrolling back) appear still', (tester) async {
    await tester.pumpWidget(_app(_list(1)));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(_app(_list(3)));
    await tester.pump();
    expect(find.byType(Opacity), findsNothing);
  });

  testWidgets('a new group key replays the entrance (filter change)', (tester) async {
    await tester.pumpWidget(_app(_list(2, key: const ValueKey(1))));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(_app(_list(2, key: const ValueKey(2))));
    await tester.pump(const Duration(milliseconds: 60));
    expect(_opacityOf(tester, 'item 1'), lessThan(1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('no movement with reduced motion or past the first eight', (tester) async {
    await tester.pumpWidget(_app(_list(3), reduce: true));
    await tester.pump();
    expect(find.byType(Opacity), findsNothing);

    await tester.pumpWidget(_app(_list(10, key: const ValueKey('long'))));
    await tester.pump(const Duration(milliseconds: 10));
    expect(_opacityOf(tester, 'item 9'), 1);
    await tester.pump(const Duration(seconds: 1));
  });
}
