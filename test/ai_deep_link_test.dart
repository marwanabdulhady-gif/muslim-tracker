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

    test('add-task proposal parses, round-trips, and rejects empty title', () {
      final d = AssistantDeepLink.parseTask(
          Uri.parse('muslimtracker://add-task?title=%D8%A7%D8%B3%D9%82%D9%8A%20%D8%A7%D9%84%D8%B2%D8%B1%D8%B9&note=before%20Maghrib'));
      expect(d, isNotNull);
      expect(d!.requiresConfirmation, isTrue);
      expect(d.displayText, contains('before Maghrib'));
      final back = AssistantDeepLink.parseTask(AssistantDeepLink.buildTaskLink(d));
      expect(back!.title, d.title);
      expect(AssistantDeepLink.parseTask(Uri.parse('muslimtracker://add-task')), isNull);
      expect(AssistantDeepLink.parseTask(Uri.parse('muslimtracker://add-expense?amount=5')), isNull);
    });

    test('rejects non-finite amounts and impossible calendar days', () {
      // double.tryParse accepts NaN/Infinity; NaN comparisons are all false,
      // so a NaN draft would poison expense totals if confirmed.
      for (final a in ['NaN', 'Infinity', '-Infinity']) {
        expect(
            AssistantDeepLink.parse(
                Uri.parse('muslimtracker://add-expense?amount=$a')),
            isNull,
            reason: a);
      }
      // A regex-shaped day that does not exist breaks month grouping/sorting.
      for (final d in ['2026-02-30', '2026-13-01', '2026-00-10', '2023-02-29']) {
        expect(
            AssistantDeepLink.parse(
                Uri.parse('muslimtracker://add-expense?amount=10&day=$d')),
            isNull,
            reason: d);
      }
      final leap = AssistantDeepLink.parse(
          Uri.parse('muslimtracker://add-expense?amount=10&day=2024-02-29'));
      expect(leap!.day, '2024-02-29');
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
