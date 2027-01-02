import 'package:intl/intl.dart' show DateFormat;

import '../data/docs/expenses.dart' show money;
import '../data/docs/synced_doc.dart' show dayKey;
import '../data/docs/tile.dart';
import 'app_localizations.dart';

/// The words of «تحت البلاطة», in a file of their own. A key ending in `_her`
/// is how it is said to a woman.
const _ar = {
  'part': 'تحت البلاطة', 'spend': 'المصاريف',
  'mine': 'تحويشتي', 'ours': 'تحويشتنا',
  'open': 'افتح بصباعك', 'open_her': 'افتحي بصباعك',
  'openOr': 'أو بقفل موبايلك', 'ask': 'افتح تحت البلاطة', 'ask_her': 'افتحي تحت البلاطة',
  'not': 'ماتفتحتش. جرّب تاني.', 'not_her': 'ماتفتحتش. جرّبي تاني.',
  'about': 'علبة ليك لوحدك، وعلبة للبيت.\nونس بيكتب بس، ومابيحرّكش فلوس.', 'about_her': 'علبة ليكي لوحدك، وعلبة للبيت.\nونس بيكتب بس، ومابيحرّكش فلوس.',
  'saying': 'القرش الأبيض ينفع في اليوم الأسود.',
  'which': 'تفتح أنهي علبة؟', 'which_her': 'تفتحي أنهي علبة؟',
  'whichAbout': '«تحويشتي» بتاعتك لوحدك.\n«تحويشتنا» للبيت كله.',
  'noLock': 'موبايلك من غير قفل، فأي حد ماسكه يقدر يفتح هنا.',
  'emptyMine': 'العلبة فاضية. أول حاجة تحطها إيه؟', 'emptyMine_her': 'العلبة فاضية. أول حاجة تحطيها إيه؟',
  'put': 'حط حاجة', 'put_her': 'حطي حاجة',
  'hold': 'دوس مطوّل تشوف', 'hold_her': 'دوسي مطوّل تشوفي',
  'letGo': 'شيل صباعك تستخبى', 'letGo_her': 'شيلي صباعك تستخبى',
  'hidden': 'الرقم مستخبي', 'all': 'الكل', 'noPrice': 'من غير سعر',
  'someNoPrice': 'من غير اللي مالوش سعر', 'asOf': 'بأسعار كتبتها يوم {d}', 'asOf_her': 'بأسعار كتبتيها يوم {d}',
  'prices': 'غيّر الأسعار', 'prices_her': 'غيّري الأسعار', 'pricesTitle': 'الأسعار النهارده',
  'zakat': 'احسب زكاتها', 'zakat_her': 'احسبي زكاتها',
  'cash': 'فلوس', 'gold': 'دهب', 'shares': 'أسهم', 'cashPlain': 'كاش',
  'what': 'حطيت إيه؟', 'what_her': 'حطيتي إيه؟',
  'howMuch': 'كام', 'where': 'فين', 'whereHint': 'في البيت، في البنك…', 'home': 'في البيت', 'bank': 'في البنك', 'cur': 'العملة',
  'type': 'نوعه', 'guinea': 'جنيه', 'bangle': 'غويشة', 'ring': 'خاتم', 'bar': 'سبيكة',
  'karat': 'العيار', 'pieces': 'كام واحدة', 'weight': 'الوزن كله', 'gram': 'جرام', 'gramPrice': 'سعر الجرام النهارده', 'gramPriceOf': 'سعر جرام {k}',
  'company': 'الشركة', 'companyHint': 'اسمها', 'count': 'كام سهم', 'sharePrice': 'سعر السهم النهارده', 'sharePriceOf': 'سهم {n}',
  'perhaps': 'اكتبه لو عايز', 'perhaps_her': 'اكتبيه لو عايزة',
  'worth': 'يعني حوالي {m}', 'save': 'حطّها تحت البلاطة', 'save_her': 'حطّيها تحت البلاطة', 'keep': 'احفظ', 'keep_her': 'احفظي', 'back': 'رجوع',
  'needAmount': 'اكتب كام الأول.', 'needAmount_her': 'اكتبي كام الأول.', 'needWeight': 'اكتب الوزن بالجرام.', 'needWeight_her': 'اكتبي الوزن بالجرام.', 'needCount': 'اكتب كام سهم.', 'needCount_her': 'اكتبي كام سهم.', 'badNumber': 'الرقم ده مش واضح.',
  'edit': 'عدّل', 'takeOut': 'شيلها من العلبة', 'takeOut_her': 'شيليها من العلبة', 'gone': 'اتشالت من العلبة',
  'written': 'اتكتبت {d}', 'last': 'آخر سعر يوم {d}', 'list': 'دوس على أي حاجة تعدّلها أو تشيلها.', 'list_her': 'دوسي على أي حاجة تعدّليها أو تشيليها.',
  'onPhone': 'متسجّلة على موبايلك بس', 'inAccount': 'ليها نسخة في حسابك', 'copyWaits': 'آخر تغيير لسه ماوصلش للنسخة',
  'copyTitle': 'نسخة في حسابك',
  'copyWhy': 'دلوقتي اللي هنا على موبايلك بس. لو الموبايل ضاع، التسجيل يضيع معاه.',
  'copyHow': 'النسخة بتتخزن في حسابك على سيرفر ونس، وترجعلك على أي موبايل تدخل منه. مش مقفولة بمفتاح معاك لوحدك، فاللي بيدير السيرفر يقدر يوصلها.', 'copyHow_her': 'النسخة بتتخزن في حسابك على سيرفر ونس، وترجعلك على أي موبايل تدخلي منه. مش مقفولة بمفتاح معاكي لوحدك، فاللي بيدير السيرفر يقدر يوصلها.',
  'copyDo': 'احفظ نسخة', 'copyDo_her': 'احفظي نسخة', 'copyNo': 'خليها على موبايلي بس',
  'copyOn': 'كل تغيير هنا بيتكتب في النسخة لوحده. لو مسحتها، اللي على موبايلك يفضل زي ما هو.', 'copyOn_her': 'كل تغيير هنا بيتكتب في النسخة لوحده. لو مسحتيها، اللي على موبايلك يفضل زي ما هو.',
  'copyDrop': 'امسح النسخة', 'copyDrop_her': 'امسحي النسخة', 'copyFail': 'ماوصلتش للنت. جرّب تاني بعد شوية.', 'copyFail_her': 'ماوصلتش للنت. جرّبي تاني بعد شوية.', 'copyBack': 'رجعت من النسخة اللي في حسابك',
  'oursWaits': 'لسه على موبايلك إنت بس. المشاركة مع حد من البيت جاية.', 'oursWaits_her': 'لسه على موبايلك إنتي بس. المشاركة مع حد من البيت جاية.',
  'lid': 'اكتب على الغطا', 'lid_her': 'اكتبي على الغطا', 'lidTitle': 'بتحوّشوا لإيه؟', 'lidHint': 'لبيت أكبر',
  'zakatFrom': 'الفلوس والدهب جم من «تحويشتي»، وتقدر تغيّرهم.', 'zakatFrom_her': 'الفلوس والدهب جم من «تحويشتي»، وتقدري تغيّريهم.',
  'zakatShares': 'الأسهم مش محسوبة هنا، فاسأل عنها حد تثق فيه.', 'zakatShares_her': 'الأسهم مش محسوبة هنا، فاسألي عنها حد تثقي فيه.',
  'zakatLeft': 'اللي من غير سعر أو بعملة تانية مش محسوب.',
  'catSay': 'القطة مش هتقول لحد',
};

const _en = {
  'part': 'Under the tile', 'spend': 'Spending',
  'mine': 'My savings', 'ours': 'Our savings',
  'open': 'Open with your finger', 'openOr': 'or your phone\'s own lock', 'ask': 'Open what is under the tile',
  'not': 'It didn\'t open. Try again.',
  'about': 'One tin for you alone, and one for the house.\nWanas only writes it down. It never moves money.',
  'saying': 'A white penny for a dark day.',
  'which': 'Which tin?', 'whichAbout': '"My savings" is yours alone.\n"Our savings" is for the house.',
  'noLock': 'Your phone has no lock, so whoever holds it can open this.',
  'emptyMine': 'The tin is empty. What goes in first?',
  'put': 'Put something in', 'hold': 'Hold to see', 'letGo': 'Let go and it hides',
  'hidden': 'The amount is hidden', 'all': 'All of it', 'noPrice': 'no price',
  'someNoPrice': 'without what has no price', 'asOf': 'By prices you wrote on {d}',
  'prices': 'Change the prices', 'pricesTitle': 'Today\'s prices', 'zakat': 'Work out its zakat',
  'cash': 'Money', 'gold': 'Gold', 'shares': 'Shares', 'cashPlain': 'Cash',
  'what': 'What did you put in?',
  'howMuch': 'How much', 'where': 'Where', 'whereHint': 'at home, in the bank…', 'home': 'At home', 'bank': 'In the bank', 'cur': 'Currency',
  'type': 'Kind', 'guinea': 'Pound', 'bangle': 'Bangle', 'ring': 'Ring', 'bar': 'Bar',
  'karat': 'Karat', 'pieces': 'How many', 'weight': 'Whole weight', 'gram': 'grams', 'gramPrice': 'A gram today', 'gramPriceOf': 'A gram of {k}',
  'company': 'Company', 'companyHint': 'its name', 'count': 'How many shares', 'sharePrice': 'A share today', 'sharePriceOf': '{n} share',
  'perhaps': 'if you like',
  'worth': 'About {m}', 'save': 'Put it under the tile', 'keep': 'Save', 'back': 'Back',
  'needAmount': 'Write how much first.', 'needWeight': 'Write its weight in grams.', 'needCount': 'Write how many shares.', 'badNumber': 'That number isn\'t clear.',
  'edit': 'Change', 'takeOut': 'Take it out', 'gone': 'Taken out of the tin',
  'written': 'Written {d}', 'last': 'Last price {d}', 'list': 'Tap anything to change it or take it out.',
  'onPhone': 'Only on this phone', 'inAccount': 'There is a copy in your account', 'copyWaits': 'The last change hasn\'t reached the copy yet',
  'copyTitle': 'A copy in your account',
  'copyWhy': 'What is here is only on this phone now. If the phone is lost, it is lost too.',
  'copyHow': 'The copy is kept in your account on Wanas\'s server, and comes back on any phone you sign in on. It isn\'t locked with a key only you hold, so whoever runs the server could reach it.',
  'copyDo': 'Keep a copy', 'copyNo': 'Leave it on my phone only',
  'copyOn': 'Every change here is written to the copy by itself. If you delete it, what is on your phone stays.',
  'copyDrop': 'Delete the copy', 'copyFail': 'No connection. Try again in a while.', 'copyBack': 'Brought back from the copy in your account',
  'oursWaits': 'Still on your phone only. Sharing it with someone at home is coming.',
  'lid': 'Write on the lid', 'lidTitle': 'What are you saving for?', 'lidHint': 'A bigger home',
  'zakatFrom': 'The money and the gold came from "My savings", and you can change them.',
  'zakatShares': 'Shares aren\'t counted here, so ask someone you trust about them.',
  'zakatLeft': 'What has no price, or is in another currency, isn\'t counted.',
  'catSay': 'The cat won\'t tell anyone',
};

/// One, two, three to ten, and more, as Arabic counts them.
const _many = {
  'guinea': ('جنيه', 'جنيهين', 'جنيهات', 'جنيه'),
  'bangle': ('غويشة', 'غويشتين', 'غوايش', 'غويشة'),
  'ring': ('خاتم', 'خاتمين', 'خواتم', 'خاتم'),
  'bar': ('سبيكة', 'سبيكتين', 'سبايك', 'سبيكة'),
  'share': ('سهم', 'سهمين', 'أسهم', 'سهم'),
};
const _manyEn = {'guinea': 'pound', 'bangle': 'bangle', 'ring': 'ring', 'bar': 'bar', 'share': 'share'};

/// Everything the tile's pages say.
class TileWords {
  final AppLocalizations l10n;
  final bool her;
  const TileWords(this.l10n, {this.her = false});

  bool get ar => l10n.isRtl;
  String call(String k, [Map<String, Object> fill = const {}]) {
    final w = ar ? _ar : _en;
    var out = (her ? w['${k}_her'] : null) ?? w[k] ?? k;
    fill.forEach((a, b) => out = out.replaceAll('{$a}', '$b'));
    return out;
  }

  String counted(String of, num n) {
    final whole = n == n.roundToDouble(), s = money(n.toDouble());
    if (!ar) return '$s ${_manyEn[of]}${n == 1 ? '' : 's'}';
    final (one, two, few, many) = _many[of]!;
    return !whole ? '$s $many' : switch (n.round()) { 1 => one, 2 => two, >= 3 && <= 10 => '$s $few', _ => '$s $many' };
  }

  String sum(double n, String cur) => '${money(n)} ${l10n.get('cur_$cur')}';

  /// Each currency by itself, on one line.
  String sums(Map<String, double> m) => m.entries.map((e) => sum(e.value, e.key)).join(ar ? ' و' : ' + ');
  String join(Iterable<String> s) => s.join(ar ? '، ' : ', ');
  String and(List<String> s) => s.length < 2 ? s.join() : ar ? '${s.sublist(0, s.length - 1).join('، ')} و${s.last}' : '${s.sublist(0, s.length - 1).join(', ')} and ${s.last}';

  String day(String key, DateTime now) {
    final d = DateTime.tryParse(key);
    if (d == null) return key;
    final lang = l10n.locale.languageCode, month = DateFormat.MMMM(lang).format(d);
    return '${ar ? '${d.day} $month' : '$month ${d.day}'}${now.difference(d).inDays.abs() < 300 ? '' : ' ${d.year}'}';
  }

  String kind(TinKind k) => call(k.name);

  /// The name of one thing.
  String name(TinItem i) => switch (i.kind) {
        TinKind.cash => i.name.isEmpty ? call('cashPlain') : i.name,
        TinKind.gold => counted(i.gold.name, i.pieces),
        TinKind.shares => i.name.isEmpty ? call('shares') : i.name,
      };

  /// What a line says of everything of one kind: nothing that gives the sum
  /// away while it's hidden.
  String line(TinKind k, List<TinItem> items, {required bool seen}) {
    switch (k) {
      case TinKind.cash:
        return join({for (final i in items) name(i)});
      case TinKind.gold:
        final grams = items.fold(0.0, (s, i) => s + i.grams);
        if (seen) return '${money(grams)} ${call('gram')}';
        return and([for (final g in GoldKind.values) if (items.any((i) => i.gold == g)) counted(g.name, items.where((i) => i.gold == g).fold(0, (s, i) => s + i.pieces))]);
      case TinKind.shares:
        if (seen) return counted('share', items.fold(0.0, (s, i) => s + i.count));
        return join({for (final i in items) name(i)});
    }
  }
}

/// Today's key, for prices written now.
String tileToday(DateTime now) => dayKey(now);
