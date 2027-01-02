import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:muslim_leader/data/family/doors.dart';
import 'package:muslim_leader/data/family/family.dart';
import 'package:muslim_leader/logic/door_link.dart';
import 'package:muslim_leader/providers/door_provider.dart';
import 'package:muslim_leader/services/knock_watch.dart';

import 'helpers/test_helper.dart';

const _code = 'K7QM-PXRW-9DHT-4NAB';
const _readers = Gathering(what: 'reading', placeKind: 'library', place: 'المكتبة', weekday: 5, at: '17:00');
FamilyGroup _club(String id, {String by = 'me', String kind = 'club'}) => FamilyGroup(id: id, name: 'قرّاء الجمعة', code: '', kind: kind, createdBy: by);
Future<void> _soon() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => openTestBoxes());

  group('the link', () {
    test('carries the code after the #, so no web server is told it', () {
      final l = doorLink(_code, host: 'example.com');
      expect(l, 'https://example.com/d/#K7QMPXRW9DHT4NAB');
      expect(Uri.parse(l).path, '/d/');
      expect(Uri.parse(l).query, '');
      expect(doorLink(_code, host: ''), 'wanas://d/#K7QMPXRW9DHT4NAB');
    });

    test('comes back as the same invite, with either address', () {
      for (final h in ['', 'example.com']) {
        expect(inviteOf(Uri.parse(doorLink(_code, host: h)), host: h), inviteIn(_code));
      }
    });

    test('nothing else opens a door', () {
      for (final no in [
        'https://evil.example/d/#K7QMPXRW9DHT4NAB',
        'https://example.com.evil.example/d/#K7QMPXRW9DHT4NAB',
        'http://example.com/d/#K7QMPXRW9DHT4NAB',
        'https://example.com/other/#K7QMPXRW9DHT4NAB',
        'https://example.com/d/?c=K7QMPXRW9DHT4NAB',
        'wanas://knock/#family',
        'wanas://d/#',
        'wanas://d/#short',
        'wanas://d/#K7QMPXRW9DHT4NAB%27%3Bdrop',
        'com.marwanabdulhady.korrasti://login-callback/#access_token=abc',
      ]) {
        expect(inviteOf(Uri.parse(no), host: 'example.com'), isNull, reason: no);
      }
      expect(inviteOf(null), isNull);
      expect(inviteOf(Uri.parse('https://example.com/d/#K7QMPXRW9DHT4NAB'), host: ''), isNull, reason: 'no address yet, so no web link is ours');
    });

    test('waits through signing in, for as long as a link lives', () {
      WaitingInvite().keep(_code);
      expect(WaitingInvite().state, _code);
      Hive.box('settings').put(WaitingInvite.key, [_code, DateTime.now().subtract(const Duration(days: 31)).millisecondsSinceEpoch]);
      expect(WaitingInvite().state, isNull);
      Hive.box('settings').put(WaitingInvite.key, 'nonsense');
      expect(WaitingInvite().state, isNull);
      WaitingInvite()
        ..keep(_code)
        ..drop();
      expect(WaitingInvite().state, isNull);
    });
  });

  group('what the server says', () {
    test('a door is read as it was written', () {
      final v = DoorView.from({'status': 'open', 'name': 'قرّاء الجمعة', 'kind': 'club', 'by': 'حسن', 'side': 'men', 'what': 'reading', 'about': '', 'place_kind': 'library', 'place': 'المكتبة', 'weekday': 5, 'time': '17:30', 'places': 12, 'sitting': 4});
      expect((v.status, v.name, v.by, v.sitting), (DoorStatus.open, 'قرّاء الجمعة', 'حسن', 4));
      expect((v.gathering!.hour, v.gathering!.minute, v.gathering!.places), (17, 30, 12));
      expect(DoorView.from({'status': 'open', 'name': 'Home', 'kind': 'family', 'by': 'K'}).gathering, isNull);
    });

    test('every answer has a door of its own, and an unknown one is a closed door', () {
      const all = {'open': DoorStatus.open, 'waiting': DoorStatus.waiting, 'already': DoorStatus.already, 'full': DoorStatus.full, 'rules': DoorStatus.rules, 'other_side': DoorStatus.otherSide, 'held': DoorStatus.held, 'not_found': DoorStatus.notFound, 'too_many': DoorStatus.tooMany, 'busy': DoorStatus.busy, 'something new': DoorStatus.notFound};
      all.forEach((s, d) => expect(DoorView.statusOf(s), d));
      expect(DoorView.from({'status': 'not_found'}).found, isFalse);
    });

    test('the next time it meets', () {
      // Jan 1 2027 is a Friday
      expect(_readers.next(DateTime(2027, 1, 1, 9)), DateTime(2027, 1, 1, 17));
      expect(_readers.next(DateTime(2027, 1, 1, 18, 30)), DateTime(2027, 1, 1, 17), reason: 'still sitting');
      expect(_readers.next(DateTime(2027, 1, 1, 19, 1)), DateTime(2027, 1, 8, 17));
      expect(_readers.next(DateTime(2027, 1, 2, 1)), DateTime(2027, 1, 8, 17));
      expect(const Gathering(what: 'walking', placeKind: 'park', place: 'x', weekday: 0, at: '06:00').next(DateTime(2027, 1, 2)), DateTime(2027, 1, 3, 6));
    });
  });

  group('the square', () {
    test('is not there before the server has its step', () async {
      final h = HaraNotifier(MemoryDoorsBackend(there: false), MemoryFamilyBackend());
      await _soon();
      expect(h.state.stage, HaraStage.away);
      expect(h.state.shown, isFalse);
      h.dispose();
    });

    test('opened without the internet before the server ever had its step, it stays out of sight', () async {
      Hive.box('settings').delete(HaraNotifier.seenKey);
      final doors = _Flaky(all: [(_club('c1'), _readers)])..down = true;
      final h = HaraNotifier(doors, MemoryFamilyBackend());
      await _soon();
      expect(h.state.stage, HaraStage.away);
      expect(h.state.shown, isFalse);
      h.dispose();
    });

    test('once the server says it has no square, it is out of sight offline too', () async {
      final was = HaraNotifier(MemoryDoorsBackend(there: false), MemoryFamilyBackend());
      await _soon();
      was.dispose();
      final doors = _Flaky(all: [(_club('c1'), _readers)])..down = true;
      final h = HaraNotifier(doors, MemoryFamilyBackend());
      await _soon();
      expect(h.state.shown, isFalse);
      h.dispose();
    });

    test('is not there for a child, and the server isn\'t even asked', () async {
      final doors = MemoryDoorsBackend(who: const HaraMe(inside: true), all: [(_club('c1'), _readers)]);
      final h = HaraNotifier(doors, MemoryFamilyBackend(), grown: false);
      await _soon();
      expect(h.state.shown, isFalse);
      expect(h.state.circles, isEmpty);
      h.dispose();
    });

    test('asks for the rules first, then goes out as the side they are', () async {
      final doors = MemoryDoorsBackend();
      final h = HaraNotifier(doors, MemoryFamilyBackend())..side = 'women';
      await _soon();
      expect(h.state.stage, HaraStage.rules);
      expect(await h.agree(), isNull);
      expect(h.state.stage, HaraStage.inside);
      expect(doors.done, ['enter women']);
      h.dispose();
    });

    test('without the internet, what was there stays in sight', () async {
      final doors = _Flaky(all: [(_club('c1'), _readers)]), people = MemoryFamilyBackend()..elsewhere['c1'] = [const FamilyMember(userId: 'me', name: 'م', avatar: '🧔')];
      final h = HaraNotifier(doors, people);
      await _soon();
      expect(h.state.circles, hasLength(1));
      doors.down = true;
      await h.load();
      expect(h.state.stage, HaraStage.inside);
      expect(h.state.circles, hasLength(1));
      final fresh = HaraNotifier(doors, people);
      await _soon();
      expect(fresh.state.stage, HaraStage.offline);
      h.dispose();
      fresh.dispose();
    });

    test('"coming" is a number: said once, and put back when it did not arrive', () async {
      final doors = _Flaky(all: [(_club('c1'), _readers)])..says['c1'] = const Coming(3);
      final h = HaraNotifier(doors, MemoryFamilyBackend());
      await _soon();
      await h.sayComing('c1', true);
      await h.sayComing('c1', true);
      expect(h.state.of('c1')!.coming.count, 4);
      await h.sayComing('c1', false);
      expect((h.state.of('c1')!.coming.count, h.state.of('c1')!.coming.me), (3, false));
      doors.down = true;
      expect(await h.sayComing('c1', true), isNotNull);
      expect((h.state.of('c1')!.coming.count, h.state.of('c1')!.coming.me), (3, false));
      h.dispose();
    });

    test('the keeper is whoever made it, then whoever has been in it longest', () {
      const me = FamilyMember(userId: 'me', name: 'م', avatar: '🧔'), a = FamilyMember(userId: 'a', name: 'ح', avatar: '👨');
      expect(HaraCircle(group: _club('c'), about: _readers, people: const [a, me], myId: 'me').iKeep, isTrue);
      expect(HaraCircle(group: _club('c', by: 'a'), about: _readers, people: const [me, a], myId: 'me').iKeep, isFalse);
      expect(HaraCircle(group: _club('c', by: 'gone'), about: _readers, people: const [me, a], myId: 'me').iKeep, isTrue);
      expect(HaraCircle(group: _club('c', by: 'gone'), about: _readers, people: const [a, me], myId: 'me').iKeep, isFalse);
      expect(HaraCircle(group: _club('c'), about: _readers, people: const [me], myId: null).iKeep, isFalse);
    });
  });

  group('the phone listening while the app is closed', () {
    final said = <MethodCall>[];
    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      said.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(KnockWatch.channel, (c) async {
        said.add(c);
        return null;
      });
    });
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('gets a key of its own, once, and never the account', () async {
      final doors = MemoryDoorsBackend();
      await KnockWatch.start(doors, 'me', lang: 'ar', her: false);
      await KnockWatch.start(doors, 'me', lang: 'ar', her: false);
      expect(doors.done, ['key']);
      final a = said.first.arguments as Map;
      expect(a.keys.toSet(), {'url', 'anon', 'key', 'channel', 'title', 'him', 'her', 'openTitle', 'open'});
      expect(a['title'], contains('{name}'));
      for (final k in ['channel', 'title', 'him', 'her', 'openTitle', 'open']) {
        expect('${a[k]}', isNot(contains('notice')), reason: '$k has words');
      }
      await KnockWatch.start(doors, 'someone else', lang: 'ar', her: false);
      expect(doors.done, ['key', 'key'], reason: 'another account, another key');
      await KnockWatch.stop(doors);
      expect(doors.done.last, 'dropKey');
      expect(said.last.method, 'stop');
      expect(Hive.box('settings').get(KnockWatch.box), isNull);
    });

    test('is silent before the server has its step', () async {
      await KnockWatch.start(MemoryDoorsBackend(there: false), 'me', lang: 'ar', her: false);
      expect(said, isEmpty);
      expect(Hive.box('settings').get(KnockWatch.box), isNull);
    });
  });
}

class _Flaky extends MemoryDoorsBackend {
  bool down = false;
  _Flaky({super.all}) : super(who: const HaraMe(inside: true, side: 'men'));
  void _up() => down ? throw Exception('no internet') : null;
  @override
  Future<HaraMe> me() async {
    _up();
    return super.me();
  }

  @override
  Future<Coming> sayComing(String circle, DateTime day, bool yes) async {
    _up();
    return super.sayComing(circle, day, yes);
  }
}
