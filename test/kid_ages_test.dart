import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/data/docs/kid_diary.dart';
import 'package:muslim_leader/data/docs/kid_room.dart';
import 'package:muslim_leader/data/docs/relatives.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/kid_age.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/screens/dashboard_screen.dart';
import 'package:muslim_leader/screens/family_tree_screen.dart';
import 'package:muslim_leader/logic/coach_look.dart';
import 'package:muslim_leader/logic/family_look.dart';
import 'package:muslim_leader/providers/companion_provider.dart';
import 'package:muslim_leader/providers/looks_provider.dart';
import 'package:muslim_leader/screens/coach_look_screen.dart';
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/screens/wardrobe_screen.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/widgets/family/relatives_widgets.dart';
import 'package:muslim_leader/widgets/kid/kid_scene.dart';
import 'package:muslim_leader/widgets/sky/page_scene.dart' show CoachWhole;
import 'package:muslim_leader/widgets/ui/paper_button.dart';
import 'package:muslim_leader/screens/kid_home.dart';
import 'package:muslim_leader/screens/kid_keeper_screen.dart';
import 'package:muslim_leader/screens/kid_room.dart';
import 'package:muslim_leader/screens/room_home.dart';
import 'package:muslim_leader/screens/section_screen.dart';
import 'package:muslim_leader/screens/settings_screen.dart';
import 'package:muslim_leader/screens/simple_home.dart';
import 'package:muslim_leader/services/notification_service.dart';
import 'package:muslim_leader/services/paper_sounds.dart' show paperRoutes;
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/ai/ai_widgets.dart' show CoachScreen;
import 'package:muslim_leader/widgets/ai/coach_orb.dart';
import 'package:muslim_leader/widgets/family/grown_door.dart';
import 'package:muslim_leader/widgets/kid/kid_notes.dart';
import 'package:muslim_leader/widgets/kid/own_day.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

void main() {
  final now = DateTime.now(), schedule = PrayerSchedule.of(cityById(null), now);

  group('the years', () {
    test('each school stage has its own shape, and it turns in September', () {
      expect([for (final y in [3, 5, 6, 8, 9, 11, 12, 17]) KidAge.of(y)], [KidAge.little, KidAge.little, KidAge.small, KidAge.small, KidAge.big, KidAge.big, KidAge.teen, KidAge.teen]);
      expect(yearsOn(2018, DateTime(2027, 8, 31)), 8);
      expect(yearsOn(2018, DateTime(2027, 9, 1)), 9);
      for (final at in [DateTime(2027, 1, 2), DateTime(2027, 10, 2)]) {
        for (var y = youngest; y <= oldest; y++) {
          expect(yearsOn(bornFor(y, at), at), y);
        }
      }
    });

    test('what was saved before reads the same, and nothing new is written into it', () {
      final old = {'girl': true, 'week': <String, dynamic>{}, 'surah': 'الفيل', 'stories': <dynamic>[]};
      final doc = KidRoomDoc.fromJson(old);
      expect((doc.born, doc.plaits, doc.who, doc.mothers), (null, false, '', null));
      expect(doc.toJson().keys.toSet().difference(old.keys.toSet()).where((k) => const {'born', 'plaits', 'who', 'mothers'}.contains(k)), isEmpty);
      final full = doc.copyWith(born: () => 2018, plaits: true, who: 'l');
      final back = KidRoomDoc.fromJson(jsonDecode(jsonEncode(full.toJson())) as Map<String, dynamic>);
      expect((back.born, back.plaits, back.who), (2018, true, 'l'));
      // a relative's side and parent come back too
      const r = Relative(id: 'c', name: 'عمر', relation: 'cousin', side: 'paternalUncle', of: 'am');
      final again = Relative.fromJson(jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>);
      expect((again.side, again.of), ('paternalUncle', 'am'));
      expect(const Relative(id: 'c', name: 'عمر', relation: 'cousin').toJson().containsKey('side'), isFalse);
    });

    test('the sum at the door always has two digits to type', () {
      for (var s = 0; s < 200; s++) {
        final (a, b) = grownSum(s);
        expect('${a * b}'.length, 2);
      }
    });
  });

  group('the home', () {
    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      HttpOverrides.global = TestHttpOverrides();
      await initializeDateFormatting();
      SharedPreferences.setMockInitialValues({});
      await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x');
      await openTestBoxes();
    });
    setUp(() async {
      await Hive.box('settings').clear();
      await Hive.box('user_docs').clear();
      await Hive.box<DailyEntry>('daily_entries').clear();
      Hive.box('settings').putAll({'onboarded': true, 'companionMet': true, 'newsSeen': 99, 'userRole': UserRole.child.index});
    });
    tearDownAll(Hive.close);


    final asr = schedule.asr.add(const Duration(minutes: 10));
    String saved(Object data) => jsonEncode({'updatedAt': now.toIso8601String(), 'data': data});

    Future<void> wait(WidgetTester tester, [double seconds = 2]) async {
      for (var i = 0; i < seconds * 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<ProviderContainer> open(WidgetTester tester, {int? age, bool girl = false, bool plaits = false, UserRole role = UserRole.child, bool people = true, Size size = const Size(390, 844), double text = 1, String lang = 'en', Widget? home}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Hive.box('settings').putAll({'locale': lang, 'userRole': role.index});
      Hive.box('user_docs').put('guest_kidRoom', saved(KidRoomDoc(girl: girl, plaits: plaits, born: age == null ? null : bornFor(age, now), who: 'l', week: {for (var d = 1; d <= 7; d++) d: const KidDay(lessons: [KidLesson.maths])}, surah: 'الفيل').toJson()));
      if (people) {
        Hive.box('user_docs').put('guest_relatives', saved({
          'people': [
            {'id': 'l', 'name': 'Layla', 'relation': 'child', 'her': girl},
            {'id': 'h', 'name': 'Hala', 'relation': 'sister'},
            {'id': 'k', 'name': 'Karim', 'relation': 'sisterChild', 'her': false, 'of': 'h'},
            {'id': 'o', 'name': 'Omar', 'relation': 'cousin'},
          ],
          'plan': <String, dynamic>{}, 'done': <String, dynamic>{},
        }));
      }
      await tester.pumpWidget(ProviderScope(
        overrides: [...clockAt(asr), nextStepsProvider.overrideWith((ref) => const [])],
        child: MaterialApp(
          theme: AppThemes.getTheme(role, lang: lang),
          locale: Locale(lang),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: const [Locale('en'), Locale('ar')],
          navigatorObservers: [paperRoutes],
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: child!),
          home: home ?? const HomeShell(),
        ),
      ));
      await wait(tester, 3);
      return ProviderScope.containerOf(tester.element(find.byWidget(home ?? tester.widget(find.byType(HomeShell)))));
    }

    Future<void> close(WidgetTester tester) async {
      final wrong = tester.takeException();
      expect(wrong, isNull, reason: wrong is FlutterError ? wrong.toStringDeep() : null);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    }

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f.first);
      await tester.pump();
      await tester.tap(f.first);
      await wait(tester, 1.5);
    }

    /// Works out the sum at the door, as a grown-up would.
    Future<void> solve(WidgetTester tester, {bool wrong = false}) async {
      final asked = tester.widgetList<Text>(find.descendant(of: find.byType(GrownDoor), matching: find.byType(Text))).map((t) => t.data ?? '').firstWhere((s) => RegExp(r'\d+ . \d+').hasMatch(s));
      final n = RegExp(r'\d+').allMatches(asked).map((m) => int.parse(m[0]!)).toList();
      for (final d in '${wrong ? 99 : n[0] * n[1]}'.split('')) {
        await tester.tap(find.descendant(of: find.byType(DigitPad), matching: find.text(d)).last);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await wait(tester, 1);
    }

    testWidgets('without a year everything is as it was', (tester) async {
      final c = await open(tester);
      expect(c.read(kidAgeProvider), isNull);
      expect(find.byType(KidRoomScreen), findsOneWidget);
      expect(find.byType(LittleNote), findsNothing);
      expect(find.byType(OwnDaySlip), findsNothing);
      await close(tester);
    });

    testWidgets('five: pictures only, and the cards stay behind the door', (tester) async {
      final c = await open(tester, age: 5, girl: true);
      expect(find.byType(LittleNote), findsOneWidget);
      // not one word to read on the page
      expect(find.byType(Text).evaluate().map((e) => (e.widget as Text).data).where((s) => (s ?? '').trim().isNotEmpty), isEmpty);
      // not even when something else asks for the cards
      c.read(dayListProvider.notifier).state = true;
      await wait(tester, 1);
      expect(find.byType(DashboardScreen), findsNothing);
      c.read(dayListProvider.notifier).state = false;
      await tap(tester, find.bySemanticsLabel(RegExp('grown-up', caseSensitive: false)).first);
      expect(find.byType(GrownDoor), findsOneWidget);
      await solve(tester, wrong: true);
      expect(find.byType(KeeperScreen), findsNothing);
      await solve(tester);
      expect(find.byType(KeeperScreen), findsOneWidget);
      await close(tester);
    });

    testWidgets('five: a picture is an answer, and it can be taken back', (tester) async {
      final c = await open(tester, age: 5);
      final said = tester.widget<LittleNote>(find.byType(LittleNote));
      expect(said.answers, isNotEmpty);
      expect(said.answers.every((a) => a.sign != null), isTrue);
      said.answers.firstWhere((a) => a.main).tap();
      await wait(tester, 2);
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isNot(true), reason: 'only the child says it is done');
      tester.widget<LittleNote>(find.byType(LittleNote)).answers.firstWhere((a) => a.main).tap();
      await wait(tester, 2);
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isTrue);
      tester.widget<LittleNote>(find.byType(LittleNote)).undo!();
      await wait(tester, 1);
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isFalse);
      await close(tester);
    });

    testWidgets('eight: one line and one wide word', (tester) async {
      await open(tester, age: 8);
      expect(find.byType(WideWord), findsOneWidget);
      expect(find.textContaining('Layla'), findsWidgets);
      await close(tester);
    });

    testWidgets('eleven: the day is their own list, ticked and unticked', (tester) async {
      final c = await open(tester, age: 11);
      expect(find.byType(OwnDaySlip), findsOneWidget);
      await tap(tester, find.text('Asr prayer'));
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isTrue);
      await tap(tester, find.text('Asr prayer'));
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isNot(true));
      await tap(tester, find.text('Our tree'));
      expect(find.byType(FamilyTreeScreen), findsOneWidget);
      expect(find.text('Hala'), findsWidgets);
      await close(tester);
    });

    testWidgets('fourteen: the roof, a notebook of their own, and their room is still there', (tester) async {
      final c = await open(tester, age: 14, girl: true);
      expect(find.byType(TeenRoof), findsOneWidget);
      await tap(tester, find.text('Write in my notebook'));
      await tester.enterText(find.byType(EditableText).first, 'a quiet day');
      await wait(tester, 2);
      await tester.binding.handlePopRoute();
      await wait(tester);
      expect(jsonEncode(c.read(kidDiaryProvider)), contains('a quiet day'));
      // and not in the grown-up's journal
      expect(Hive.box('user_docs').keys.where((k) => '$k'.contains('journal')).map((k) => '${Hive.box('user_docs').get(k)}').join(), isNot(contains('a quiet day')));
      await tap(tester, find.text('My room'));
      expect(find.byType(KidRoomScreen), findsOneWidget);
      await close(tester);
    });

    for (final age in [5, 8, 11, 14]) {
      testWidgets('$age: what is the grown-ups\' stays closed', (tester) async {
        final c = await open(tester, age: age);
        expect(find.byType(CoachOrb), findsNothing);
        final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
        // the chat with the coach belongs to the parent
        nav.push(MaterialPageRoute<void>(builder: (_) => const CoachScreen()));
        await wait(tester);
        expect(find.byType(GrownDoorPage), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        nav.pop();
        await wait(tester);
        // nothing of husband and wife, whatever a notification says
        NotificationService.opened.value = 'us';
        await wait(tester);
        expect(find.byType(SectionScreen), findsNothing);
        NotificationService.opened.value = 'coach';
        await wait(tester);
        expect(find.byType(CoachScreen), findsNothing);
        // the settings hold only what is theirs
        nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: SettingsScreen())));
        await wait(tester);
        for (final shut in ['profileType', 'language', 'dataTitle', 'account', 'coachTitle']) {
          expect(find.text(AppLocalizations.of(tester.element(find.byType(SettingsScreen))).get(shut)), findsNothing, reason: shut);
        }
        expect(c.read(userRoleProvider), UserRole.child);
        await close(tester);
      });

      for (final (size, text, lang) in const [(Size(320, 568), 1.6, 'ar'), (Size(360, 640), 1.3, 'en'), (Size(1280, 800), 1.0, 'ar'), (Size(844, 390), 1.3, 'en')]) {
        testWidgets('$age fits $size at $text in $lang', (tester) async {
          await open(tester, age: age, girl: true, plaits: true, size: size, text: text, lang: lang);
          await close(tester);
        });
      }
    }

    testWidgets('the parent sets the year, the hair and the way back', (tester) async {
      final c = await open(tester, age: 8, girl: true, home: const KeeperScreen());
      await tap(tester, find.byKey(const ValueKey('age 5')));
      expect(c.read(kidAgeProvider), KidAge.little);
      expect(c.read(kidRoomProvider).plaits, isFalse); // a scarf until they say
      await tap(tester, find.byKey(const ValueKey('plaits true')));
      expect(c.read(kidRoomProvider).plaits, isTrue);
      c.read(userRoleProvider.notifier).backToGrown(her: true);
      await tester.pump();
      expect(c.read(userRoleProvider), UserRole.adultFemale);
      c.read(userRoleProvider.notifier)
        ..setRole(UserRole.adultMale)
        ..setRole(UserRole.child)
        ..backToGrown(her: true);
      expect(c.read(userRoleProvider), UserRole.adultMale); // whoever it was before
      await close(tester);
    });

    testWidgets('a grown-up gets in with the number, and never with a wrong one', (tester) async {
      GrownCode.set('2468');
      await open(tester, age: 8, home: const CoachScreen());
      expect(find.byType(GrownDoorPage), findsOneWidget);
      for (final (typed, open) in [('1111', false), ('2468', true)]) {
        for (final d in typed.split('')) {
          await tester.tap(find.descendant(of: find.byType(DigitPad), matching: find.text(d)).last);
          await tester.pump(const Duration(milliseconds: 100));
        }
        await wait(tester, 1);
        expect(find.byType(GrownDoorPage), open ? findsNothing : findsOneWidget);
      }
      await close(tester);
    });

    testWidgets('the simple home: three faces, the prayer, and the rest one touch away', (tester) async {
      Hive.box('settings').put('simpleLook', true);
      final c = await open(tester, role: UserRole.adultFemale);
      expect(find.byType(SimpleHome), findsOneWidget);
      await tap(tester, find.bySemanticsLabel(RegExp(r'^I prayed')));
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isTrue);
      await tap(tester, find.text('Hala'));
      expect(find.byType(SimplePerson), findsOneWidget);
      await tap(tester, find.bySemanticsLabel(RegExp('called', caseSensitive: false)).first);
      expect(c.read(relativesProvider).done.values.expand((m) => m.keys), contains('h'));
      await tester.binding.handlePopRoute();
      await wait(tester);
      c.read(simpleLookProvider.notifier).set(false);
      await wait(tester);
      expect(find.byType(RoomHome), findsOneWidget);
      await close(tester);
    });

    group('the wardrobe', () {
      Future<void> put(WidgetTester tester, List<String> keys) async {
        for (final k in keys) {
          await tap(tester, find.byKey(ValueKey(k)));
        }
      }

      String? kept(String key) => Hive.box('settings').get(key) as String?;
      const parents = CoachLook(person: 2, glasses: true);

      for (final age in [null, 5, 8, 11, 14]) {
        testWidgets('${age ?? 'no year'}: they touch themselves, and wear something else', (tester) async {
          Hive.box('settings')
            ..put('coachLook', parents.encode())
            ..put('myLook', parents.encode());
          final c = await open(tester, age: age);
          if (age == 14) {
            await tap(tester, find.byKey(const ValueKey('me')));
          } else {
            tester.state<KidRoomScreenState>(find.byType(KidRoomScreen)).touch((place: KidPlace.kid, at: 0));
            await wait(tester);
          }
          expect(find.byType(WardrobeScreen), findsOneWidget);
          if (age == 5) expect(find.byType(Text).evaluate().where((e) => e.findAncestorWidgetOfExactType<WardrobeScreen>() != null), isEmpty);
          expect(find.text('More details'), findsNothing); // the long page is the grown-ups'
          await put(tester, ['wear 4', 'cloth 3', 'part 1', 'head 2', 'part 2', 'glasses 1', 'skin 4']);
          final now = c.read(kidWearsProvider);
          expect((now.person, now.clothes, now.head, now.glasses, now.skin), (4, 2, 2, true, 4));
          expect(now.age, age == 14 ? CoachAge.young : CoachAge.kid);
          // nobody else changed
          expect(kept('coachLook'), parents.encode());
          expect(kept('myLook'), parents.encode());
          expect(c.read(coachLookProvider), parents);
          expect(c.read(wornProvider).mine, parents);
          await put(tester, ['done']);
          expect(find.byType(WardrobeScreen), findsNothing);
          await close(tester);
          // and it is still on the next time
          final again = ProviderContainer(), then = again.read(kidWearsProvider);
          again.dispose();
          await tester.pump(const Duration(seconds: 1));
          expect(then.copyWith(age: now.age, height: now.height), now);
        });
      }

      testWidgets('the coach they dress is theirs, and the parent finds their own', (tester) async {
        Hive.box('settings').put('coachLook', parents.encode());
        final c = await open(tester, age: 8);
        tester.state<KidRoomScreenState>(find.byType(KidRoomScreen)).touch((place: KidPlace.coach, at: 0));
        await wait(tester);
        expect(find.text('Hide and seek'), findsOneWidget); // what it did before is still there
        await tap(tester, find.text('Dress the coach'));
        await wait(tester);
        await put(tester, ['wear 0']);
        expect(c.read(coachLookProvider).person, 0);
        expect(c.read(kidRoomProvider).look, isEmpty);
        expect(kept('coachLook'), parents.encode());
        // the other one is a touch away
        await put(tester, ['self', 'wear 1']);
        expect(c.read(kidWearsProvider).person, 1);
        await put(tester, ['done']);
        c.read(userRoleProvider.notifier).setRole(UserRole.adultMale);
        await wait(tester);
        expect(c.read(coachLookProvider), parents);
        await close(tester);
      });

      testWidgets('a girl changes her scarf and never whether she wears it', (tester) async {
        final c = await open(tester, age: 8, girl: true, home: const WardrobeScreen());
        await put(tester, ['part 1', 'scarf 6']);
        expect((c.read(kidWearsProvider).head, c.read(kidWearsProvider).headColor), (-1, 5));
        expect(find.byKey(const ValueKey('head 0')), findsNothing);
        c.read(kidRoomProvider.notifier).setPlaits(true);
        await wait(tester, 1);
        expect(c.read(kidWearsProvider).head, CoachLook.plaits);
        expect(find.byKey(const ValueKey('part 1')), findsNothing);
        await put(tester, ['part 2', 'hair 2']);
        expect((c.read(kidWearsProvider).head, c.read(kidWearsProvider).hair, c.read(kidRoomProvider).plaits), (CoachLook.plaits, 2, true));
        await close(tester);
      });

      testWidgets('what was put on comes off again', (tester) async {
        final c = await open(tester, age: 5, home: const WardrobeScreen());
        final was = c.read(kidWearsProvider);
        expect(find.byKey(const ValueKey('undo')), findsNothing);
        await put(tester, ['wear 0', 'cloth 5', 'undo']);
        expect(c.read(kidWearsProvider), was);
        expect(find.byKey(const ValueKey('undo')), findsNothing);
        await close(tester);
      });

      testWidgets('the family tree shows them as they dressed themselves', (tester) async {
        final c = await open(tester, role: UserRole.adultMale, age: 8);
        final layla = c.read(relativesProvider).byId('l')!, hala = c.read(relativesProvider).byId('h')!;
        expect(c.read(wornProvider).of(layla), lookOf(layla)); // as the parent did, until then
        c.read(kidRoomProvider.notifier).setLook(const CoachLook(person: 9).encode());
        expect(c.read(wornProvider).of(layla).person, 9);
        expect(c.read(wornProvider).of(hala), lookOf(hala));
        await close(tester);
      });

      testWidgets('a grown-up: from the room, the coach first and then themselves', (tester) async {
        final c = await open(tester, role: UserRole.adultMale);
        expect(find.byType(RoomHome), findsOneWidget);
        expect(find.text('Change the look'), findsNothing);
        // at the window of the day's page
        await tester.tap(find.byType(CoachWhole).first, warnIfMissed: false);
        await wait(tester, 1);
        await tap(tester, find.text('Change the look'));
        expect(find.byType(WardrobeScreen), findsOneWidget);
        await put(tester, ['wear 3', 'self', 'wear 2', 'part 2', 'beard 3']);
        expect(c.read(coachLookProvider).person, 3);
        expect((c.read(myLookProvider)!.person, c.read(myLookProvider)!.beard), (2, CoachBeard.long));
        await tap(tester, find.text('More details'));
        expect(find.byType(CoachLookScreen), findsOneWidget);
        await close(tester);
      });

      testWidgets('a grandmother: her own face beside the microphone', (tester) async {
        Hive.box('settings').put('simpleLook', true);
        final c = await open(tester, role: UserRole.adultFemale);
        await tap(tester, find.byKey(const ValueKey('me')));
        await put(tester, ['part 1', 'head 1', 'headColour 4']);
        expect((c.read(myLookProvider)!.head, c.read(myLookProvider)!.headColor), (1, 3));
        await close(tester);
      });

      testWidgets('dressing one of the family: Save without a name asks for it, and with one keeps the look', (tester) async {
        late WidgetRef ref;
        final c = await open(tester, role: UserRole.adultMale, home: Scaffold(body: Consumer(builder: (context, r, _) {
          ref = r;
          return Center(child: TextButton(onPressed: () => showRelativeSheet(context, ref, relation: 'brother'), child: const Text('Add one')));
        })));
        await tester.tap(find.text('Add one'));
        await wait(tester);
        await tap(tester, find.byWidgetPredicate((w) => w is PaperButton && w.label == 'Change how they look'));
        final page = tester.widget<CoachLookScreen>(find.byType(CoachLookScreen));
        page.onChanged!(const CoachLook(person: 7, glasses: true));
        Navigator.of(tester.element(find.byType(CoachLookScreen))).pop();
        await wait(tester);
        await tap(tester, find.text('Save'));
        expect(find.text('Write their name first, then save'), findsOneWidget);
        expect(c.read(relativesProvider).people.where((p) => p.relation == 'brother'), isEmpty);
        await tester.enterText(find.byType(TextField).first, 'Yusuf');
        await wait(tester);
        await tap(tester, find.text('Save'));
        final yusuf = c.read(relativesProvider).people.singleWhere((p) => p.name == 'Yusuf');
        expect((lookOf(yusuf).person, lookOf(yusuf).glasses), (7, true));
        await close(tester);
      });

      test('it goes with the backup', () {
        for (final k in ['myLook', 'coachLook', 'kidCoachLook']) {
          expect(CloudBackup.isBackedUp(k), isTrue);
        }
        expect(CloudBackup.isBackedUp('grownCode'), isFalse);
        final doc = const KidRoomDoc(girl: true).copyWith(look: parents.encode());
        expect(KidRoomDoc.fromJson(jsonDecode(jsonEncode(doc.toJson())) as Map<String, dynamic>).look, parents.encode());
        expect(const KidRoomDoc().toJson().containsKey('look'), isFalse);
      });

      for (final (size, text, lang) in const [(Size(320, 568), 1.6, 'ar'), (Size(360, 640), 1.3, 'en'), (Size(1280, 800), 1.0, 'ar'), (Size(844, 390), 1.3, 'en')]) {
        testWidgets('fits $size at $text in $lang', (tester) async {
          for (final role in [UserRole.adultMale, UserRole.child]) {
            await open(tester, role: role, age: 8, girl: role == UserRole.child, size: size, text: text, lang: lang, home: const WardrobeScreen());
            for (final k in ['part 1', 'part 2']) {
              await tap(tester, find.byKey(ValueKey(k)));
            }
            await close(tester);
          }
        });
      }
    });

    for (final (size, text, lang) in const [(Size(320, 568), 1.6, 'ar'), (Size(1280, 800), 1.0, 'en'), (Size(844, 390), 1.3, 'ar')]) {
      testWidgets('the simple home, the tree and the keeper fit $size in $lang', (tester) async {
        Hive.box('settings').put('simpleLook', true);
        await open(tester, role: UserRole.adultMale, size: size, text: text, lang: lang);
        final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
        for (final page in <Widget>[const FamilyTreeScreen(), const KinPage('k', from: 'l'), const SimplePerson('h'), const KeeperScreen(), FamilyFacesScreen(onTap: (_, __) {}), const KidDiaryScreen()]) {
          nav.push(MaterialPageRoute<void>(builder: (_) => page));
          await wait(tester, 1.5);
          expect(tester.takeException(), isNull, reason: '$page');
          nav.pop();
          await wait(tester, 1);
        }
        await close(tester);
      });
    }

    testWidgets('one word about a cousin, and he has his place', (tester) async {
      final c = await open(tester, role: UserRole.adultMale, home: const FamilyTreeScreen());
      expect(find.textContaining('Omar'), findsWidgets);
      await tap(tester, find.text("Dad's sister").first);
      final omar = c.read(relativesProvider).byId('o')!;
      expect(omar.side, isNotEmpty);
      expect(omar.name, 'Omar');
      await close(tester);
    });
  });
}
