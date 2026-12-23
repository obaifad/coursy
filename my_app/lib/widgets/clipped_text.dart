import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// نص يُقصّ بـ«…» إن لم يتسع. يُستعمل دائماً بدل `Text(overflow: TextOverflow.ellipsis)`.
///
/// لمس نص مقصوص يُغلق التطبيق أحياناً: `RenderParagraph.hitTestChildren` يسأل المحرك عن الحرف تحت الإصبع،
/// وحين تحلّ «…» محل آخر حرف أو حرفين يقرأ SkParagraph خارج النص (SIGTRAP في
/// `TextLine::getGlyphPositionAtCoordinate`، ‏Flutter 3.32.1). هنا يستقبل النص اللمسة كأي [Text]، بلا ذلك
/// السؤال؛ لذا لا يصلح لنص فيه `recognizer` أو ودجت قابل للّمس.
class ClippedText extends StatelessWidget {
  const ClippedText(
    String this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.textScaler,
    this.maxLines,
    this.softWrap,
    this.semanticsLabel,
  }) : span = null;

  const ClippedText.rich(
    InlineSpan this.span, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.textScaler,
    this.maxLines,
    this.softWrap,
    this.semanticsLabel,
  }) : data = null;

  final String? data;
  final InlineSpan? span;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final TextScaler? textScaler;
  final int? maxLines;
  final bool? softWrap;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final span = this.span;
    return _TextHitGuard(
      child: span == null
          ? Text(
              data!,
              style: style,
              strutStyle: strutStyle,
              textAlign: textAlign,
              textDirection: textDirection,
              textScaler: textScaler,
              maxLines: maxLines,
              softWrap: softWrap,
              overflow: TextOverflow.ellipsis,
              semanticsLabel: semanticsLabel,
            )
          : Text.rich(
              span,
              style: style,
              strutStyle: strutStyle,
              textAlign: textAlign,
              textDirection: textDirection,
              textScaler: textScaler,
              maxLines: maxLines,
              softWrap: softWrap,
              overflow: TextOverflow.ellipsis,
              semanticsLabel: semanticsLabel,
            ),
    );
  }
}

class _TextHitGuard extends SingleChildRenderObjectWidget {
  const _TextHitGuard({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTextHitGuard();
}

class _RenderTextHitGuard extends RenderProxyBox {
  /// نتيجة [RenderParagraph] نفسها (`hitTestSelf` فيه true)، دون `hitTestChildren`.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null || !size.contains(position)) return false;
    result.add(BoxHitTestEntry(child, position));
    return true;
  }
}
