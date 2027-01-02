import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/docs/expenses.dart';
import 'package:muslim_leader/data/docs/library.dart';
import 'package:muslim_leader/data/docs/relatives.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/self_care.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/care_provider.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';
import 'package:muslim_leader/providers/us_provider.dart';
import 'package:muslim_leader/screens/section_screen.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/services/paper_sounds.dart';
import 'package:muslim_leader/services/photos/photo_store.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/companion/photos.dart';
import 'package:muslim_leader/widgets/habit_meta.dart';
import 'package:muslim_leader/widgets/heart/care_card.dart';
import 'package:muslim_leader/widgets/money/money_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

class _Photos implements PhotoStore {
  final kept = <String, Uint8List>{};
  @override
  Future<void> keep(String uid, String name, XFile from) async => kept['$uid/$name'] = await from.readAsBytes();
  @override
  Future<Uint8List?> read(String uid, String name) async => kept['$uid/$name'];
  @override
  Future<void> delete(String uid, String name) async => kept.remove('$uid/$name');
  @override
  Future<void> wipe(String uid) async => kept.clear();
}

final _dot = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

void main() {
  final photos = _Photos();
  final now = DateTime.now();
  final noon = DateTime(now.year, now.month, now.day, 12);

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
    photos.kept.clear();
  });

  Future<ProviderContainer> open(WidgetTester tester, Widget home, {UserRole role = UserRole.adultFemale, Size size = const Size(400, 2600)}) async {
    Hive.box('settings').putAll({'userRole': role.index, 'locale': 'ar'});
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [...clockAt(noon), photoStoreProvider.overrideWithValue(photos), photosSupportedProvider.overrideWithValue(false)],
      child: MaterialApp(
        theme: AppThemes.getTheme(role, lang: 'ar'),
        locale: const Locale('ar'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: const [Locale('ar')],
        home: home,
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    return ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
  }

  ProviderContainer container() {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    return c;
  }

  group('her care corner', () {
    test('counts days by the calendar, and says them well', () {
      expect(daysSince(null, noon), isNull);
      expect(daysSince(DateTime(2026, 3, 1, 23, 50), DateTime(2026, 3, 2, 0, 10)), 1);
      expect(daysSince(DateTime(2026, 3, 5), DateTime(2026, 3, 1)), 0);
      expect(roundDue(CareRound.face, null, noon), isFalse, reason: 'what was never done is not late');
      expect(roundDue(CareRound.face, DateTime(2026, 3, 1), DateTime(2026, 3, 7)), isFalse);
      expect(roundDue(CareRound.face, DateTime(2026, 3, 1), DateTime(2026, 3, 8)), isTrue);
      expect([0, 1, 2, 3, 10, 11, 103].map((d) => agoWords(d, 'ar')),
          ['النهارده', 'امبارح', 'من يومين', 'من 3 أيام', 'من 10 أيام', 'من 11 يوم', 'من 103 أيام']);
    });

    test('undo brings the earlier date back, and it all stays on this phone', () {
      final n = CareNotifier('u1');
      n.did(CareRound.hair, DateTime(2026, 3, 1));
      final back = n.did(CareRound.hair, DateTime(2026, 3, 20));
      expect(n.state.last[CareRound.hair], DateTime(2026, 3, 20));
      back();
      expect(n.state.last[CareRound.hair], DateTime(2026, 3, 1));
      n.did(CareRound.face, DateTime(2026, 3, 20))();
      expect(n.state.last.containsKey(CareRound.face), isFalse);
      n
        ..toggle('2026-03-20', CareTick.rest)
        ..kids(true);
      final again = CareNotifier('u1').state;
      expect((again.last[CareRound.hair], again.has('2026-03-20', CareTick.rest), again.kids, again.work), (DateTime(2026, 3, 1), true, true, false));
      expect(CareNotifier('u2').state.last, isEmpty);
      expect(CloudBackup.isBackedUp(CareNotifier.keyFor('u1')), isFalse);
    });

    test('an older choice of areas gets it once, and only women are offered it', () {
      Hive.box('settings').put('habits', ['water']);
      expect(HabitsNotifier().state, contains(Habit.care));
      HabitsNotifier().toggle(Habit.care);
      expect(HabitsNotifier().state, isNot(contains(Habit.care)));
      expect(habitsFor({Care.body}, her: true), contains(Habit.care));
      expect(habitsFor({Care.body}, her: false), isNot(contains(Habit.care)));
      expect(HabitMeta.forRole(female: true).map((h) => h.id), contains(Habit.care));
      expect(HabitMeta.forRole(female: false).map((h) => h.id), isNot(contains(Habit.care)));
    });

    testWidgets('fits a small phone, touches nothing in the day, and asks about him only if she opened that corner', (tester) async {
      final c = await open(tester, const Scaffold(body: SingleChildScrollView(child: CareCard())), size: const Size(320, 2600));
      expect(find.text('جوزي'), findsNothing);
      expect(find.text('ولادي'), findsNothing);
      await tester.tap(find.text('عندي ولاد'));
      c.read(usProvider.notifier).open();
      await tester.tap(find.text('شوية راحة'));
      await settle(tester);
      expect(find.text('جوزي'), findsOneWidget);
      expect(find.text('ولادي'), findsOneWidget);
      expect(c.read(careProvider).has(dayKey(c.read(currentDateProvider)), CareTick.rest), isTrue);
      expect(c.read(dailyEntryProvider).roleSpecificTasks.keys, isNot(contains('rest')));

      await tester.tap(find.text('عملتها').first);
      await settle(tester);
      expect(find.text('آخر مرة: النهارده'), findsOneWidget);
      await tester.tap(find.text('تراجع'));
      await settle(tester);
      expect(find.text('آخر مرة: النهارده'), findsNothing);
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('a man never meets it', (tester) async {
      await open(tester, const SectionScreen(initialId: 'prayer'), role: UserRole.adultMale);
      expect(find.text('العناية والتوازن'), findsNothing);
      await close(tester);
    });
  });

  group('undo', () {
    test('a to-do comes back in its place, ticked or not', () {
      final c = container(), n = c.read(dailyEntryProvider.notifier);
      n
        ..updateRoleTask('a', false)
        ..updateRoleTask('b', true)
        ..updateRoleTask('c', false);
      final before = Map.of(c.read(dailyEntryProvider).roleSpecificTasks);
      final back = n.removeRoleTask('b');
      expect(c.read(dailyEntryProvider).roleSpecificTasks, isNot(contains('b')));
      back();
      expect(c.read(dailyEntryProvider).roleSpecificTasks.entries.map((e) => '$e').toList(), before.entries.map((e) => '$e').toList());
      back(); // twice does no harm
      expect(c.read(dailyEntryProvider).roleSpecificTasks, before);
    });

    test('what was moved leaves tomorrow as it was', () async {
      final c = container(), n = c.read(dailyEntryProvider.notifier);
      n
        ..updateRoleTask('call', false)
        ..updateMainTask('report');
      Iterable<Object?> carried() => Hive.box('settings').toMap().entries.where((e) => '${e.key}'.startsWith('carry_')).map((e) => '${e.value}');
      final first = await n.moveTodoToTomorrow('call');
      final one = carried().toList();
      final second = await n.moveMainTaskToTomorrow();
      expect(c.read(dailyEntryProvider).mainTask, '');
      second();
      expect(c.read(dailyEntryProvider).mainTask, 'report');
      expect(carried(), one);
      first();
      expect(c.read(dailyEntryProvider).roleSpecificTasks['call'], isFalse);
      expect(carried(), isEmpty);
    });

    test('and when tomorrow has a page already', () async {
      final c = container(), n = c.read(dailyEntryProvider.notifier);
      final id = c.read(dailyEntryProvider).id, box = Hive.box<DailyEntry>('daily_entries');
      final date = c.read(currentDateProvider);
      final next = id.replaceFirst(dayKey(date), dayKey(DateTime(date.year, date.month, date.day + 1)));
      expect(next, isNot(id));
      await box.put(next, DailyEntry.createDefault(next).copyWith(mainTask: 'theirs'));
      n.updateMainTask('mine');
      final back = await n.moveMainTaskToTomorrow();
      expect(box.get(next)!.roleSpecificTasks['mine'], isFalse);
      n.updateMainTask('newer');
      back();
      expect((box.get(next)!.mainTask, box.get(next)!.roleSpecificTasks.containsKey('mine')), ('theirs', false));
      expect((c.read(dailyEntryProvider).mainTask, c.read(dailyEntryProvider).roleSpecificTasks['mine']), ('newer', false));
    });

    test('an undo for a page that is gone does nothing', () {
      final c = container(), n = c.read(dailyEntryProvider.notifier);
      n.updateRoleTask('a', false);
      final back = n.removeRoleTask('a');
      c.read(currentDateProvider.notifier).state = noon.subtract(const Duration(days: 3));
      c.read(dailyEntryProvider);
      expect(back, returnsNormally);
    });

    test('a relative comes back with the days they were planned for', () {
      final c = container(), n = c.read(relativesProvider.notifier);
      n
        ..add('Mona', 'aunt')
        ..add('Ali', 'uncle');
      final mona = c.read(relativesProvider).people.first;
      n.togglePlan('2026-03-01', mona.id);
      final back = n.remove(mona.id);
      expect(c.read(relativesProvider).planOn('2026-03-01'), isEmpty);
      back();
      expect(c.read(relativesProvider).people.map((p) => p.name), ['Mona', 'Ali']);
      expect(c.read(relativesProvider).planOn('2026-03-01'), [mona.id]);
    });

    testWidgets('an expense comes back with its receipt', (tester) async {
      late WidgetRef ref;
      final c = await open(tester, Scaffold(body: Consumer(builder: (context, r, _) {
        ref = r;
        final e = r.watch(expensesProvider).items.firstOrNull;
        return e == null ? const Text('none') : TextButton(onPressed: () => showExpenseSheet(context, r, edit: e), child: Text(e.note));
      })), size: const Size(400, 900));
      final e = c.read(expensesProvider.notifier).add(dayKey(noon), 50, category: 'food', note: 'lunch');
      final key = '${photoOwner(ref)}/${receiptName(e.id)}';
      photos.kept[key] = _dot;
      await settle(tester);
      await tester.tap(find.text('lunch'));
      await settle(tester);
      await tester.ensureVisible(find.text('حذف'));
      await tester.tap(find.text('حذف'));
      await settle(tester);
      expect(find.text('none'), findsOneWidget);
      expect(photos.kept, isEmpty);
      await tester.tap(find.text('تراجع'));
      await settle(tester);
      expect(find.text('lunch'), findsOneWidget);
      expect(photos.kept[key], _dot);
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  });

  test('a library item comes back in its place', () {
    final n = container().read(libraryProvider.notifier);
    for (final id in ['a', 'b', 'c']) {
      n.add(LibItem(id: id, title: id, type: LibType.values.first, total: 5, createdAt: noon));
    }
    n.remove('b')();
    expect(n.state.map((e) => e.id), ['c', 'b', 'a']);
  });
}
