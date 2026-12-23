import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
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
import 'package:muslim_leader/services/shared_text.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/money/shared_message.dart';
import 'helpers/test_helper.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = true;
    await initializeDateFormatting();
    await openTestBoxes();
    Supabase.initialize(url: 'https://example.supabase.co', anonKey: 'fake-anon-key', debug: false);
  });

  tearDownAll(() async {
    await Hive.close();
  });

  final now = DateTime(2026, 12, 23, 18);

  group('reading a shared message', () {
    test('a purchase gives the amount, the shop and the day it happened', () {
      final r = readSharedMessage('شراء عبر نقاط البيع\nمبلغ: SAR 45.50\nلدى: HUNGERSTATION\nفي: 20/12/26 13:05', now);
      expect(r.kind, SharedKind.spending);
      expect(r.txn!.amount, 45.5);
      expect(r.txn!.merchant, 'HUNGERSTATION');
      expect(dayKey(r.txn!.date), '2026-12-20');
    });

    test('an amount without a currency is enough', () {
      expect(readSharedMessage('شراء\nمبلغ: 45.50\nلدى: Danube', now).txn!.amount, 45.5);
    });

    test('in a one-line message the date is not part of the shop', () {
      final r = readSharedMessage('شراء مبلغ: SAR 45.50 لدى: HUNGERSTATION في: 26/12/21 13:05', now);
      expect(r.txn!.merchant, 'HUNGERSTATION');
    });

    test('codes, money coming in and other text are told apart', () {
      expect(readSharedMessage('رمز التحقق: 482913 لعملية شراء بمبلغ 45 SAR', now).kind, SharedKind.code);
      expect(readSharedMessage('إيداع راتب\nمبلغ: 12,000 SAR', now).kind, SharedKind.notSpending);
      expect(readSharedMessage('صباح الخير', now).kind, SharedKind.unclear);
    });

    test('the same text has the same ref whenever it is shared', () {
      const text = 'شراء\nمبلغ: SAR 10\nلدى: Starbucks';
      final a = readSharedMessage(text, now).txn!.ref;
      expect(readSharedMessage('$text\n', now.add(const Duration(days: 1))).txn!.ref, a);
    });
  });

  test('dates in bank messages', () {
    String day(String s) => dayKey(messageDate(s, now));
    expect(day('في 2026-12-19 10:00'), '2026-12-19');
    expect(day('on 19/12/2026'), '2026-12-19');
    expect(day('26/12/19 10:00'), '2026-12-19'); // year first
    expect(day('19-12-26'), '2026-12-19'); // day first
    expect(day('٢٠٢٦/١٢/١٩'), '2026-12-19');
    expect(day('no date'), '2026-12-23');
    expect(day('expires 01/01/2030'), '2026-12-23'); // not in the future
    expect(day('45/13/2026'), '2026-12-23');
  });

  test('text shared before and after the app opened both arrive, once', () async {
    const ch = MethodChannel('muslim_leader/share');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? waiting = 'first';
    messenger.setMockMethodCallHandler(ch, (c) async {
      final t = waiting;
      waiting = null;
      return t;
    });
    final got = <String>[];
    await SharedText.listen(got.add);
    expect(got, ['first']);
    waiting = 'second';
    await messenger.handlePlatformMessage(ch.name, ch.codec.encodeMethodCall(const MethodCall('arrived')), (_) {});
    await Future<void>.delayed(Duration.zero);
    expect(got, ['first', 'second']);
    SharedText.stop();
    messenger.setMockMethodCallHandler(ch, null);
  });

  Future<ProviderContainer> open(WidgetTester tester, String text, {bool help = false}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(UserRole.adultMale))],
      child: MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
        localizationsDelegates: const [AppLocalizations.delegate],
        supportedLocales: const [Locale('en')],
        home: Scaffold(
          body: Consumer(builder: (c, ref, _) => TextButton(onPressed: () => help ? showShareHelp(c, ref) : showSharedMessage(c, ref, text), child: const Text('go'))),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.text('go')));
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('a clear message is logged at once, and one tap corrects it', (tester) async {
    const text = 'شراء\nمبلغ: SAR 41\nلدى: Uber\nفي: 2026-01-02';
    final c = await open(tester, text);
    final day = dayKey(messageDate(text, DateTime.now()));
    final e = c.read(expensesProvider).items.last;
    expect([e.amount, e.note, e.category, e.source, e.day], [41.0, 'Uber', 'transport', 'sms', day]);
    expect(find.textContaining('41 SAR · Uber'), findsOneWidget);
    expect(find.text('Save'), findsNothing);

    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('expense-amount')), '42');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(c.read(expensesProvider).items.last.amount, 42);

    // The same message again never adds a second one by itself.
    final n = c.read(expensesProvider).items.length;
    final c2 = await open(tester, text);
    expect(find.text('You already added this message.'), findsOneWidget);
    expect(c2.read(expensesProvider).items.length, n);
    await close(tester);
  });

  testWidgets('the note about a logged message goes away by itself', (tester) async {
    await open(tester, 'شراء\nمبلغ: SAR 12\nلدى: Panda');
    expect(find.text('Change'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text('Change'), findsNothing);
    await close(tester);
  });

  test('a shop keeps the category the user last gave it', () {
    const doc = ExpensesDoc(items: [
      Expense(id: '1', day: '2026-12-01', amount: 5, category: 'family', note: 'Danube'),
      Expense(id: '2', day: '2026-12-02', amount: 5, category: 'home', note: ' danube '),
    ]);
    expect(doc.categoryFor('DANUBE'), 'home');
    expect(doc.categoryFor('Panda'), isNull);
    expect(doc.categoryFor(''), isNull);
  });

  testWidgets('another currency: the user writes the amount in their own', (tester) async {
    await open(tester, 'Your card was charged EGP 350.00 at CARREFOUR MAADI');
    expect(find.text('350'), findsNothing);
    expect(find.textContaining('350 EGP'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a code opens nothing to save', (tester) async {
    await open(tester, 'Your OTP for purchase of SAR 99 is 1234');
    expect(find.text('Save'), findsNothing);
    expect(find.textContaining('code'), findsOneWidget);
    expect(find.textContaining('1234'), findsNothing);
    await close(tester);
  });

  testWidgets('unclear text opens an empty expense with a hint', (tester) async {
    await open(tester, 'صباح الخير');
    expect(find.text('Save'), findsOneWidget);
    expect(find.textContaining("couldn't read"), findsOneWidget);
    final today = DateTime.now();
    expect(find.textContaining('${today.day}/${today.month}/${today.year}'), findsOneWidget);
    await close(tester);
  });

  testWidgets('pasting a copied message works like sharing it', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform,
        (c) async => c.method == 'Clipboard.getData' ? {'text': 'شراء\nمبلغ: SAR 73\nلدى: Danube'} : null);
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await open(tester, '', help: true);
    await tester.tap(find.text('Paste the message'));
    await tester.pumpAndSettle();
    expect(find.textContaining('73 SAR · Danube'), findsOneWidget);
    await close(tester);
  });
}
