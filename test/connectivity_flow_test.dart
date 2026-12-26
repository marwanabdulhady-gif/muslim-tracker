import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/docs/expenses.dart';
import 'package:muslim_leader/logic/bank_sms.dart';
import 'package:muslim_leader/logic/connectivity_flow.dart';

BankTxn txn({double amount = 40, String merchant = 'Uber', DateTime? date}) =>
    BankTxn(
      amount: amount,
      currency: 'SAR',
      merchant: merchant,
      date: date ?? DateTime(2026, 12, 26, 13),
      kind: TxnKind.purchase,
      category: 'transport',
      ref: 's2test',
      sender: 'AlRajhiBank',
    );

Expense manual({double amount = 40, String note = 'Uber', String day = '2026-12-26'}) =>
    Expense(id: 'e1', day: day, amount: amount, note: note);

void main() {
  group('bankLinkState', () {
    test('revoked permission is its own state, not plain off', () {
      expect(bankLinkState(smsOn: true, permission: false),
          BankLinkState.needsPermission);
      expect(bankLinkState(smsOn: true, permission: true), BankLinkState.on);
      expect(bankLinkState(smsOn: false, permission: true), BankLinkState.off);
      expect(bankLinkState(smsOn: false, permission: false), BankLinkState.off);
      expect(bankLinkState(smsOn: true, permission: null),
          BankLinkState.unknown);
    });
  });

  group('AutoImportGate', () {
    final t0 = DateTime(2026, 12, 26, 9);

    test('ineligible check consumes no throttle: enabling reads at once', () {
      final gate = AutoImportGate();
      expect(gate.tryBegin(t0), isTrue);
      gate.abandoned(); // reading was off at launch
      // Person turns it on two minutes later and returns to the app.
      expect(gate.tryBegin(t0.add(const Duration(minutes: 2))), isTrue);
    });

    test('single-flight: launch and resume cannot stack two checks', () {
      final gate = AutoImportGate();
      expect(gate.tryBegin(t0), isTrue);
      expect(gate.tryBegin(t0), isFalse);
      gate.succeeded(t0);
      expect(gate.tryBegin(t0.add(const Duration(minutes: 29))), isFalse);
      expect(gate.tryBegin(t0.add(const Duration(minutes: 30))), isTrue);
    });

    test('failure backs off briefly and grows, success resets', () {
      final gate = AutoImportGate();
      expect(gate.tryBegin(t0), isTrue);
      gate.failed(t0);
      expect(gate.tryBegin(t0.add(const Duration(minutes: 4))), isFalse);
      expect(gate.tryBegin(t0.add(const Duration(minutes: 5))), isTrue);
      gate.failed(t0.add(const Duration(minutes: 5)));
      // Second failure waits 10 minutes, not the 30-minute success throttle.
      expect(gate.tryBegin(t0.add(const Duration(minutes: 14))), isFalse);
      expect(gate.tryBegin(t0.add(const Duration(minutes: 15))), isTrue);
      gate.succeeded(t0.add(const Duration(minutes: 15)));
      expect(gate.consecutiveFailures, 0);
    });
  });

  group('likelyAlreadyRecorded', () {
    test('manual entry same amount, day and merchant matches', () {
      expect(likelyAlreadyRecorded(txn(), [manual()]), isTrue);
      // Bank posting lag: next day still matches.
      expect(likelyAlreadyRecorded(txn(), [manual(day: '2026-12-25')]), isTrue);
      // Note with extra words still overlaps the merchant.
      expect(likelyAlreadyRecorded(txn(), [manual(note: 'Uber to work')]),
          isTrue);
    });

    test('different amount, merchant, or far day does not match', () {
      expect(likelyAlreadyRecorded(txn(), [manual(amount: 41)]), isFalse);
      expect(likelyAlreadyRecorded(txn(), [manual(note: 'Careem')]), isFalse);
      expect(likelyAlreadyRecorded(txn(), [manual(day: '2026-12-20')]),
          isFalse);
      expect(likelyAlreadyRecorded(txn(), [manual(note: '')]), isFalse);
      expect(likelyAlreadyRecorded(txn(merchant: ''), [manual()]), isFalse);
    });

    test('sms-sourced entries are fingerprint territory, not fuzzy', () {
      const smsEntry = Expense(
          id: 'e2', day: '2026-12-26', amount: 40, note: 'Uber',
          source: 'sms', ref: 'other');
      expect(likelyAlreadyRecorded(txn(), [smsEntry]), isFalse);
    });
  });
}
