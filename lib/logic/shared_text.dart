import 'bank_sms.dart';

/// What a piece of text shared into the app (from WhatsApp, SMS, a browser…)
/// most likely is, so the share sheet can offer one obvious action instead
/// of a form. Pure logic: the platform share plumbing (Android intent
/// filters / iOS Share Extension) feeds text in here.
enum SharedKind { bankTransaction, link, note }

class SharedText {
  final SharedKind kind;

  /// The text with one-time codes removed — a shared bank message must never
  /// carry its OTP into storage, logs or the coach.
  final String safeText;
  final BankTxn? transaction;
  final Uri? link;

  const SharedText(this.kind, this.safeText, {this.transaction, this.link});
}

final _otpLine = RegExp(
  r'(otp|one[- ]time|verification code|رمز التحقق|كود التحقق)',
  caseSensitive: false,
);
final _url = RegExp(r'https?://[^\s]+');

/// Removes lines that look like one-time-code deliveries.
String stripOneTimeCodes(String text) => text
    .split('\n')
    .where((line) => !_otpLine.hasMatch(line))
    .join('\n')
    .trim();

SharedText classifySharedText(String raw, {String sender = ''}) {
  final safe = stripOneTimeCodes(raw);
  final txn = parseBankSms(SmsMessage(sender, safe, DateTime.now()));
  if (txn != null) {
    return SharedText(SharedKind.bankTransaction, safe, transaction: txn);
  }
  final match = _url.firstMatch(safe);
  if (match != null && safe.replaceAll(match.group(0)!, '').trim().length < 40) {
    return SharedText(SharedKind.link, safe, link: Uri.tryParse(match.group(0)!));
  }
  return SharedText(SharedKind.note, safe);
}
