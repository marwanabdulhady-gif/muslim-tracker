import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/ai_deep_link.dart';

void main() {
  group('AssistantDeepLink.parse', () {
    test('parses a full add-expense proposal', () {
      final d = AssistantDeepLink.parse(Uri.parse(
          'muslimtracker://add-expense?amount=45.5&category=food&note=%D8%BA%D8%AF%D8%A7%D8%A1&day=2026-12-25&currency=SAR'));
      expect(d, isNotNull);
      expect(d!.amount, 45.5);
      expect(d.category, 'food');
      expect(d.note, 'غداء');
      expect(d.day, '2026-12-25');
      expect(d.currency, 'SAR');
      expect(d.requiresConfirmation, isTrue);
    });

    test('rejects wrong scheme, action and bad amounts', () {
      expect(AssistantDeepLink.parse(Uri.parse('https://add-expense?amount=5')), isNull);
      expect(AssistantDeepLink.parse(Uri.parse('muslimtracker://delete-all?amount=5')), isNull);
      expect(AssistantDeepLink.parse(Uri.parse('muslimtracker://add-expense?amount=0')), isNull);
      expect(AssistantDeepLink.parse(Uri.parse('muslimtracker://add-expense?amount=-3')), isNull);
      expect(AssistantDeepLink.parse(Uri.parse('muslimtracker://add-expense')), isNull);
    });

    test('unknown category falls back, bad day/currency reject', () {
      final d = AssistantDeepLink.parse(
          Uri.parse('muslimtracker://add-expense?amount=10&category=nope'));
      expect(d!.category, 'other');
      expect(
          AssistantDeepLink.parse(
              Uri.parse('muslimtracker://add-expense?amount=10&day=tomorrow')),
          isNull);
      expect(
          AssistantDeepLink.parse(
              Uri.parse('muslimtracker://add-expense?amount=10&currency=XXX')),
          isNull);
    });

    test('draft becomes an assistant-sourced expense for today', () {
      const d = AssistantExpenseDraft(amount: 20, category: 'transport');
      final e = d.toExpense(id: 'x1', today: '2026-12-25');
      expect(e.day, '2026-12-25');
      expect(e.source, 'assistant');
      expect(e.amount, 20);
    });

    test('build/parse round-trips', () {
      const d = AssistantExpenseDraft(
          amount: 99, category: 'bills', note: 'كهرباء', currency: 'EGP');
      final back = AssistantDeepLink.parse(AssistantDeepLink.buildExpenseLink(d));
      expect(back!.amount, 99);
      expect(back.category, 'bills');
      expect(back.note, 'كهرباء');
      expect(back.currency, 'EGP');
    });
  });
}
