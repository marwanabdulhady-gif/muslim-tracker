/// Reads bank text messages on the phone and turns card purchases,
/// withdrawals and transfers into suggested expenses.
///
/// Pure rules — no network, no AI. Unknown formats are simply skipped
/// (the offline-model build can try those with the model).
///
/// The automatic inbox path is gated in layers, each one cheap and local:
/// verified sender ID → no one-time codes → no marketing / links /
/// money-in → spending pattern → fingerprint dedupe → and finally the
/// user's own confirmation before anything is saved. Nothing here saves;
/// it only suggests.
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

/// Sender as a comparable token: case, spaces and separators are noise
/// ("SNB-AlAhli", "snb alahli" and "SNBALAHLI" are one sender), but letters
/// are never dropped — a lookalike header must not collapse into a real one.
String _normalizeSender(String sender) {
  var s = sender.trim().toUpperCase();
  s = s.replaceAll('إ', 'ا').replaceAll('أ', 'ا').replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه').replaceAll('ى', 'ي');
  return s.replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
}

/// Body as a comparable token for fingerprinting: Arabic-Indic digits,
/// letter case, punctuation and whitespace runs are formatting, not a
/// different message. Words and numbers (the amount, the merchant) stay.
String _normalizeBody(String body) => normalizeDigits(body)
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{N}.]+', unicode: true), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Stable fingerprint of a message, so the same message is never added
/// twice. Two independent 32-bit FNV lanes over the normalized sender,
/// second and body — the old single 32-bit hash of the raw text both
/// collided sooner and missed re-deliveries that only changed formatting
/// (digit script, spacing, sender separators).
String smsRef(SmsMessage m) {
  final input =
      '${_normalizeSender(m.sender)}|${m.date.millisecondsSinceEpoch ~/ 1000}|${_normalizeBody(m.body)}';
  var a = 0x811c9dc5;
  var b = 0x811c9dc5 ^ 0x9e3779b9;
  for (final c in input.codeUnits) {
    a = ((a ^ c) * 0x01000193) & 0xffffffff; // FNV-1a
    b = ((b * 0x01000193) & 0xffffffff) ^ c; // FNV-1, different seed
  }
  return 's2${a.toRadixString(36)}x${b.toRadixString(36)}';
}

/// The pre-hardening fingerprint (raw sender/body, one 32-bit lane).
/// Kept only so fingerprints stored before the change still match.
String _legacySmsRef(SmsMessage m) {
  var h = 0x811c9dc5;
  for (final c in '${m.sender}|${m.date.millisecondsSinceEpoch ~/ 1000}|${m.body}'.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return 's${h.toRadixString(36)}';
}

/// Whether [m] was already seen, under either fingerprint generation.
/// Callers checking a stored seen-set should use this, not [smsRef] alone.
bool smsRefMatches(SmsMessage m, Set<String> seen) =>
    seen.contains(smsRef(m)) || seen.contains(_legacySmsRef(m));

const _currencyWords = <String, String>{
  'SAR': 'SAR', 'SR': 'SAR', 'ر.س': 'SAR', 'رس': 'SAR', 'ريال': 'SAR', 'ر.س.': 'SAR',
  'EGP': 'EGP', 'LE': 'EGP', 'جنيه': 'EGP', 'ج.م': 'EGP', 'جم': 'EGP',
  'AED': 'AED', 'درهم': 'AED',
  'KWD': 'KWD', 'QAR': 'QAR', 'BHD': 'BHD', 'OMR': 'OMR',
  'USD': 'USD', '\$': 'USD', 'دولار': 'USD',
  'EUR': 'EUR', '€': 'EUR', 'يورو': 'EUR',
};

final _cur = _currencyWords.keys.map(RegExp.escape).join('|');
const _num = r'(\d{1,3}(?:,\d{3})+(?:\.\d+)?|\d+(?:\.\d+)?)';
final _curThenNum = RegExp('($_cur)\\s*:?\\s*$_num', caseSensitive: false);
final _numThenCur = RegExp('$_num\\s*($_cur)(?![A-Za-z])', caseSensitive: false);
final _labelNum = RegExp('(?:مبلغ|بمبلغ|المبلغ|amount|amt)\\s*:?\\s*$_num', caseSensitive: false);

// Never touch one-time codes or log-in messages. Whole message rejected,
// so a code can reach neither storage, the confirmation list, nor the
// on-device model. Includes the "do not share" phrasing banks append to
// codes even when they never write the word OTP.
final _secret = RegExp(
    r'OTP|one[- ]time|verification|security code|auth(entication)? code|login code|access code|passcode|\bPIN\b|your code is|is your code|do not share|don.t share|never share|رمز التحقق|رمز التفعيل|رمز التأكيد|رمز الدخول|رمز مؤقت|رمز العملية|رمز الأمان|رمزك|كود التحقق|كود التفعيل|كود الدخول|كود الأمان|كودك|كلمة المرور|كلمة السر|الرمز السري|الرقم السري|لا تشارك|لا تفصح',
    caseSensitive: false);
// Money coming in, declined or reversed: not a spending. Also statements,
// due-date reminders and card-activation notices — they mention amounts
// and the word "payment" without anything having been spent.
final _notSpend = RegExp(
    r'إيداع|ايداع|حوالة واردة|استرداد|مسترد|تم استلام|استلمت|أضيف إلى حسابك|اضيف الى حسابك|تمت إضافة|كشف حساب|الحد الأدنى للسداد|تاريخ الاستحقاق|انتهاء البطاقة|تفعيل البطاقة|credited|deposit|received|refund|reversal|added to your|statement|minimum due|payment due|card expir|activate your card|points expir|مرفوضة|مرفوض|تم رفض|declined|failed|لم تتم|غير ناجحة|عكس العملية',
    caseSensitive: false);
// Marketing dressed as a transaction: offers, discounts and prizes mention
// amounts and "خصم" (which alone means a debit) but nothing was spent.
final _marketing = RegExp(
    r'عروض|عرض خاص|خصم يصل|خصم\s*%|%\s*خصم|احصل على|اشترك الآن|اشترك الان|لفترة محدودة|تطبق الشروط|اربح|جائزة|لإلغاء الاشتراك|الغاء الاشتراك|discount|% off|special offer|promo|subscribe now|limited time|terms apply|cashback up to|win a|unsubscribe',
    caseSensitive: false);
// A link in an inbox message is a phishing shape, not a bank alert shape.
// Only enforced on the automatic inbox path: text the user shares by hand
// has already passed their own eyes.
final _link = RegExp(r'https?://|www\.|bit\.ly|t\.me/', caseSensitive: false);
final _withdraw = RegExp(r'سحب|صراف|ATM|withdraw', caseSensitive: false);
final _transfer = RegExp(r'حوالة|تحويل|transfer|حواله', caseSensitive: false);
final _bill = RegExp(r'سداد|فاتورة|bill|SADAD', caseSensitive: false);
final _purchase = RegExp(
    r'شراء|مدى|mada|purchase|POS|نقاط البيع|apple ?pay|خصم|مدين|debit|spent|دفع|payment|بطاقة|card|اشتراك',
    caseSensitive: false);
final _balance = RegExp(r'(?:الرصيد|رصيدك|رصيد|المتاح|balance|bal\b|avl|avail)', caseSensitive: false);

/// Verified bank / wallet sender IDs, as normalized tokens (see
/// [_normalizeSender]). Matching is whole-token, never substring: the old
/// substring check accepted lookalikes such as "AlRajhiBankOffers" or
/// "FakeRajhi", and a personal number could text a bank-shaped message
/// that parsed as a spending. Roots also match with a BANK prefix/suffix
/// or a country suffix ("RiyadBank", "BankAlbilad", "QNBEG") — nothing
/// else. A bank not listed here is simply not auto-imported; the user can
/// still share its message by hand, where their own confirmation is the
/// gate. Numeric senders (personal numbers, unverifiable short codes)
/// never verify.
const _bankSenderRoots = <String>{
  // Saudi banks and wallets
  'ALRAJHI', 'RAJHI', 'SNB', 'ALAHLI', 'AHLI', 'SNBALAHLI', 'NCB', 'RIYAD', 'SABB', 'SAB',
  'ANB', 'ALINMA', 'INMA', 'ALBILAD', 'BILAD', 'ALJAZIRA', 'JAZIRA', 'BSF',
  'FRANSI', 'SAIB', 'GIB', 'D360', 'STCPAY', 'URPAY', 'BARQ', 'MADA',
  'TAMARA', 'TABBY',
  // Egypt
  'NBE', 'CIB', 'BANQUEMISR', 'MISRBANK', 'BANQUEDUCAIRE', 'AAIB', 'HDB',
  'EGBANK', 'ALEXBANK', 'FAISAL', 'FAWRY', 'VODAFONECASH', 'ORANGEMONEY',
  // Gulf and international banks operating in the region
  'QNB', 'HSBC', 'ENBD', 'EMIRATESNBD', 'ADCB', 'FAB', 'MASHREQ', 'KFH',
  'NBK', 'CBQ', 'QIB', 'DIB', 'CBD', 'RAKBANK', 'BURGAN', 'GBK', 'ABK',
  'WARBA', 'BOUBYAN', 'DOHA', 'ARAB', 'ISLAMIC',
  // Arabic sender IDs, normalized (ة→ه, إ/أ/آ→ا, ى→ي, no separators)
  'الراجحي', 'مصرفالراجحي', 'الاهلي', 'البنكالاهلي', 'الانماء', 'مصرفالانماء',
  'البلاد', 'بنكالبلاد', 'الرياض', 'بنكالرياض', 'الجزيره', 'بنكالجزيره',
  'سامبا', 'ساب', 'العربي', 'البنكالعربي', 'الفرنسي', 'بنكالفرنسي',
};

final _promoSender = RegExp(r'PROMO|OFFER|DEAL|SALE|MARKETING|عروض|تسويق');

/// Whether [sender] is a verified bank/wallet sender ID (see above).
bool isVerifiedBankSender(String sender) {
  final s = _normalizeSender(sender);
  if (s.isEmpty || _promoSender.hasMatch(s)) return false;
  if (_bankSenderRoots.contains(s)) return true;
  for (final root in _bankSenderRoots) {
    if (s == '${root}BANK' || s == 'BANK$root' || s == '${root}SA' || s == '${root}EG' || s == '${root}EGYPT') {
      return true;
    }
  }
  return false;
}

/// Gate for the automatic inbox path (including messages handed to the
/// on-device model): verified sender only, no codes, no marketing, no
/// links, and at least one digit. A bank-shaped text from anyone else —
/// personal number, lookalike header, unknown sender — never gets in,
/// however convincing its body looks.
bool looksLikeBank(SmsMessage m) =>
    isVerifiedBankSender(m.sender) &&
    !_secret.hasMatch(m.body) &&
    !_marketing.hasMatch(m.body) &&
    !_link.hasMatch(m.body) &&
    RegExp(r'\d').hasMatch(normalizeDigits(m.body));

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
    // A merchant name never needs a long digit run or a link: those are
    // card tails, references or codes, and must not ride into storage
    // inside the merchant field.
    s = s.replaceAll(RegExp(r'https?://\S+|www\.\S+', caseSensitive: false), ' ');
    s = s.replaceAll(RegExp(r'\d{4,}'), ' ').replaceAll(RegExp(r'\s+'), ' ');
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
///
/// Codes, money-in, statements and marketing are always rejected. With
/// [requireVerifiedSender] — the automatic inbox path, where nobody chose
/// this message — the sender must additionally be a verified bank/wallet
/// ID and the body must carry no link. Text the user shares by hand keeps
/// the default: their deliberate share plus the confirmation list are the
/// human gate, and it stays the fallback for banks not in the sender list.
BankTxn? parseBankSms(SmsMessage m, {bool requireVerifiedSender = false}) {
  if (_secret.hasMatch(m.body) || _notSpend.hasMatch(m.body) || _marketing.hasMatch(m.body)) return null;
  if (requireVerifiedSender && (!isVerifiedBankSender(m.sender) || _link.hasMatch(m.body))) return null;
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
  } else if (isVerifiedBankSender(m.sender)) {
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
/// This is the automatic inbox path: verified senders only, duplicates
/// within the batch itself dropped, and [seen] matched under both the
/// current and the legacy fingerprint so already-confirmed messages are
/// not suggested again after the fingerprint change.
List<BankTxn> findSpendings(Iterable<SmsMessage> messages, {Set<String> seen = const {}}) {
  final out = <BankTxn>[];
  final inBatch = <String>{};
  for (final m in messages) {
    if (smsRefMatches(m, seen)) continue;
    if (!inBatch.add(smsRef(m))) continue;
    final t = parseBankSms(m, requireVerifiedSender: true);
    if (t != null) out.add(t);
  }
  out.sort((a, b) => b.date.compareTo(a.date));
  return out;
}
