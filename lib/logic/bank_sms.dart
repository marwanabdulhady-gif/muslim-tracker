/// Reads bank text messages on the phone and turns card purchases,
/// withdrawals and transfers into suggested expenses.
///
/// Pure rules — no network, no AI. Unknown formats are simply skipped
/// (the offline-model build can try those with the model).
library;

/// One raw text message from the phone's inbox.
class SmsMessage {
  final String sender;
  final String body;
  final DateTime date;
  const SmsMessage(this.sender, this.body, this.date);
}

enum TxnKind { purchase, withdrawal, transfer, bill }

/// A spending found in a bank message, waiting for the user to confirm.
class BankTxn {
  final double amount;
  final String currency; // as written in the message, normalized (SAR, EGP…)
  final String merchant;
  final DateTime date;
  final TxnKind kind;
  final String category; // guessed expense category id
  final String ref; // fingerprint so the same message is never added twice
  final String sender;
  const BankTxn({
    required this.amount,
    required this.currency,
    required this.merchant,
    required this.date,
    required this.kind,
    required this.category,
    required this.ref,
    required this.sender,
  });
}

/// Arabic-Indic digits and separators → ASCII.
String normalizeDigits(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    final i = ar.indexOf(ch);
    final j = fa.indexOf(ch);
    if (i >= 0) {
      b.write(i);
    } else if (j >= 0) {
      b.write(j);
    } else if (ch == '٫') {
      b.write('.');
    } else if (ch == '٬') {
      b.write(',');
    } else {
      b.write(ch);
    }
  }
  return b.toString();
}

/// Stable short fingerprint of a message (FNV-1a).
String smsRef(SmsMessage m) {
  var h = 0x811c9dc5;
  for (final c in '${m.sender}|${m.date.millisecondsSinceEpoch ~/ 1000}|${m.body}'.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return 's${h.toRadixString(36)}';
}

const _currencyWords = <String, String>{
  'SAR': 'SAR', 'SR': 'SAR', 'ر.س': 'SAR', 'رس': 'SAR', 'ريال': 'SAR', 'ر.س.': 'SAR',
  'EGP': 'EGP', 'LE': 'EGP', 'جنيه': 'EGP', 'ج.م': 'EGP', 'جم': 'EGP',
  'AED': 'AED', 'درهم': 'AED',
  'KWD': 'KWD', 'QAR': 'QAR', 'BHD': 'BHD', 'OMR': 'OMR',
  'USD': 'USD', '\$': 'USD', 'دولار': 'USD',
  'EUR': 'EUR', '€': 'EUR', 'يورو': 'EUR',
};

final _cur = _currencyWords.keys.map(RegExp.escape).join('|');
final _num = r'(\d{1,3}(?:,\d{3})+(?:\.\d+)?|\d+(?:\.\d+)?)';
final _curThenNum = RegExp('($_cur)\\s*:?\\s*$_num', caseSensitive: false);
final _numThenCur = RegExp('$_num\\s*($_cur)(?![A-Za-z])', caseSensitive: false);
final _labelNum = RegExp('(?:مبلغ|بمبلغ|المبلغ|amount|amt)\\s*:?\\s*$_num', caseSensitive: false);

// Never touch one-time codes or log-in messages.
final _secret = RegExp(r'OTP|one[- ]time|verification|رمز التحقق|رمز التفعيل|كلمة المرور|الرمز السري|كود التحقق|passcode', caseSensitive: false);
// Money coming in, declined or reversed: not a spending.
final _notSpend = RegExp(
    r'إيداع|ايداع|حوالة واردة|استرداد|مسترد|credited|deposit|received|refund|reversal|مرفوضة|مرفوض|تم رفض|declined|failed|لم تتم|غير ناجحة|عكس العملية',
    caseSensitive: false);
final _withdraw = RegExp(r'سحب|صراف|ATM|withdraw', caseSensitive: false);
final _transfer = RegExp(r'حوالة|تحويل|transfer|حواله', caseSensitive: false);
final _bill = RegExp(r'سداد|فاتورة|bill|SADAD', caseSensitive: false);
final _purchase = RegExp(
    r'شراء|مدى|mada|purchase|POS|نقاط البيع|apple ?pay|خصم|مدين|debit|spent|دفع|payment|بطاقة|card|اشتراك',
    caseSensitive: false);
final _balance = RegExp(r'(?:الرصيد|رصيدك|رصيد|المتاح|balance|bal\b|avl|avail)', caseSensitive: false);

/// Bank-like sender IDs (helps when the message has no currency word).
final _bankSender = RegExp(
    r'bank|rajhi|alahli|snb|riyad|sabb|anb|alinma|inma|albilad|bilad|jazira|bsf|fransi|stc ?pay|urpay|mada|nbe|cib|qnb|misr|banque|hsbc|emirates|enbd|adcb|fab|mashreq|kfh|nbk|بنك|مصرف|الراجحي|الأهلي|الانماء|الإنماء|البلاد|الرياض',
    caseSensitive: false);

bool looksLikeBank(SmsMessage m) =>
    !_secret.hasMatch(m.body) &&
    (_bankSender.hasMatch(m.sender) || _curThenNum.hasMatch(normalizeDigits(m.body)) || _numThenCur.hasMatch(normalizeDigits(m.body)));

double? _toAmount(String s) => double.tryParse(s.replaceAll(',', ''));

/// The message with any "balance: …" part removed so it's not read as the amount.
String _withoutBalance(String body) {
  final lines = body.split(RegExp(r'[\n\r]+'));
  final kept = lines.where((l) => !_balance.hasMatch(l)).toList();
  if (kept.isNotEmpty && kept.length < lines.length) return kept.join('\n');
  final m = _balance.firstMatch(body);
  return m == null || m.start == 0 ? body : body.substring(0, m.start);
}

String _merchant(String body) {
  final pats = [
    RegExp(r'(?:لدى|لدي|عند|في متجر|التاجر|المتجر)\s*:?\s*([^\n\r]+)'),
    RegExp(r'(?:\bat|\bfrom merchant|\bmerchant)\s*:?\s*([^\n\r]+)', caseSensitive: false),
    RegExp(r'(?:إلى|الى|للمستفيد|المستفيد|to)\s*:?\s*([^\n\r]+)', caseSensitive: false),
    RegExp(r'(?:من|from)\s*:\s*([^\n\r]+)', caseSensitive: false),
  ];
  for (final p in pats) {
    final m = p.firstMatch(body);
    if (m == null) continue;
    var s = m.group(1)!.trim();
    s = s.split(RegExp(r'\s+(?:بتاريخ|في\s+\d|on\s+\d|بمبلغ|مبلغ|amount|at\s+\d|الساعة|date)', caseSensitive: false)).first;
    s = s.replaceAll(RegExp(r'[\*\.,;:،]+$'), '').trim();
    if (RegExp(r'^\d').hasMatch(s) || s.length < 2) continue;
    return s.length > 40 ? s.substring(0, 40) : s;
  }
  return '';
}

const _merchantCategories = <String, List<String>>{
  'food': [
    'hunger', 'هنقر', 'jahez', 'جاهز', 'mrsool', 'مرسول', 'talabat', 'طلبات', 'careem food', 'toyou', 'ذا شفز', 'chefz',
    'mcdonald', 'ماكدونالدز', 'kfc', 'كنتاكي', 'albaik', 'البيك', 'kudu', 'كودو', 'starbucks', 'ستاربكس', 'dunkin', 'cafe',
    'كافيه', 'مقهى', 'coffee', 'restaurant', 'مطعم', 'pizza', 'بيتزا', 'burger', 'برجر', 'shawarma', 'شاورما', 'barns', 'بارنز',
    'half million', 'herfy', 'هرفي', 'dominos', 'subway',
  ],
  'groceries': [
    'panda', 'بنده', 'danube', 'الدانوب', 'othaim', 'العثيم', 'carrefour', 'كارفور', 'lulu', 'لولو', 'tamimi', 'التميمي',
    'nesto', 'نستو', 'farm', 'المزرعة', 'bindawood', 'بن داود', 'hyper', 'هايبر', 'market', 'ماركت', 'بقالة', 'tamweenat',
    'nana', 'نعناع', 'grocery', 'سوبر', 'super',
  ],
  'transport': [
    'uber', 'أوبر', 'اوبر', 'careem', 'كريم', 'bolt', 'jeeny', 'جيني', 'aldrees', 'الدريس', 'petromin', 'بترومين', 'sasco',
    'ساسكو', 'naft', 'نفط', 'fuel', 'وقود', 'بنزين', 'محطة', 'station', 'parking', 'مواقف', 'saptco', 'سابتكو', 'metro',
    'مترو', 'train', 'قطار', 'saudia', 'السعودية للطيران', 'flynas', 'flyadeal', 'طيران', 'airline',
  ],
  'bills': [
    'stc', 'mobily', 'موبايلي', 'zain', 'زين', 'virgin', 'salam', 'سلام', 'electric', 'الكهرباء', 'water', 'المياه',
    'nwc', 'internet', 'انترنت', 'sadad', 'سداد', 'فاتورة', 'netflix', 'shahid', 'شاهد', 'spotify', 'icloud', 'apple.com',
    'google', 'youtube', 'osn', 'vodafone', 'فودافون', 'orange', 'اورنج', 'etisalat', 'اتصالات',
  ],
  'health': [
    'nahdi', 'النهدي', 'dawaa', 'الدواء', 'pharmacy', 'صيدلية', 'صيدليه', 'hospital', 'مستشفى', 'clinic', 'عيادة',
    'مجمع طبي', 'medical', 'مختبر', 'dental', 'أسنان', 'whites', 'وايتس', 'gym', 'fitness', 'نادي',
  ],
  'shopping': [
    'amazon', 'امازون', 'أمازون', 'noon', 'نون', 'shein', 'شي ان', 'namshi', 'نمشي', 'ikea', 'ايكيا', 'extra', 'اكسترا',
    'jarir', 'جرير', 'centrepoint', 'سنتربوينت', 'zara', 'h&m', 'mall', 'مول', 'aliexpress', 'temu', 'store', 'متجر',
  ],
  'home': ['ساكو', 'saco', 'furniture', 'أثاث', 'home box', 'هوم', 'rent', 'إيجار', 'ايجار', 'ejar', 'إيجار'],
  'learning': ['udemy', 'coursera', 'kindle', 'book', 'مكتبة', 'كتب', 'school', 'مدرسة', 'university', 'جامعة', 'course', 'دورة'],
  'charity': ['ehsan', 'إحسان', 'احسان', 'jood', 'جود', 'charity', 'خيرية', 'صدقة', 'زكاة', 'زكاه', 'تبرع', 'donat', 'وقف', 'جمعية'],
};

/// Stable key for a merchant so "PANDA 1234", "Panda #88" and "بنده ٥"
/// teach the same lesson. Branch numbers and punctuation are noise; the
/// words are the merchant. Empty when nothing word-like remains.
String normalizeMerchantKey(String merchant) {
  var t = normalizeDigits(merchant).toLowerCase();
  t = t.replaceAll(RegExp(r'[0-9]+'), ' ');
  t = t.replaceAll(RegExp(r'[^\p{L}\s]', unicode: true), ' ');
  t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  // Arabic spelling variants of the same shop name.
  t = t.replaceAll('إ', 'ا').replaceAll('أ', 'ا').replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه').replaceAll('ى', 'ي');
  return t;
}

/// The category the user themselves confirmed for this merchant before,
/// or null. Learned mappings outrank the built-in keyword guess — the
/// user's own correction is stronger evidence than our dictionary
/// (two-tier categorisation, as in open-source finance apps).
String? learnedCategoryFor(String merchant, Map<String, String> learned) {
  final key = normalizeMerchantKey(merchant);
  if (key.isEmpty) return null;
  return learned[key];
}

/// Best-guess expense category for a merchant name / message.
String guessCategory(String text, {TxnKind kind = TxnKind.purchase}) {
  final t = text.toLowerCase();
  for (final e in _merchantCategories.entries) {
    for (final w in e.value) {
      if (t.contains(w.toLowerCase())) return e.key;
    }
  }
  if (kind == TxnKind.bill) return 'bills';
  if (kind == TxnKind.transfer) return 'family';
  return 'other';
}

/// Reads one message. Returns null for anything that isn't a clear spending.
BankTxn? parseBankSms(SmsMessage m) {
  if (_secret.hasMatch(m.body) || _notSpend.hasMatch(m.body)) return null;
  final body = normalizeDigits(m.body);
  final kind = _withdraw.hasMatch(body)
      ? TxnKind.withdrawal
      : _bill.hasMatch(body)
          ? TxnKind.bill
          : _transfer.hasMatch(body)
              ? TxnKind.transfer
              : _purchase.hasMatch(body)
                  ? TxnKind.purchase
                  : null;
  if (kind == null) return null;

  final money = _withoutBalance(body);
  double? amount;
  String currency = '';
  final a = _curThenNum.firstMatch(money);
  final b = _numThenCur.firstMatch(money);
  // Use whichever pattern appears first in the message.
  if (a != null && (b == null || a.start <= b.start)) {
    currency = _currencyWords[a.group(1)!.toUpperCase()] ?? _currencyWords[a.group(1)!] ?? '';
    amount = _toAmount(a.group(2)!);
  } else if (b != null) {
    currency = _currencyWords[b.group(2)!.toUpperCase()] ?? _currencyWords[b.group(2)!] ?? '';
    amount = _toAmount(b.group(1)!);
  } else if (_bankSender.hasMatch(m.sender)) {
    final c = _labelNum.firstMatch(money);
    if (c != null) amount = _toAmount(c.group(1)!);
  }
  if (amount == null || amount <= 0 || amount > 1000000) return null;

  final merchant = _merchant(body);
  return BankTxn(
    amount: amount,
    currency: currency,
    merchant: merchant,
    date: m.date,
    kind: kind,
    category: kind == TxnKind.withdrawal ? 'other' : guessCategory(merchant.isNotEmpty ? merchant : body, kind: kind),
    ref: smsRef(m),
    sender: m.sender,
  );
}

/// All new spendings in [messages], newest first, skipping those in [seen].
List<BankTxn> findSpendings(Iterable<SmsMessage> messages, {Set<String> seen = const {}}) {
  final out = <BankTxn>[];
  for (final m in messages) {
    final ref = smsRef(m);
    if (seen.contains(ref)) continue;
    final t = parseBankSms(m);
    if (t != null) out.add(t);
  }
  out.sort((a, b) => b.date.compareTo(a.date));
  return out;
}
