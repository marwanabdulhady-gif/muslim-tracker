import 'package:flutter/material.dart';

import '../../data/gentle_words.dart';
import '../../data/quran/quran_text.dart' show openTanween;
import '../../theme/app_palette.dart';

/// A verse or a hadith taped into the journal, with where it's from.
class QuoteCard extends StatelessWidget {
  final Quote quote;
  final Color color;
  final String lang;
  const QuoteCard(this.quote, {super.key, required this.color, required this.lang});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final base = context.text.titleLarge?.copyWith(color: p.ink, height: quote.quran ? 2.1 : 1.8, fontSize: 21);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: BorderDirectional(start: BorderSide(color: color.withValues(alpha: 0.6), width: 4)),
      ),
      child: Column(children: [
        Text(
          quote.quran ? '﴿ ${openTanween(quote.text)} ﴾' : '«${quote.text}»',
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: base?.copyWith(fontFamily: quote.quran ? 'Amiri Quran' : 'Amiri'),
        ),
        if (lang != 'ar') ...[
          const SizedBox(height: 4),
          Text(quote.meaning, textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: p.ink)),
        ],
        const SizedBox(height: 4),
        Text(quote.source(lang), style: context.text.labelMedium?.copyWith(color: p.muted)),
      ]),
    );
  }
}
