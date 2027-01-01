import 'bank_sms.dart' show normalizeDigits;

/// Arabic text in one plain spelling, so "أمّي" finds "امى".
String foldText(String s) => normalizeDigits(s)
    .toLowerCase()
    .replaceAll(RegExp('[\u064B-\u065F\u0670\u0640]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه');
