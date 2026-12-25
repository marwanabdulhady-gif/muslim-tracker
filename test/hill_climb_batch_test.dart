import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'helpers/test_helper.dart';
import 'package:muslim_leader/data/docs/expenses.dart';
import 'package:muslim_leader/logic/ai_deep_link.dart';
import 'package:muslim_leader/logic/bank_sms.dart';
import 'package:muslim_leader/logic/coach_quick_actions.dart';
import 'package:muslim_leader/logic/data_export.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await openTestBoxes();
  });
  tearDownAll(() async => Hive.close());

  group('merchant learning', () {
    test('branch numbers and punctuation do not split a merchant', () {
      expect(normalizeMerchantKey('PANDA 1234'), normalizeMerchantKey('Panda #88'));
      expect(normalizeMerchantKey('بنده ٥'), normalizeMerchantKey('بنده'));
      expect(normalizeMerchantKey('1234'), isEmpty);
    });

    test('learned category outranks the keyword guess', () {
      final learned = {normalizeMerchantKey('Panda'): 'charity'};
      expect(learnedCategoryFor('PANDA 42', learned), 'charity');
      expect(guessCategory('panda'), 'groceries');
      expect(learnedCategoryFor('Unknown Shop', learned), isNull);
    });

    test('doc round-trips learned merchants', () {
      final n = ExpensesNotifier();
      final doc = ExpensesDoc(merchantCats: {'panda': 'groceries'});
      final back = n.decode(n.encode(doc));
      expect(back.merchantCats, {'panda': 'groceries'});
    });
  });

  group('bank-message link (iOS Shortcuts channel)', () {
    test('round-trips text and sender', () {
      final link = AssistantDeepLink.buildBankMessageLink(
        'شراء بمبلغ 45 ر.س لدى بنده',
        sender: 'AlRajhi',
      );
      final parsed = AssistantDeepLink.parseBankMessage(link);
      expect(parsed, contains('AlRajhi'));
      expect(parsed, contains('بنده'));
    });

    test('rejects other links and empty text', () {
      expect(
        AssistantDeepLink.parseBankMessage(
            Uri.parse('muslimtracker://add-expense?amount=5')),
        isNull,
      );
      expect(
        AssistantDeepLink.parseBankMessage(
            Uri.parse('muslimtracker://bank-message?text=')),
        isNull,
      );
      expect(
        AssistantDeepLink.parseBankMessage(
            Uri.parse('https://example.com/bank-message?text=x')),
        isNull,
      );
    });
  });

  group('selective export', () {
    final at = DateTime(2026, 12, 25, 21, 0);
    Map<String, dynamic> build(ExportScope scope) => DataExport.build(
          dailyEntries: [
            {'id': '2026-12-25', 'waterIntake': 3},
            {'id': '2026-12-24', 'waterIntake': 5},
          ],
          settings: {'locale': 'ar'},
          userDocs: {
            'expenses': {'items': []},
            'heart': {'mood': 'calm'},
          },
          gamification: {'total_xp': 1},
          exportedAt: at,
          scope: scope,
          todayId: '2026-12-25',
        );

    test('money only carries no days, settings or heart', () {
      final out = build(ExportScope.moneyOnly);
      expect(out['dailyEntries'], isEmpty);
      expect(out.containsKey('settings'), isFalse);
      expect(out.containsKey('gamification'), isFalse);
      expect((out['userDocs'] as Map).keys, ['expenses']);
      expect(out['scope'], 'moneyOnly');
    });

    test('today only carries one day and nothing else', () {
      final out = build(ExportScope.todayOnly);
      final entries = out['dailyEntries'] as List;
      expect(entries.length, 1);
      expect((entries.first as Map)['id'], '2026-12-25');
      expect(out['userDocs'], isEmpty);
    });

    test('all still carries everything', () {
      final out = build(ExportScope.all);
      expect((out['dailyEntries'] as List).length, 2);
      expect(out.containsKey('settings'), isTrue);
      expect(out.containsKey('gamification'), isTrue);
    });
  });

  group('coach quick actions order', () {
    test('every hour offers all five actions, nothing hidden', () {
      for (var h = 0; h < 24; h++) {
        expect(coachActionsForHour(h).toSet(), CoachQuickAction.values.toSet(),
            reason: 'hour $h');
      }
    });

    test('morning leads with log, night leads with urge', () {
      expect(coachActionsForHour(7).first, CoachQuickAction.log);
      expect(coachActionsForHour(23).first, CoachQuickAction.urge);
      expect(coachActionsForHour(20).first, CoachQuickAction.chat);
    });
  });
}
