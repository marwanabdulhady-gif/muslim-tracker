import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:muslim_leader/data/family/doors.dart';
import 'package:muslim_leader/data/family/family.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/door_link.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/door_provider.dart';
import 'package:muslim_leader/screens/door_screen.dart';
import 'package:muslim_leader/screens/hara_screen.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/family/door_parts.dart';
import 'package:muslim_leader/widgets/family/door_slips.dart';

import 'helpers/test_helper.dart';

const _code = 'K7QM-PXRW-9DHT-4NAB';
const _readers = Gathering(what: 'reading', placeKind: 'library', place: 'المكتبة', weekday: 5, at: '17:00');
const _me = FamilyMember(userId: 'me', name: 'مروان', avatar: '🧔'), _omar = FamilyMember(userId: 'o', name: 'عمر', avatar: '👨');
String _w(String k) => AppLocalizations(const Locale('ar')).get(k);

void main() {
  setUpAll(() async {
    await openTestBoxes();
    WidgetController.hitTestWarningShouldBeFatal = true;
  });
  tearDownAll(() => WidgetController.hitTestWarningShouldBeFatal = false);
  setUp(() => Hive.box('settings')
    ..put('userRole', UserRole.adultMale.index)
    ..put('companionName', 'مروان'));

  Future<void> show(WidgetTester t, Widget page, {required MemoryDoorsBackend doors, MemoryFamilyBackend? people, double big = 1, Size size = const Size(390, 844)}) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = big;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(ProviderScope(
      overrides: [...clockAt(DateTime(2027, 1, 1, 12)), doorsBackendProvider.overrideWithValue(doors), familyBackendProvider.overrideWithValue(people ?? MemoryFamilyBackend())],
      child: MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [AppLocalizations.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        home: page,
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> tap(WidgetTester t, String words) async {
    await t.ensureVisible(find.text(words).last);
    await t.tap(find.text(words).last); // and a tap that lands on something else fails the test
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  testWidgets('the door says who waits, a knock is sent once, and the invite is used', (t) async {
    final people = MemoryFamilyBackend()..invites.add(inviteIn(_code)!);
    Hive.box('settings').put(WaitingInvite.key, [_code, DateTime.now().millisecondsSinceEpoch]);
    await show(t, const DoorScreen(_code), doors: MemoryDoorsBackend(doors: {_code: const DoorView(DoorStatus.open, name: 'بيت الحاج أحمد', by: 'كريم')}), people: people);
    expect(find.text('بيت الحاج أحمد'), findsOneWidget);
    expect(find.textContaining('كريم'), findsOneWidget);
    expect(Hive.box('settings').get(WaitingInvite.key), isNull, reason: 'the invite stops waiting once they stand at its door');
    await tap(t, _w('doorKnock'));
    expect(people.invites, isEmpty);
    expect(find.text(_w('doorWait')), findsOneWidget);
  });

  testWidgets('before the server step, an old invite still knocks', (t) async {
    final people = MemoryFamilyBackend()..invites.add(inviteIn(_code)!);
    await show(t, const DoorScreen(_code), doors: MemoryDoorsBackend(there: false), people: people);
    expect(find.text(_w('doorLinePlain')), findsOneWidget);
    await tap(t, _w('doorKnock'));
    expect(people.invites, isEmpty);
    expect(find.text(_w('doorWait')), findsOneWidget);
  });

  testWidgets('an invite is a link with its square to photograph; before the server step, a code to type', (t) async {
    const circle = FamilyGroup(id: 'f1', name: 'بيت', code: '', kind: 'family', createdBy: 'me');
    final code = find.textContaining(RegExp(r'^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$'));
    expect(inviteHost, 'wanas-connect.vercel.app');
    await show(t, const Scaffold(body: InviteSlip(key: ValueKey('before'), circle: circle, iKeep: true)), doors: MemoryDoorsBackend(there: false));
    expect(find.byType(InkQr), findsNothing);
    expect(code, findsOneWidget);
    expect(find.text(_w('inviteSend')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await show(t, const Scaffold(body: InviteSlip(key: ValueKey('after'), circle: circle, iKeep: true)), doors: MemoryDoorsBackend());
    expect(find.byType(InkQr), findsOneWidget);
    expect(code, findsNothing);
    expect(doorLink('K7QM-PXRW-9DHT-4NAB'), 'https://wanas-connect.vercel.app/d/#K7QMPXRW9DHT4NAB');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a child\'s account finds no door, and nothing is asked', (t) async {
    Hive.box('settings').put('userRole', UserRole.child.index);
    final people = MemoryFamilyBackend()..invites.add(inviteIn(_code)!);
    await show(t, const DoorScreen(_code), doors: MemoryDoorsBackend(doors: {_code: const DoorView(DoorStatus.open, name: 'بيت', by: 'كريم')}), people: people);
    expect(find.text(_w('doorChild')), findsOneWidget);
    expect(find.text(_w('doorKnock')), findsNothing);
    expect(find.text('بيت'), findsNothing);
  });

  testWidgets('each shut door says so, with no way to knock', (t) async {
    for (final (s, head) in [(DoorStatus.full, 'doorFull'), (DoorStatus.held, 'doorHeld'), (DoorStatus.notFound, 'doorGone'), (DoorStatus.otherSide, 'doorOther'), (DoorStatus.waiting, 'doorWait')]) {
      await show(t, DoorScreen(_code, key: ValueKey(s)), doors: MemoryDoorsBackend(doors: {_code: DoorView(s, name: 'نادي', by: 'كريم', kind: 'club', gathering: _readers)}));
      expect(find.text(_w(head)), findsOneWidget, reason: '$s');
      expect(find.text(_w('doorKnock')), findsNothing, reason: '$s');
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('nobody goes out without saying they are an adult themselves', (t) async {
    final doors = MemoryDoorsBackend();
    await show(t, const HaraScreen(), doors: doors);
    await tap(t, _w('rulesGo'));
    expect(doors.done, isEmpty);
    await tap(t, _w('rulesTick'));
    await tap(t, _w('rulesGo'));
    expect(doors.done, ['enter men']);
    expect(find.text(_w('quietHead')), findsOneWidget);
  });

  testWidgets('on the mat: someone can be reported, and only once it is sent', (t) async {
    final doors = MemoryDoorsBackend(who: const HaraMe(inside: true, side: 'men'), all: [(const FamilyGroup(id: 'c1', name: 'القرّاء', code: '', kind: 'club', createdBy: 'me'), _readers)]);
    final people = MemoryFamilyBackend()..elsewhere['c1'] = [_me, _omar];
    await show(t, const HaraScreen(), doors: doors, people: people);
    await tap(t, 'عمر');
    await tap(t, _w('personReport'));
    await tap(t, _w('report_money'));
    expect(doors.done.where((d) => d.startsWith('report')), isEmpty, reason: 'nothing goes before they send it');
    await tap(t, _w('reportSend'));
    expect(doors.done.where((d) => d.startsWith('report o')), ['report o money']);
  });

  testWidgets('on the mat: two taps and we don\'t see each other again', (t) async {
    final doors = MemoryDoorsBackend(who: const HaraMe(inside: true, side: 'men'), all: [(const FamilyGroup(id: 'c1', name: 'القرّاء', code: '', kind: 'club', createdBy: 'me'), _readers)]);
    await show(t, const HaraScreen(), doors: doors, people: MemoryFamilyBackend()..elsewhere['c1'] = [_me, _omar]);
    await tap(t, 'عمر');
    await tap(t, _w('personHide'));
    expect(doors.done, ['neverSee o']);
  });

  testWidgets('a report with no internet says so, and is not called sent', (t) async {
    await show(t, Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => showSlip<void>(c, (_) => ReportSlip(send: (a, b) async => throw Exception('no internet'))), child: const Text('go'))))), doors: MemoryDoorsBackend());
    await tap(t, 'go');
    await tap(t, _w('report_money'));
    await tap(t, _w('reportSend'));
    expect(find.text(_w('reportDone')), findsNothing);
  });

  testWidgets('small phone, large text: nothing runs over its edge', (t) async {
    final doors = MemoryDoorsBackend(doors: {_code: const DoorView(DoorStatus.open, name: 'قرّاء الجمعة في المكتبة العامة', by: 'عبد الرحمن', kind: 'club', gathering: _readers, sitting: 11)});
    await show(t, const DoorScreen(_code), doors: doors, big: 1.5, size: const Size(320, 560));
    expect(t.takeException(), isNull);
    await show(t, const HaraScreen(), doors: MemoryDoorsBackend(), big: 1.5, size: const Size(320, 560));
    expect(t.takeException(), isNull);
  });
}
