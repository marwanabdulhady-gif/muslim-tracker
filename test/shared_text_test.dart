import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/docs/expenses.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/widgets/share/share_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';
import 'package:muslim_leader/logic/shared_text.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await openTestBoxes();
    try {
      Supabase.initialize(url: 'https://example.supabase.co', anonKey: 'fake-anon-key', debug: false);
    } catch (_) {}
  });

  group('classifySharedText', () {
    test('bank message shared from SMS/WhatsApp becomes a transaction', () {
      final s = classifySharedText(
        'شراء عبر نقاط البيع\nمبلغ: SAR 45.50\nلدى: HUNGERSTATION',
      );
      expect(s.kind, SharedKind.bankTransaction);
      expect(s.transaction!.amount, 45.5);
    });

    test('one-time codes are stripped before anything is stored', () {
      final s = classifySharedText('OTP: 123456\nAmount: SAR 100.00\nMerchant: etecgov');
      expect(s.safeText, isNot(contains('123456')));
      expect(stripOneTimeCodes('رمز التحقق: 9876\nمرحبا'), 'مرحبا');
    });

    test('bare link is a link, long text with a link is a note', () {
      expect(classifySharedText('https://example.com/a').kind, SharedKind.link);
      expect(
        classifySharedText('اقرأ المقال ده عن الصيام المتقطع وفوايده الصحية الكتيرة https://example.com/a').kind,
        SharedKind.note,
      );
    });

    test('plain shared message is a note', () {
      final s = classifySharedText('متنساش تجيب لبن وانت جاي');
      expect(s.kind, SharedKind.note);
      expect(s.safeText, 'متنساش تجيب لبن وانت جاي');
    });
  });

  group('ShareConfirmSheet', () {
    Future<ProviderContainer> pump(WidgetTester tester, String raw) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(body: ShareConfirmSheet(shared: classifySharedText(raw))),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('bank share records an expense only after confirm', (tester) async {
      final c = await pump(tester, 'شراء عبر نقاط البيع\nمبلغ: SAR 45.50\nلدى: HUNGERSTATION');
      expect(find.text('سجّل المصروف ده'), findsOneWidget);
      expect(c.read(expensesProvider).items, isEmpty);
      await tester.tap(find.text('سجّل المصروف ده'));
      await tester.pumpAndSettle();
      final items = c.read(expensesProvider).items;
      expect(items, hasLength(1));
      expect(items.single.amount, 45.5);
      expect(items.single.source, 'share');
    });

    testWidgets('note share becomes a task for today', (tester) async {
      final c = await pump(tester, 'متنساش تجيب لبن وانت جاي');
      await tester.tap(find.text('ضيفها لمهام النهاردة'));
      await tester.pumpAndSettle();
      expect(c.read(dailyEntryProvider).roleSpecificTasks.keys,
          contains('متنساش تجيب لبن وانت جاي'));
    });
  });
}
