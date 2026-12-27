/// Puts right the prayer names the speech model mishears, like "الفقر" for
/// "الفجر". Only where a prayer belongs: after a verb of praying, or in a list
/// that a prayer started ("ماصليتش ولا الظهر ولا الفقر").
String fixHeard(String text) {
  var expecting = false;
  return text.replaceAllMapped(RegExp(r'\p{L}+', unicode: true), (m) {
    final word = m[0]!;
    if (_praying.hasMatch(word)) {
      expecting = true;
      return word;
    }
    if (!expecting || _between.contains(word)) return word;
    final and = word.startsWith('وال') ? 'و' : '';
    final name = word.substring(and.length);
    if (_prayers.contains(name)) return word;
    if (name.startsWith('ال')) {
      for (final p in _prayers) {
        if (_oneApart(name, p)) return '$and$p';
      }
    }
    expecting = false;
    return word;
  });
}

// Not "وصلت", which is far more often "I arrived".
final _praying = RegExp(r'^(?:ما|م)?(?:[اهبنيت]|هن|هت|بن|بت)?صل(?:ي\p{L}{0,4}|ى|تش|اه|اة|وات)$', unicode: true);
const _between = {'ولا', 'لا', 'و', 'كمان', 'برضه', 'بس', 'فرض', 'صلاة', 'صلاه', 'حتى'};
const _prayers = ['الفجر', 'الضهر', 'الظهر', 'العصر', 'المغرب', 'العشا', 'العشاء'];

/// One letter changed, added or missing.
bool _oneApart(String a, String b) {
  if (a.length > b.length) return _oneApart(b, a);
  if (b.length - a.length > 1) return false;
  var i = 0;
  while (i < a.length && a[i] == b[i]) {
    i++;
  }
  return a.length == b.length ? a.substring(i + 1) == b.substring(i + 1) : a.substring(i) == b.substring(i + 1);
}
