import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Pages that live together on one page now, each as a part of it: the Quran
/// with its hifz, the family with the friends and the house's jar, the spending
/// with what is «تحت البلاطة», and the journal with the day's
/// moments, voice notes and review. What each part keeps is its own as before;
/// only where it is opened from has moved.
const mergedPages = {
  'quran': ['quran', 'hifz'],
  'family': ['family', 'friends', 'jar'],
  'money': ['money', 'tile'],
  'journal': ['journal', 'moments', 'voice', 'reflection'],
};

/// The page [id] lives on now: itself, or the page it was merged into.
String pageHome(String id) {
  for (final e in mergedPages.entries) {
    if (e.value.contains(id)) return e.key;
  }
  return id;
}

/// Which part of each merged page is open, by the page's id. Opening an old
/// page's id ("hifz") opens its home on that part.
final pagePartProvider = StateProvider.family<String?, String>((ref, page) => null);

/// Opens [id]'s part on its home page, and gives the page to go to.
String openPart(WidgetRef ref, String id) {
  final home = pageHome(id);
  if (home != id || mergedPages.containsKey(id)) ref.read(pagePartProvider(home).notifier).state = id;
  return home;
}
