import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/bank_sms.dart';

SmsMessage sms(String sender, String body, [DateTime? at]) =>
    SmsMessage(sender, body, at ?? DateTime(2026, 12, 20, 13, 5));

const purchase = 'شراء عبر نقاط البيع\nمبلغ: SAR 45.50\nلدى: HUNGERSTATION';

void main() {
  group('verified sender IDs', () {
    test('real bank headers verify, in their written variants', () {
      for (final s in [
        'AlRajhiBank', 'Al Rajhi', 'rajhi', 'SNB', 'SNB-AlAhli', 'AlAhli',
        'RiyadBank', 'ANB', 'Alinma', 'BankAlbilad', 'AlJazira', 'BSF',
        'STC Pay', 'urpay', 'CIB', 'NBE', 'QNBEG', 'BanqueMisr', 'مصرف الراجحي',
        'البنك الأهلي',
      ]) {
        expect(isVerifiedBankSender(s), isTrue, reason: s);
      }
    });

    test('personal numbers, short codes and lookalikes never verify', () {
      for (final s in [
        '+966500000000', '0500000000', '8000', '', 'AlRajhiBankOffers',
        'FakeRajhi', 'RajhiPromo', 'MyBank', 'Bank', 'STC', 'AlRajhi1',
        'SNB-AlAhli-Offers', 'عروض الراجحي',
      ]) {
        expect(isVerifiedBankSender(s), isFalse, reason: s);
      }
    });
  });

  group('automatic inbox path (findSpendings / looksLikeBank)', () {
    test('bank-shaped text from a personal number is ignored', () {
      final forged = sms('+966500000000', purchase);
      expect(findSpendings([forged]), isEmpty);
      expect(looksLikeBank(forged), isFalse);
      expect(parseBankSms(forged, requireVerifiedSender: true), isNull);
    });

    test('lookalike sender is ignored even with a perfect body', () {
      expect(findSpendings([sms('AlRajhiBankOffers', purchase)]), isEmpty);
      expect(looksLikeBank(sms('FakeRajhi', purchase)), isFalse);
    });

    test('verified sender still parses; unknown format reaches the model gate', () {
      expect(findSpendings([sms('AlRajhiBank', purchase)]).single.amount, 45.5);
      // No currency word / known pattern, but a verified bank wrote it:
      // looksLikeBank lets the on-device model try, findSpendings does not guess.
      final odd = sms('AlRajhiBank', 'تم خصم 75.50 من حسابك لصالح مطعم الريف');
      expect(looksLikeBank(odd), isTrue);
    });

    test('link-bearing inbox messages are rejected as phishing-shaped', () {
      final phish = sms('AlRajhiBank', 'شراء بمبلغ SAR 45 لدى متجر. أكّد من هنا https://evil.example/x');
      expect(findSpendings([phish]), isEmpty);
      expect(looksLikeBank(phish), isFalse);
    });
  });

  group('one-time codes', () {
    test('code phrasings without the word OTP are still rejected', () {
      for (final body in [
        'رمز التأكيد 482913 لعملية شراء بمبلغ 45 SAR',
        'كود الدخول: 1234. شراء بمبلغ SAR 45',
        'Your security code is 1234 for a purchase of SAR 45',
        '1234 is your code. Purchase SAR 45 at STORE',
        'Use PIN 1234 to confirm purchase of SAR 45',
        'لا تشارك هذا الرقم مع أحد: 482913 — شراء SAR 45',
        'Do not share: 482913. Purchase of SAR 45',
      ]) {
        expect(parseBankSms(sms('AlRajhiBank', body)), isNull, reason: body);
        expect(looksLikeBank(sms('AlRajhiBank', body)), isFalse, reason: body);
      }
    });

    test('merchant field never carries a long digit run or a link', () {
      final t = parseBankSms(sms('AlRajhiBank',
          'شراء\nمبلغ: SAR 45\nلدى: STORE 482913 https://evil.example'))!;
      expect(t.merchant, 'STORE');
    });
  });

  group('marketing and non-spending', () {
    test('offers mentioning amounts and خصم are not spendings', () {
      for (final body in [
        'عروض الراجحي: خصم يصل إلى 50% عند الشراء بمبلغ SAR 100 لدى المتاجر',
        'احصل على كاش باك عند شراء بمبلغ SAR 200. تطبق الشروط',
        'Special offer: 20% off purchases of SAR 100. Subscribe now',
        'اربح جائزة عند دفع فاتورة بمبلغ SAR 50',
      ]) {
        expect(parseBankSms(sms('AlRajhiBank', body)), isNull, reason: body);
        expect(findSpendings([sms('AlRajhiBank', body)]), isEmpty, reason: body);
      }
    });

    test('statements, due reminders and money-in are not spendings', () {
      for (final body in [
        'كشف حساب بطاقتك: مبلغ الشراء SAR 1,250',
        'الحد الأدنى للسداد SAR 100. تاريخ الاستحقاق 01/01',
        'Minimum due SAR 100. Payment due 01/01',
        'تم استلام حوالة بمبلغ SAR 300',
        'تمت إضافة راتب بمبلغ SAR 12,000 إلى حسابك',
      ]) {
        expect(parseBankSms(sms('SNB-AlAhli', body)), isNull, reason: body);
      }
    });

    test('a real debit with خصم still parses', () {
      final t = parseBankSms(sms('AlRajhiBank', 'خصم مبلغ SAR 45 لدى Starbucks'))!;
      expect(t.amount, 45);
    });
  });

  group('fingerprint dedupe', () {
    test('formatting-only variants share one fingerprint', () {
      final a = sms('AlRajhiBank', 'شراء\nمبلغ: SAR 45.50\nلدى: Starbucks');
      final b = sms('al-rajhi bank', 'شراء  مبلغ: SAR ٤٥.٥٠  لدى: STARBUCKS');
      expect(smsRef(a), smsRef(b));
      expect(findSpendings([a, b]).length, 1);
    });

    test('two real purchases minutes apart stay two', () {
      final a = sms('AlRajhiBank', purchase, DateTime(2026, 12, 20, 13, 5));
      final b = sms('AlRajhiBank', purchase, DateTime(2026, 12, 20, 13, 9));
      expect(smsRef(a), isNot(smsRef(b)));
      expect(findSpendings([a, b]).length, 2);
    });

    test('exact re-delivery in one batch is suggested once', () {
      final a = sms('AlRajhiBank', purchase);
      expect(findSpendings([a, a, a]).length, 1);
    });

    test('fingerprints stored before the change still match as seen', () {
      // Legacy algorithm, reproduced here so the stored format is pinned:
      // raw sender|second|body, single FNV-1a lane, "s" prefix.
      final m = sms('AlRajhiBank', purchase);
      var h = 0x811c9dc5;
      for (final c in '${m.sender}|${m.date.millisecondsSinceEpoch ~/ 1000}|${m.body}'.codeUnits) {
        h ^= c;
        h = (h * 0x01000193) & 0xffffffff;
      }
      final legacy = 's${h.toRadixString(36)}';
      expect(smsRefMatches(m, {legacy}), isTrue);
      expect(findSpendings([m], seen: {legacy}), isEmpty);
      expect(smsRefMatches(m, {smsRef(m)}), isTrue);
      expect(smsRefMatches(m, {'s-unrelated'}), isFalse);
    });
  });

  group('hand-shared text keeps working', () {
    test('no sender (deliberate share) still parses, codes still rejected', () {
      expect(parseBankSms(sms('', purchase))!.amount, 45.5);
      expect(parseBankSms(sms('', 'رمز التحقق 1234 شراء SAR 45')), isNull);
      expect(parseBankSms(sms('', 'عروض: خصم يصل إلى 50% شراء SAR 100')), isNull);
    });
  });
}
