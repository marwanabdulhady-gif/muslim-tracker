import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/services/assistant_hub.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/room/day_doors.dart';

import 'helpers/test_helper.dart';

class _Hub implements AssistantHub {
  final List<InboxItem> items;
  final marks = <String, String>{};
  _Hub(this.items);
  @override
  Future<List<InboxItem>> waiting() async => items;
  @override
  Future<void> mark(String id, String status) async => marks[id] = status;
  @override
  Future<List<AssistantGrant>> grants() async => const [];
  @override
  Future<List<AssistantRead>> reads() async => const [];
  @override
  Future<void> remove(String clientId) async {}
  @override
  Future<void> change(AssistantGrant g) async {}
  @override
  Future<void> bringBack(AssistantGrant g) async {}
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x', debug: false);
  });

  testWidgets('what an assistant sends: water records with a way back, a prayer waits for a tap', (tester) async {
    final today = dayKey(DateTime.now());
    final hub = _Hub([
      InboxItem(id: 'w', source: 'Claude', kind: 'water', item: const {'glasses': 2}, day: today),
      InboxItem(id: 'p', source: 'Claude', kind: 'prayer', item: const {'prayer': 'asr'}, day: today),
      InboxItem(id: 'old', source: 'Claude', kind: 'water', item: const {'glasses': 5}, day: '2020-01-01'),
    ]);
    final c = ProviderContainer(overrides: [assistantHubProvider.overrideWithValue(hub)]);
    addTearDown(c.dispose);
    c.read(dailyEntryProvider.notifier).updateWaterIntake(1);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultMale),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: const Scaffold(body: SingleChildScrollView(child: InboxCard())),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('2 things came from Claude'), findsOneWidget, reason: 'one closed line until tapped');
    expect(find.text('Take it back'), findsNothing);
    expect(c.read(dailyEntryProvider).waterIntake, 3, reason: 'water records by itself');
    expect(hub.marks['w'], 'applied');
    expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isNot(true), reason: 'a prayer waits for the tap');
    expect(find.textContaining('5 glasses'), findsNothing, reason: 'another day waits for its own page');

    await tester.tap(find.text('2 things came from Claude'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Take it back'));
    await tester.pumpAndSettle();
    expect(c.read(dailyEntryProvider).waterIntake, 1);
    expect(hub.marks['w'], 'undone');

    await tester.tap(find.text('Record it'));
    await tester.pumpAndSettle();
    expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isTrue);
    expect(hub.marks['p'], 'applied');
  });
}
