import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/pin_idea.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/tab_layout.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/screens/room_home.dart';
import 'package:muslim_leader/services/paper_sounds.dart' show paperRoutes;
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/room/index_page.dart';
import 'package:muslim_leader/widgets/room/nook_card.dart';
import 'package:muslim_leader/widgets/room/notebook.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

const _corners = ['day', 'rug', 'mat', 'seat', 'counter', 'desk', 'shelves'];

void main() {
  final asr = PrayerSchedule.of(cityById('jeddah'), DateTime(2027, 1, 2)).asr.add(const Duration(minutes: 10));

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
    Hive.box('settings').putAll({'onboarded': true, 'companionMet': true, 'newsSeen': 99, 'cityId': 'jeddah'});
    RoomHome.opened = false;
  });
  tearDownAll(Hive.close);

  group('the arrangement', () {
    late ProviderContainer c;
    TabLayout now() => c.read(tabLayoutProvider);
    TabLayoutNotifier notes() => c.read(tabLayoutProvider.notifier);
    setUp(() => c = ProviderContainer(overrides: clockAt(asr)));
    tearDown(() => c.dispose());

    test('a page is pinned after the day, and taken off again', () {
      notes().pin('quran', _corners);
      expect(now().pins, ['quran']);
      expect(now().arrange('top', [..._corners, 'page_quran'], fixed: {'day'}), ['day', 'page_quran', ..._corners.skip(1)]);
      notes().pin('quran', _corners);
      expect(now().pins, ['quran']);
      notes().unpin('quran');
      expect(now().pins, isEmpty);
      expect(now().arrange('top', _corners, fixed: {'day'}), _corners);
      expect(now().shape(_corners), TabShape.full);
    });

    test('no more than three are pinned', () {
      for (final p in ['quran', 'tasks', 'water', 'mood']) {
        notes().pin(p, _corners);
      }
      expect(now().pins, ['quran', 'tasks', 'water']);
    });

    test('a ready arrangement keeps the user\'s own, and gives it back', () {
      notes().save('top', ['day', 'seat', 'rug', 'mat', 'counter', 'desk', 'shelves'], {'shelves'});
      notes().pin('quran', ['day', 'seat', 'rug', 'mat', 'counter', 'desk', 'shelves']);
      notes().save('side_rug', ['quran', 'prayer'], {'niyyah'});
      final own = now().arrange('top', [..._corners, 'page_quran'], fixed: {'day'});
      expect(now().shape(_corners), TabShape.mine);
      notes().use(TabShape.calm, _corners);
      expect(now().shape(_corners), TabShape.calm);
      expect(now().arrange('top', _corners, fixed: {'day'}), ['day', 'rug', 'desk']);
      expect(now().isHidden('side_rug', 'niyyah'), isTrue, reason: 'the corners\' pages stay as they were');
      notes().use(TabShape.full, _corners);
      expect(notes().canReturn, isTrue, reason: 'going from one ready one to another forgets nothing');
      notes().giveBack();
      expect(now().arrange('top', [..._corners, 'page_quran'], fixed: {'day'}), own);
      expect(now().isHidden('top', 'shelves'), isTrue);
      expect(notes().canReturn, isFalse);
    });

    test('it is there when the app opens again', () {
      notes().pin('quran', _corners);
      final later = ProviderContainer(overrides: clockAt(asr));
      addTearDown(later.dispose);
      expect(later.read(tabLayoutProvider).pins, ['quran']);
    });

    test('a page opened five days of seven is suggested once', () {
      final idea = c.read(pinIdeaProvider.notifier);
      for (var i = 6; i > 2; i--) {
        idea.opened('quran', asr.subtract(Duration(days: i)));
      }
      expect(c.read(pinIdeaProvider), isNull);
      idea.opened('quran', asr);
      idea.opened('quran', asr);
      expect(c.read(pinIdeaProvider), 'quran');
      expect(now().pins, isEmpty, reason: 'it only asks');
      idea.answered('quran');
      idea.opened('quran', asr.add(const Duration(days: 1)));
      expect(c.read(pinIdeaProvider), isNull);
    });
  });

  group('the page', () {
    Future<void> wait(WidgetTester t, [int n = 6]) async {
      for (var i = 0; i < n; i++) {
        await t.pump(const Duration(milliseconds: 400));
      }
    }

    Future<ProviderContainer> open(WidgetTester t, {String lang = 'ar', Size size = const Size(385, 864), double text = 1, UserRole role = UserRole.adultMale, Brightness paper = Brightness.light}) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      Hive.box('settings').putAll({'locale': lang, 'userRole': role.index});
      await t.pumpWidget(ProviderScope(
        overrides: [...clockAt(asr), nextStepsProvider.overrideWith((ref) => const [])],
        child: MaterialApp(
          theme: AppThemes.getTheme(role, lang: lang, brightness: paper),
          locale: Locale(lang),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: const [Locale('en'), Locale('ar')],
          navigatorObservers: [paperRoutes],
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: child!),
          home: const HomeShell(),
        ),
      ));
      await wait(t, 14);
      return ProviderScope.containerOf(t.element(find.byType(HomeShell)));
    }

    Future<void> tap(WidgetTester t, String label) async {
      await t.tap(find.bySemanticsLabel(RegExp('^${RegExp.escape(label)}\$')).first);
      await wait(t);
    }

    Future<void> close(WidgetTester t) async {
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 30));
    }

    Finder line(String id) => find.byKey(ValueKey('idx_$id'));
    Finder name(String id, String label) => find.descendant(of: line(id), matching: find.text(label));
    Offset little(WidgetTester t, String id) => t.getTopRight(line(id)) + const Offset(-22, 26);
    List<String> top(WidgetTester t) => [for (final x in t.widget<OpenNotebook>(find.byType(OpenNotebook)).tabs) x.id];

    testWidgets('opens from its tab, from the room or a page, and back closes it', (t) async {
      await open(t);
      await tap(t, 'الفهرس');
      expect(find.byType(IndexPage), findsOneWidget);
      await t.binding.handlePopRoute();
      await wait(t);
      expect(find.byType(IndexPage), findsNothing);
      await tap(t, 'عبادتي');
      await tap(t, 'الفهرس');
      expect(find.byType(IndexPage), findsOneWidget);
      await tap(t, 'الفهرس');
      expect(find.byType(IndexPage), findsNothing);
      expect(t.widget<NookCard>(find.byType(NookCard)).open.id, 'prayer', reason: 'the page it was opened over');
      await close(t);
    });

    testWidgets('a touch on the tab puts it away and brings it back; its name opens it', (t) async {
      await open(t);
      await tap(t, 'الفهرس');
      await t.tapAt(little(t, 'shelves'));
      await wait(t);
      expect(top(t), isNot(contains('shelves')));
      expect(find.text('في الأوضة'), findsOneWidget);
      await t.tapAt(little(t, 'shelves'));
      await wait(t);
      expect(top(t), contains('shelves'));
      await t.tap(name('mat', 'جسمي'));
      await wait(t);
      expect(find.byType(IndexPage), findsNothing);
      expect(top(t), _corners, reason: 'nothing was put away by opening it');
      expect(t.widget<OpenNotebook>(find.byType(OpenNotebook)).open, 'mat');
      await close(t);
    });

    testWidgets('dragged, a tab takes another place, and the day stays first', (t) async {
      await open(t);
      await tap(t, 'الفهرس');
      Future<void> drag(String id, double by) async {
        final g = await t.startGesture(little(t, id));
        await t.pump(const Duration(milliseconds: 40));
        for (var i = 0; i < 12; i++) {
          await g.moveBy(Offset(0, by / 12));
          await t.pump(const Duration(milliseconds: 40));
        }
        await g.up();
        await wait(t);
      }

      await drag('seat', -130);
      expect(top(t), ['day', 'seat', 'rug', 'mat', 'counter', 'desk', 'shelves']);
      await drag('rug', -260);
      expect(top(t).first, 'day');
      await close(t);
    });

    testWidgets('a tab put away still opens from its thing in the room', (t) async {
      Hive.box('settings').put('tabLayout', {
        'top': {'order': <String>[], 'hidden': ['mat', 'seat', 'counter', 'shelves']}
      });
      await open(t);
      expect(top(t), ['day', 'rug', 'desk']);
      await tap(t, 'معرفتي');
      expect(t.widget<NookCard>(find.byType(NookCard)).open.id, 'knowledge');
      expect(top(t), ['day', 'rug', 'desk', 'shelves'], reason: 'its tab stands there while it is open');
      await tap(t, 'يومي');
      expect(top(t), ['day', 'rug', 'desk']);
      await close(t);
    });

    testWidgets('a pinned page opens in one touch, and goes back to its corner', (t) async {
      await open(t);
      await tap(t, 'الفهرس');
      await tap(t, 'عبادتي: صفحاته');
      await tap(t, 'ثبّت القرآن والأذكار فوق');
      expect(top(t).take(2), ['day', 'page_quran']);
      await tap(t, 'القرآن');
      expect(t.widget<NookCard>(find.byType(NookCard)).open.id, 'quran');
      expect(t.widget<OpenNotebook>(find.byType(OpenNotebook)).open, 'page_quran');
      await tap(t, 'الفهرس');
      await t.tapAt(little(t, 'page_quran'));
      await wait(t);
      expect(top(t), _corners);
      await close(t);
    });

    testWidgets('a page put away from the side opens from the contents', (t) async {
      Hive.box('settings').put('tabLayout', {
        'side_rug': {'order': <String>[], 'hidden': ['quran']}
      });
      await open(t);
      await tap(t, 'الفهرس');
      await tap(t, 'عبادتي: صفحاته');
      await t.tap(name('rug', 'القرآن والأذكار'));
      await wait(t);
      expect(t.widget<NookCard>(find.byType(NookCard)).open.id, 'quran');
      await close(t);
    });

    testWidgets('calm in one touch, and the user\'s own again', (t) async {
      await open(t);
      await tap(t, 'الفهرس');
      await t.tapAt(little(t, 'mat'));
      await wait(t);
      await t.tap(find.text('هادي'));
      await wait(t);
      expect(top(t), ['day', 'rug', 'desk']);
      await t.tap(find.text('رجّع ترتيبي اللي كان'));
      await wait(t);
      expect(top(t), [for (final c in _corners) if (c != 'mat') c]);
      await close(t);
    });

    for (final (what, lang, size, text, role, paper) in [
      ('a narrow phone', 'ar', const Size(320, 568), 1.0, UserRole.adultMale, Brightness.light),
      ('large writing', 'ar', const Size(360, 640), 1.6, UserRole.adultFemale, Brightness.light),
      ('English on night paper', 'en', const Size(360, 720), 1.3, UserRole.adultMale, Brightness.dark),
    ]) {
      testWidgets('fits $what', (t) async {
        await open(t, lang: lang, size: size, text: text, role: role, paper: paper);
        final l = AppLocalizations(Locale(lang));
        await tap(t, l.get('indexTab'));
        expect(t.takeException(), isNull);
        await tap(t, '${l.get('deskNook_rug')}: ${l.get('indexPages')}');
        expect(t.takeException(), isNull);
        await t.drag(find.byType(CustomScrollView).last, const Offset(0, -600));
        await wait(t);
        expect(find.byType(IndexPage), findsOneWidget);
        await close(t);
      });
    }
  });
}
