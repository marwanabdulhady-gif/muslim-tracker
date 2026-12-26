import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/held_back.dart';
import 'package:muslim_leader/logic/make_up.dart';
import 'package:muslim_leader/logic/rest_days.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/screens/make_up_screen.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/services/paper_sounds.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/ai/held_back_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

void main() {
  final now = DateTime.now();

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x', debug: false);
    PaperSounds.muted = true;
  });
  setUp(() async {
    await Hive.box('settings').clear();
    await Hive.box('user_docs').clear();
    await Hive.box<DailyEntry>('daily_entries').clear();
  });

  test('a reason is noticed on the third time in two weeks, and forgotten on request', () {
    final at = DateTime(2026, 12, 26, 20), n = HeldBackNotifier('a')..add(HeldBack.tired, DateTime(2026, 12, 1));
    n.add(HeldBack.tired, DateTime(2026, 12, 20));
    n.add(HeldBack.tired, DateTime(2026, 12, 24));
    expect(comesBack(n.state, at), isNull, reason: 'the first was long ago');
    n.add(HeldBack.tired, at);
    expect(comesBack(n.state, at), HeldBack.tired);
    expect(HeldBackNotifier('a').state, hasLength(4));
    expect(HeldBackNotifier('b').state, isEmpty, reason: 'each account has its own');
    for (var i = 0; i < 40; i++) {
      n.add(HeldBack.busy, at);
    }
    expect(n.state, hasLength(HeldBackNotifier.most));
    n.clear();
    expect(HeldBackNotifier('a').state, isEmpty);
    expect([HeldBackNotifier.keyFor('a'), MakeUpNotifier.keyFor('a')].any(CloudBackup.isBackedUp), isFalse);
  });

  test('the make-up log goes down one at a time, never below nothing, and back', () {
    final n = MakeUpNotifier('a')..write('fajr', 2);
    n.one('fajr');
    final back = n.one('fajr');
    n.one('fajr');
    expect((n.state.leftOf('fajr'), n.state.doneInAll, n.state.nothing), (0, 2, true));
    back();
    expect((n.state.leftOf('fajr'), n.state.doneInAll), (1, 1));
    expect(MakeUpNotifier('a').state.leftOf('fajr'), 1);
    expect([MakeUp.read('٤٥'), MakeUp.read(' 7 '), MakeUp.read(''), MakeUp.read('-3')], [45, 7, null, null]);
  });

  Future<void> open(WidgetTester t, Widget home, {UserRole role = UserRole.adultMale, Size size = const Size(400, 1500)}) async {
    Hive.box('settings').putAll({'userRole': role.index, 'locale': 'ar'});
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: clockAt(DateTime(now.year, now.month, now.day, 12)),
      child: MaterialApp(
        theme: AppThemes.getTheme(role, lang: 'ar'),
        locale: const Locale('ar'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: const [Locale('ar')],
        home: home,
      ),
    ));
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> tap(WidgetTester t, String text) async {
    await t.ensureVisible(find.text(text));
    await t.tap(find.text(text));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
  }

  testWidgets('one tap on the reason gives one small step, in her words', (t) async {
    await open(
      t,
      Scaffold(body: Consumer(builder: (context, ref, _) => TextButton(onPressed: () => showHeldBack(context, ref), child: const Text('open')))),
      role: UserRole.adultFemale,
      size: const Size(320, 1500),
    );
    await tap(t, 'open');
    await tap(t, 'مكسّلة');
    expect(find.textContaining('قومي من مكانك'), findsOneWidget);
    expect(find.text('رواه البخاري 6369'), findsOneWidget);
    await tap(t, 'حاجة تانية');
    final c = ProviderScope.containerOf(t.element(find.byType(Scaffold).first));
    expect(c.read(heldBackProvider), isEmpty, reason: 'a wrong tap is not an answer');
    await tap(t, 'تعبانة');
    await tap(t, 'خلّي يومي خفيف');
    expect(find.text('النهارده بس'), findsOneWidget);
    expect(c.read(heldBackProvider).single.why, HeldBack.tired);
    expect(t.takeException(), isNull);
    await close(t);
  });

  testWidgets('writing numbers, making one up, and taking it back', (t) async {
    await open(t, const MakeUpScreen());
    expect(find.text('مفيش حاجة مكتوبة هنا'), findsOneWidget);
    await tap(t, 'أكتب اللي عليّا');
    await t.enterText(find.byKey(const ValueKey('makeUp_fajr')), '١٢');
    await t.enterText(find.byKey(const ValueKey('makeUp_fasting')), '3');
    await tap(t, 'احفظ');
    expect(find.text('باقي 12'), findsOneWidget);
    await tap(t, 'صمت يوم');
    expect(find.text('باقي 2'), findsOneWidget);
    await tap(t, 'تراجع');
    expect(find.text('باقي 3'), findsOneWidget);
    expect(t.takeException(), isNull);
    await close(t);
  });

  testWidgets('fasts her days of rest added up are shown, not written again', (t) async {
    Hive.box('settings').put(RestDays.key, const RestDays(madeUp: -2).encode()); // two, added by hand
    MakeUpNotifier('guest').write(MakeUp.fasting, 1);
    await open(t, const MakeUpScreen(), role: UserRole.adultFemale);
    expect(find.text('باقي 3'), findsOneWidget);
    await tap(t, 'صمت يوم');
    expect((RestDays.saved().madeUp, MakeUpNotifier('guest').state.leftOf(MakeUp.fasting)), (-1, 1));
    await tap(t, 'تراجع');
    expect(RestDays.saved().madeUp, -2);
    await tap(t, 'صمت يوم');
    await tap(t, 'صمت يوم');
    await tap(t, 'صمت يوم');
    expect((RestDays.saved().madeUp, MakeUpNotifier('guest').state.leftOf(MakeUp.fasting)), (0, 0));
    expect(t.takeException(), isNull);
    await close(t);
    await open(t, const MakeUpScreen());
    expect(find.text('صمت يوم'), findsNothing);
    await close(t);
  });
}
