import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/widgets/motion/liquid_pill.dart';

void main() {
  const a = Rect.fromLTWH(0, 0, 40, 28);
  const b = Rect.fromLTWH(200, 0, 40, 28);

  test('starts on the old tab and lands exactly on the new one', () {
    expect(liquidRect(a, b, 0), a);
    expect(liquidRect(a, b, 1), b);
    expect(liquidRect(b, a, 1), a);
  });

  test('stretches on the way and squashes a little', () {
    final mid = liquidRect(a, b, 0.4);
    expect(mid.width, greaterThan(60));
    expect(mid.height, lessThan(28));
    expect(mid.left, greaterThanOrEqualTo(0));
    expect(mid.right, lessThanOrEqualTo(240));
  });

  test('the leading edge moves first in either direction', () {
    final right = liquidRect(a, b, 0.2);
    expect(right.right - a.right, greaterThan(right.left - a.left));
    final left = liquidRect(b, a, 0.2);
    expect(b.left - left.left, greaterThan(b.right - left.right));
  });

  test('a zero-size target (home button) shrinks the pill away', () {
    final home = Rect.fromCenter(center: const Offset(120, 14), width: 0, height: 0);
    expect(liquidRect(a, home, 1).width, 0);
  });
}
