/// Compiled once: normalisation runs per settings section per build
/// while searching.
final _whitespaceRun = RegExp(r'\s+');

/// Matching for the Settings search field.
///
/// Settings grew past eighteen sections; finding "calculation method" meant
/// scrolling the whole notebook page. Search matches section titles and
/// subtitles in the current language, with Arabic spelling forgiven:
/// diacritics and tatweel ignored, ة/ه, ى/ي, إ/أ/آ/ا treated as one letter —
/// because nobody types «طريقة الحساب» with perfect hamzas on a phone.
String normalizeSearchText(String s) {
  final b = StringBuffer();
  for (final rune in s.toLowerCase().runes) {
    if (rune >= 0x064B && rune <= 0x0652) continue; // tanween/harakat
    if (rune == 0x0640) continue; // tatweel
    b.writeCharCode(switch (rune) {
      0x0625 || 0x0623 || 0x0622 => 0x0627, // إ أ آ -> ا
      0x0629 => 0x0647, // ة -> ه
      0x0649 => 0x064A, // ى -> ي
      0x0624 => 0x0648, // ؤ -> و
      0x0626 => 0x064A, // ئ -> ي
      _ => rune,
    });
  }
  return b.toString().replaceAll(_whitespaceRun, ' ').trim();
}

/// True when every word of [query] appears in any of [haystacks].
bool matchesSettingsQuery(String query, Iterable<String?> haystacks) {
  final q = normalizeSearchText(query);
  if (q.isEmpty) return true;
  final hay = normalizeSearchText(haystacks.whereType<String>().join(' '));
  return q.split(' ').every(hay.contains);
}
