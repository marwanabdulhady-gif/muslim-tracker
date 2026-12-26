import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:muslim_leader/data/family/family.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/ai_deep_link.dart';
import 'package:muslim_leader/logic/bank_sms.dart';
import 'package:muslim_leader/logic/vitality.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/vitality_provider.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/family/family_widgets.dart';
import 'package:muslim_leader/widgets/money/money_widgets.dart';
import 'package:muslim_leader/widgets/share/share_sheet.dart';
import 'helpers/test_helper.dart';

class _FailingFamily extends MemoryFamilyBackend {
  bool failLoad = false;
  bool failLeave = false;
  int cheerCalls = 0;
  Completer<void>? cheerGate;

  _FailingFamily()
      : super(
          family: const FamilyGroup(id: 'f1', name: 'Home', code: 'A1B2C3'),
          people: const [
            FamilyMember(userId: 'me', name: 'Me', avatar: '🙂'),
            FamilyMember(userId: 'sister', name: 'Sister', avatar: '🧕'),
          ],
        );

  @override
  Future<FamilyGroup?> myFamily() async {
    if (failLoad) throw Exception('offline');
    return super.myFamily();
  }

  @override
  Future<void> leave(String familyId) async {
    if (failLeave) throw Exception('offline');
    return super.leave(familyId);
  }

  @override
  Future<void> cheer(String familyId, String toUser, String emoji, String message) async {
    cheerCalls++;
    await cheerGate?.future;
    throw Exception('offline');
  }
}

class _SlowVitality extends VitalityController {
  int calls = 0;
  final gate = Completer<void>();
  _SlowVitality() : super(Hive.box('settings'));

  @override
  Future<void> saveConfirmed({int? steps, int? sleepMinutes, int? exerciseMinutes, required VitalityInputSource source}) async {
    calls++;
    await gate.future;
  }
}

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
    extraSmsReader = null;
    await Hive.close();
  });

  Widget host(Widget child, {List<Override> overrides = const []}) => ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
          localizationsDelegates: const [AppLocalizations.delegate],
          supportedLocales: const [Locale('en')],
          home: Scaffold(body: child),
        ),
      );

  test('failed family refresh keeps today + inbox; failed leave reports and keeps family', () async {
    final backend = _FailingFamily()..failLoad = true;
    final cheer = Cheer(id: 'c1', fromUser: 'sister', toUser: 'me', emoji: '👏', message: 'hi', seen: false, at: DateTime(2026, 12, 26));
    final n = FamilyGroupNotifier.seeded(
      backend,
      FamilyState(
        signedIn: true,
        myId: 'me',
        family: backend.family,
        members: backend.people,
        today: const {'me': MemberDay(percent: 40, fard: 2)},
        inbox: [cheer],
      ),
    );
    await n.load();
    expect(n.state.error, isNotNull);
    expect(n.state.inbox.single.id, 'c1', reason: 'a failed refresh must not empty the inbox');
    expect(n.state.today['me']?.percent, 40);

    backend.failLeave = true;
    final err = await n.leave();
    expect(err, isNotNull, reason: 'leave failure must be reported, not swallowed');
    expect(n.state.family, isNotNull);
    n.dispose();
  });

  testWidgets('cheer: double tap sends once, failure keeps sheet and typed text', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = _FailingFamily()..cheerGate = Completer<void>();
    final n = FamilyGroupNotifier.seeded(
      backend,
      FamilyState(signedIn: true, myId: 'me', family: backend.family, members: backend.people),
    );
    await tester.pumpWidget(host(const FamilyCard(), overrides: [familyProvider.overrideWith((ref) => n)]));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Sister'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.enterText(find.byType(TextField), 'keep this message');
    final send = find.widgetWithText(FilledButton, 'Send');
    expect(send, findsOneWidget);
    await tester.ensureVisible(send);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(send);
    await tester.pump();
    await tester.tap(send); // disabled while sending
    await tester.pump();
    expect(backend.cheerCalls, 1);
    backend.cheerGate!.complete();
    await tester.pump(const Duration(milliseconds: 300));
    // Sheet stayed open, input intact, error shown inline.
    expect(find.text('keep this message'), findsOneWidget);
    expect(find.textContaining("Couldn't reach the server"), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('bank import: extra reader failure keeps found spendings', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    extraSmsReader = (ref, unread) async => throw Exception('model died');
    addTearDown(() => extraSmsReader = null);
    final today = DateTime.now();
    await tester.pumpWidget(host(BankImportList(messages: [
      SmsMessage('AlRajhiBank', 'شراء\nمبلغ: SAR 40\nلدى: Uber', today),
      SmsMessage('AlRajhiBank', 'تنبيه عملية رقم 7788', today), // bank-like, unparsed
    ])));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.textContaining('40 SAR · Uber'), findsOneWidget);
    expect(find.textContaining("Couldn't read the messages"), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('health confirm: double tap saves once and pops once', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final slow = _SlowVitality();
    await tester.pumpWidget(host(
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            builder: (_) => const AssistantHealthSheet(draft: AssistantHealthDraft(steps: 5000)),
          ),
          child: const Text('open sheet'),
        ),
      ),
      overrides: [vitalityProvider.overrideWith((ref) => slow)],
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'Save these numbers');
    await tester.tap(save);
    await tester.pump();
    await tester.tap(save); // disabled while saving
    await tester.pump();
    expect(slow.calls, 1);
    slow.gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Save these numbers'), findsNothing);
    expect(find.text('open sheet'), findsOneWidget, reason: 'the page under the sheet must survive');
  });
}
