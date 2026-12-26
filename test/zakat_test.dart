import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/zakat.dart';

void main() {
  test('nisab is 85g gold or 595g silver at the entered gram price', () {
    expect(Zakat.nisabValue(gramPrice: 300, gold: true), 25500);
    expect(Zakat.nisabValue(gramPrice: 4, gold: false), 2380);
  });

  test('zakatable wealth sums assets and subtracts debts, floored at zero', () {
    expect(
      Zakat.zakatable(cash: 10000, goldValue: 5000, tradeGoods: 2000, debts: 3000),
      14000,
    );
    expect(Zakat.zakatable(cash: 100, debts: 500), 0);
  });

  test('due is 2.5% at or above nisab, zero below it', () {
    expect(Zakat.due(wealth: 40000, nisab: 25500), 1000);
    expect(Zakat.due(wealth: 25500, nisab: 25500), 637.5);
    expect(Zakat.due(wealth: 20000, nisab: 25500), 0);
  });

  test('no gram price yet means not computed, never a guessed number', () {
    expect(Zakat.due(wealth: 100000, nisab: 0), 0);
  });
}
