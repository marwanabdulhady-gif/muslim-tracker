import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/docs/expenses.dart';

void main() {
  test('new manual expense starts at last used category', () {
    expect(lastUsedCategory(const []), 'food');
    const items = [
      Expense(id: '1', day: '2026-12-25', amount: 10, category: 'food'),
      Expense(id: '2', day: '2026-12-25', amount: 20, category: 'transport'),
    ];
    expect(lastUsedCategory(items), 'transport');
  });
}
