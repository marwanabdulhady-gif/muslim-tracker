import 'package:flutter/material.dart';

import 'doodle_icons.dart';

/// A drop-in for [Text]: any emoji or mark inside the words is drawn with the
/// journal's pen instead of the phone's emoji font.
class InkText extends StatelessWidget {
  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  const InkText(this.data, {super.key, this.style, this.textAlign, this.maxLines, this.overflow});

  static final _marks = RegExp(
    r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{23E9}-\u{23FF}\u{21A9}\u{21AA}][\u{1F3FB}-\u{1F3FF}\u{FE0F}]*'
    r'(?:\u{200D}[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]\u{FE0F}?)*',
    unicode: true,
  );

  @override
  Widget build(BuildContext context) {
    final marks = [
      for (final m in _marks.allMatches(data))
        if (EmojiGlyph.has(m[0]!)) m,
    ];
    if (marks.isEmpty) {
      return Text(data, style: style, textAlign: textAlign, maxLines: maxLines, overflow: overflow);
    }
    final full = DefaultTextStyle.of(context).style.merge(style);
    // Inline widgets grow with the user's text size on their own.
    final size = (full.fontSize ?? 14) * 1.2;
    final spans = <InlineSpan>[];
    var at = 0;
    for (final m in marks) {
      if (m.start > at) spans.add(TextSpan(text: data.substring(at, m.start)));
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: EmojiGlyph(m[0]!, size: size, color: full.color, bold: '✓✕✗☾↪↩☐⬇'.contains(m[0]!)),
      ));
      at = m.end;
    }
    if (at < data.length) spans.add(TextSpan(text: data.substring(at)));
    return Text.rich(TextSpan(children: spans), style: style, textAlign: textAlign, maxLines: maxLines, overflow: overflow);
  }
}

/// [style] made only as small as it takes for the longest word of [text] to
/// fit in [width]: a name is never broken over two lines.
TextStyle wholeWords(BuildContext context, String text, TextStyle style, double width) {
  final full = DefaultTextStyle.of(context).style.merge(style);
  var widest = 0.0;
  for (final word in text.split(RegExp(r'\s+'))) {
    final painter = TextPainter(
      text: TextSpan(text: word, style: full),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    if (painter.width > widest) widest = painter.width;
    painter.dispose();
  }
  if (widest <= width) return style;
  return style.copyWith(fontSize: (full.fontSize ?? 14) * width / widest * 0.98);
}
