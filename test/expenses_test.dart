import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:muslim_leader/data/docs/expenses.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/bank_sms.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/money/money_widgets.dart';
import 'helpers/test_helper.dart';

SmsMessage sms(String sender, String body, [DateTime? at]) => SmsMessage(sender, body, at ?? DateTime(2026, 12, 20, 13, 5));

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    Supabase.initialize(url: 'https://example.supabase.co', anonKey: 'fake-anon-key', debug: false);
  });

  tearDownAll(() async {
    await Hive.close();
  });

  group('bank messages', () {
    test('Arabic mada purchase: amount, merchant, food', () {
      final t = parseBankSms(sms('AlRajhiBank', 'شراء عبر نقاط البيع\nبطاقة: مدى *1234\nمبلغ: SAR 45.50\nلدى: HUNGERSTATION\nفي: 20/12/26 13:05\nالرصيد: 2,310.75 SAR'))!;
      expect(t.amount, 45.5);
      expect(t.currency, 'SAR');
      expect(t.merchant, 'HUNGERSTATION');
      expect(t.kind, TxnKind.purchase);
      expect(t.category, 'food');
    });

    test('number before currency, Arabic digits, balance is not the amount', () {
      final t = parseBankSms(sms('SNB-AlAhli', 'شراء إنترنت بمبلغ ١٢٠٫٠٠ ريال لدى أمازون رصيدك المتاح ٥٬٠٠٠ ريال'))!;
      expect(t.amount, 120);
      expect(t.category, 'shopping');
    });

    test('English card purchase with comma thousands', () {
      final t = parseBankSms(sms('RiyadBank', 'Purchase of SAR 1,250.00 at IKEA JEDDAH on 20/12 with card **9876. Avl bal SAR 3,400.10'))!;
      expect(t.amount, 1250);
      expect(t.merchant, 'IKEA JEDDAH');
      expect(t.category, 'shopping');
    });

    test('ATM withdrawal and bill payment', () {
      expect(parseBankSms(sms('Alinma', 'سحب نقدي من صراف\nمبلغ: 500 SAR'))!.kind, TxnKind.withdrawal);
      final b = parseBankSms(sms('Alinma', 'سداد فاتورة\nالمفوتر: STC\nمبلغ: 230.00 ر.س'))!;
      expect(b.kind, TxnKind.bill);
      expect(b.amount, 230);
      expect(b.category, 'bills');
    });

    test('Egyptian pounds', () {
      final t = parseBankSms(sms('CIB', 'Your card ending 4567 was charged EGP 350.00 at CARREFOUR MAADI'))!;
      expect(t.currency, 'EGP');
      expect(t.category, 'groceries');
    });

    test('codes, deposits, refunds and chats are never read as spending', () {
      expect(parseBankSms(sms('AlRajhiBank', 'رمز التحقق: 482913 لعملية شراء بمبلغ 45 SAR. لا تشاركه مع أحد')), isNull);
      expect(parseBankSms(sms('AlRajhiBank', 'Your OTP for purchase of SAR 99 is 1234')), isNull);
      expect(parseBankSms(sms('SNB-AlAhli', 'إيداع راتب\nمبلغ: 12,000 SAR')), isNull);
      expect(parseBankSms(sms('SNB-AlAhli', 'حوالة واردة بمبلغ 300 ريال')), isNull);
      expect(parseBankSms(sms('RiyadBank', 'Refund of SAR 45 from NOON')), isNull);
      expect(parseBankSms(sms('RiyadBank', 'عملية شراء مرفوضة بمبلغ 80 SAR')), isNull);
      expect(parseBankSms(sms('+966500000000', 'هات معاك 2 ريال عيش وانت جاي')), isNull);
    });

    test('same message is found once, newest first, seen ones skipped', () {
      final a = sms('AlRajhiBank', 'شراء\nمبلغ: SAR 10\nلدى: Starbucks', DateTime(2026, 12, 19));
      final b = sms('AlRajhiBank', 'شراء\nمبلغ: SAR 30\nلدى: Danube', DateTime(2026, 12, 20));
      expect(smsRef(a), smsRef(sms('AlRajhiBank', 'شراء\nمبلغ: SAR 10\nلدى: Starbucks', DateTime(2026, 12, 19))));
      final found = findSpendings([a, b]);
      expect(found.map((t) => t.amount), [30, 10]);
      expect(findSpendings([a, b], seen: {smsRef(b)}).single.amount, 10);
      expect(looksLikeBank(sms('+9665', 'Your OTP is 1234')), isFalse);
    });
  });

  test('money shows clean numbers; amounts typed in Arabic digits work', () {
    expect(money(12), '12');
    expect(money(12.5), '12.5');
    expect(money(12.05), '12.05');
    expect(money(1250), '1,250');
    expect(parseAmount('١٢٫٥'), 12.5);
    expect(parseAmount('0'), isNull);
    expect(parseAmount('abc'), isNull);
  });

  test('expenses doc: totals by day, month and category', () {
    const doc = ExpensesDoc(items: [
      Expense(id: '1', day: '2026-12-20', amount: 30, category: 'food'),
      Expense(id: '2', day: '2026-12-20', amount: 20, category: 'charity'),
      Expense(id: '3', day: '2026-12-21', amount: 50, category: 'food'),
      Expense(id: '4', day: '2026-11-30', amount: 99, category: 'bills'),
    ]);
    expect(doc.totalOn('2026-12-20'), 50);
    expect(doc.monthTotal(DateTime(2026, 12, 5)), 100);
    final cats = doc.byCategory(['2026-12-20', '2026-12-21']);
    expect(cats.first.key, 'food');
    expect(cats.first.value, 80);
  });

  Widget host(Widget child) => ProviderScope(
        overrides: [userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(UserRole.adultMale))],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
          localizationsDelegates: const [AppLocalizations.delegate],
          supportedLocales: const [Locale('en')],
          home: Scaffold(body: child),
        ),
      );

  testWidgets('add spending by hand, then confirm bank messages', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(const SingleChildScrollView(child: ExpensePanel())));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Nothing spent yet today.'), findsOneWidget);

    await tester.tap(find.text('Add spending'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Write a number above 0'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('expense-amount')), '25');
    await tester.enterText(find.byKey(const ValueKey('expense-note')), 'Lunch');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Lunch'), findsOneWidget);
    expect(find.text('25 SAR'), findsWidgets);

    // bank list (messages handed in directly; no inbox in tests)
    final today = DateTime.now();
    await tester.pumpWidget(host(BankImportList(messages: [
      sms('AlRajhiBank', 'شراء\nمبلغ: SAR 40\nلدى: Uber', today),
      sms('AlRajhiBank', 'شراء\nمبلغ: SAR 15\nلدى: Starbucks', today),
      sms('AlRajhiBank', 'رمز التحقق 1234'),
    ])));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('40 SAR · Uber'), findsOneWidget);
    expect(find.textContaining('Transport'), findsOneWidget);
    expect(find.text('Add 2'), findsOneWidget);
    await tester.tap(find.textContaining('15 SAR · Starbucks')); // untick
    await tester.pump();
    await tester.tap(find.text('Add 1'));
    await tester.pump(const Duration(milliseconds: 300));

    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
    final doc = container.read(expensesProvider);
    final todayItems = doc.on(dayKey(today));
    expect(todayItems.map((e) => e.amount), containsAll([25.0, 40.0]));
    expect(todayItems.where((e) => e.source == 'sms').single.category, 'transport');
    expect(doc.smsSeen.length, 2); // added + skipped, never offered again

    await tester.pumpWidget(host(BankImportList(key: UniqueKey(), messages: [
      sms('AlRajhiBank', 'شراء\nمبلغ: SAR 40\nلدى: Uber', today),
      sms('AlRajhiBank', 'شراء\nمبلغ: SAR 15\nلدى: Starbucks', today),
    ])));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Nothing new from your bank since last time.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });


  testWidgets('automatic bank reading on launch asks only to confirm', (tester) async {
    AutoBankImportHost.resetThrottleForTest();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(const SizedBox()));
    await tester.pump(const Duration(milliseconds: 300));
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
    container.read(expensesProvider.notifier).setSms(true, since: DateTime(2026, 12, 1));
    final today = DateTime.now();
    await tester.pumpWidget(host(AutoBankImportHost(
      hasPermission: () async => true,
      readMessages: (_) async => [
        sms('AlRajhiBank', 'شراء\nمبلغ: SAR 33\nلدى: Panda', today),
      ],
      child: const SizedBox(),
    )));
    await tester.pump(const Duration(milliseconds: 800));
    // It read by itself and surfaced the confirm sheet — no manual share.
    expect(find.textContaining('33 SAR · Panda'), findsOneWidget);
    expect(find.text('Add 1'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });


  testWidgets('import does not pre-tick what was already recorded by hand', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final today = DateTime.now();
    await tester.pumpWidget(host(const SizedBox()));
    await tester.pump(const Duration(milliseconds: 300));
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
    // Typed in by hand at noon; the bank text arrives at night.
    container.read(expensesProvider.notifier).add(dayKey(today), 40, category: 'transport', note: 'Uber');
    await tester.pumpWidget(host(BankImportList(messages: [
      sms('AlRajhiBank', 'شراء\nمبلغ: SAR 40\nلدى: Uber', today),
      sms('AlRajhiBank', 'شراء\nمبلغ: SAR 15\nلدى: Starbucks', today),
    ])));
    await tester.pump(const Duration(milliseconds: 500));
    // Both shown and explained, but only the new one pre-ticked: no
    // duplicate by default, one tap re-includes the Uber row.
    expect(find.textContaining('looks already recorded by you'), findsOneWidget);
    expect(find.text('Add 1'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });


  testWidgets('later snoozes the automatic prompt, total and select-all work', (tester) async {
    AutoBankImportHost.resetThrottleForTest();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final today = DateTime.now();
    await tester.pumpWidget(host(BankImportList(messages: [
      sms('AlRajhiBank', 'شراء\nمبلغ: SAR 41\nلدى: Careem', today),
      sms('AlRajhiBank', 'شراء\nمبلغ: SAR 14\nلدى: Dose', today),
    ])));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Total 55 SAR'), findsOneWidget);
    await tester.tap(find.text('Clear'));
    await tester.pump();
    expect(find.text('Add 0'), findsOneWidget);
    await tester.tap(find.text('Select all'));
    await tester.pump();
    expect(find.text('Add 2'), findsOneWidget);
    await tester.tap(find.text('Later'));
    await tester.pump(const Duration(milliseconds: 300));
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
    final doc = container.read(expensesProvider);
    expect(DateTime.parse(doc.smsSnoozeUntil).isAfter(DateTime.now()), isTrue);
    expect(doc.items.where((e) => e.note == 'Careem' || e.note == 'Dose'), isEmpty); // nothing saved

    // Snoozed: the automatic host stays quiet even with new messages.
    container.read(expensesProvider.notifier).setSms(true, since: DateTime(2026, 12, 1));
    await tester.pumpWidget(host(AutoBankImportHost(
      hasPermission: () async => true,
      readMessages: (_) async => [sms('AlRajhiBank', 'شراء\nمبلغ: SAR 99\nلدى: Panda', today)],
      child: const SizedBox(),
    )));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.textContaining('99 SAR'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('week view shows where the money went', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    await tester.pumpWidget(host(Consumer(builder: (c, ref, _) {
      return Column(children: [
        TextButton(
          onPressed: () => ref.read(expensesProvider.notifier).add(dayKey(now), 10, category: 'charity'),
          child: const Text('add'),
        ),
        SpendingSummary(days: [now]),
      ]);
    })));
    await tester.pump();
    await tester.tap(find.text('add'));
    await tester.pump();
    expect(find.textContaining('Where the money went'), findsOneWidget);
    expect(find.textContaining('Charity:'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
