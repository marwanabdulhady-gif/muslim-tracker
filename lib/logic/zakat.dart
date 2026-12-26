import 'bank_sms.dart' show normalizeDigits;

const goldNisabGrams = 85.0, silverNisabGrams = 595.0;

/// A number as people type it, in either set of digits. Empty is zero, and
/// null means it can't be read, so a typo is never counted as nothing.
double? typedAmount(String text) {
  final t = normalizeDigits(text).replaceAll(RegExp(r'[,\s]'), '');
  if (t.isEmpty) return 0;
  final v = double.tryParse(t);
  return v == null || !v.isFinite || v < 0 ? null : v;
}

typedef ZakatResult = ({double nisab, double due});

/// 2.5% of what is owned after debts, once it reaches the nisab. Null until
/// there is a gram price to work the nisab out from.
ZakatResult? zakatOn({required double owned, required double debts, required double gramPrice, required bool gold}) {
  if (gramPrice <= 0) return null;
  final nisab = gramPrice * (gold ? goldNisabGrams : silverNisabGrams), wealth = owned - debts;
  return (nisab: nisab, due: wealth >= nisab ? wealth * 0.025 : 0);
}
