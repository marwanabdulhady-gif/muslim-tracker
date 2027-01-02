import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'family.dart';

/// The server doesn't have this yet. Nothing is broken: the app goes on with
/// what it can do, and says "soon" where there is something to say.
class NotThereYet implements Exception {
  const NotThereYet();
  @override
  String toString() => 'not there yet';
}

/// What a gathering is about, where, and when it meets.
@immutable
class Gathering {
  final String what; // reading, walking, football, planting, writing, khatma, lesson, other
  final String about; // a line of their own
  final String placeKind; // library, park, mosque, cafe, other
  final String place;
  final int weekday; // 0 is Sunday
  final String at; // 17:00
  final String side; // men, women
  final int places;
  const Gathering({required this.what, this.about = '', required this.placeKind, required this.place, required this.weekday, required this.at, this.side = 'men', this.places = 12});

  static const whats = ['reading', 'walking', 'football', 'planting', 'writing', 'other'];
  static const mosqueWhats = ['khatma', 'lesson'];
  static const placeKinds = ['library', 'park', 'cafe', 'mosque', 'other'];

  static Gathering from(Map r) => Gathering(
        what: r['what'] as String? ?? 'other',
        about: r['about'] as String? ?? '',
        placeKind: r['place_kind'] as String? ?? 'other',
        place: r['place'] as String? ?? '',
        weekday: (r['weekday'] as num?)?.toInt() ?? 5,
        at: r['at_time'] as String? ?? r['time'] as String? ?? '17:00',
        side: r['side'] as String? ?? 'men',
        places: (r['places'] as num?)?.toInt() ?? 12,
      );

  int get hour => int.parse(at.split(':').first);
  int get minute => int.parse(at.split(':').last);

  /// The next time it meets; today's stays the next one until two hours after
  /// it began.
  DateTime next(DateTime now) {
    final day = DateTime(now.year, now.month, now.day), ahead = (weekday - now.weekday % 7) % 7;
    final on = DateTime(day.year, day.month, day.day + ahead, hour, minute);
    return now.isAfter(on.add(const Duration(hours: 2))) ? DateTime(on.year, on.month, on.day + 7, hour, minute) : on;
  }
}

enum DoorStatus { open, waiting, already, full, rules, otherSide, held, notFound, tooMany, busy }

/// What can be seen of a circle from outside its door: who waits there, its
/// name, and for a gathering what its paper says. Never who is inside.
@immutable
class DoorView {
  final DoorStatus status;
  final String name, by, kind; // by: who invited
  final Gathering? gathering;
  final int sitting;
  const DoorView(this.status, {this.name = '', this.by = '', this.kind = 'family', this.gathering, this.sitting = 0});

  bool get found => name.isNotEmpty;

  static DoorStatus statusOf(Object? s) => switch (s) {
        'open' || 'asked' => DoorStatus.open,
        'waiting' => DoorStatus.waiting,
        'already' => DoorStatus.already,
        'full' => DoorStatus.full,
        'rules' => DoorStatus.rules,
        'other_side' => DoorStatus.otherSide,
        'held' => DoorStatus.held,
        'too_many' => DoorStatus.tooMany,
        'busy' => DoorStatus.busy,
        _ => DoorStatus.notFound,
      };

  static DoorView from(Map r) => DoorView(
        statusOf(r['status']),
        name: r['name'] as String? ?? '',
        by: r['by'] as String? ?? '',
        kind: r['kind'] as String? ?? 'family',
        gathering: r['what'] == null ? null : Gathering.from(r),
        sitting: (r['sitting'] as num?)?.toInt() ?? 0,
      );
}

/// A link made just now.
@immutable
class DoorInvite {
  final String code;
  final int seats;
  const DoorInvite(this.code, {this.seats = 1});
}

/// Whether someone may go out to the square.
@immutable
class HaraMe {
  final bool inside, held;
  final String? side;
  const HaraMe({this.inside = false, this.held = false, this.side});
  static HaraMe from(Map r) => HaraMe(inside: r['in'] == true, held: r['held'] == true, side: r['side'] as String?);
}

/// Someone who won't be seen again, as their name was then.
@immutable
class Hidden {
  final String id, name;
  const Hidden(this.id, this.name);
}

/// Numbers only: how many said they are coming that day, and what I said.
@immutable
class Coming {
  final int count;
  final bool? me;
  const Coming(this.count, {this.me});
  static Coming from(Object? r) => r is Map ? Coming((r['coming'] as num?)?.toInt() ?? 0, me: r['me'] as bool?) : const Coming(0);
}

/// Doors and gatherings. Supabase in the app; in memory for previews and tests.
abstract class DoorsBackend {
  Future<DoorView> peek(String code);
  /// A link into a circle: for one person, or [many]. Throws [NotThereYet]
  /// where the server can't.
  Future<DoorInvite> link(String circle, {bool many = false});
  /// Every link I may close stops working.
  Future<void> closeLinks(String circle);
  Future<void> keepOut(String circle, String user);
  Future<List<Hidden>> keptOut(String circle);
  Future<void> letBack(String circle, String user);

  Future<HaraMe> me();
  Future<HaraMe> enter(String side);
  Future<List<(FamilyGroup, Gathering)>> gatherings();
  Future<FamilyGroup> start({required String kind, required String name, required String displayName, required String avatar, required Gathering g});
  Future<void> change(String circle, Gathering g);
  Future<Coming> coming(String circle, DateTime day);
  Future<Coming> sayComing(String circle, DateTime day, bool yes);
  Future<void> neverSee(String circle, String user);
  Future<List<Hidden>> neverSeen();
  Future<void> seeAgain(String user);
  Future<void> report(String circle, String user, String why, String note);
  Future<void> reportPaper(String code, String why, String note);

  Future<String> makeKnockKey();
  Future<void> dropKnockKey(String key);
}

String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class SupabaseDoorsBackend extends DoorsBackend {
  SupabaseClient get _c => Supabase.instance.client;

  /// A function or table the server doesn't have: PGRST202 and PGRST205 from
  /// the API, 42P01 and 42883 from the database.
  Future<T> _try<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on PostgrestException catch (e) {
      if (const {'PGRST202', 'PGRST205', '42P01', '42883', '404'}.contains(e.code)) throw const NotThereYet();
      rethrow;
    }
  }

  Future<Object?> _call(String name, [Map<String, dynamic>? params]) => _try(() async => await _c.rpc(name, params: params));

  @override
  Future<DoorView> peek(String code) async => DoorView.from(await _call('peek_circle_invite', {'p_code': code}) as Map);

  @override
  Future<DoorInvite> link(String circle, {bool many = false}) async {
    final r = await _call('make_circle_link', {'p_family': circle, 'p_many': many}) as Map;
    return DoorInvite(r['code'] as String, seats: (r['seats'] as num?)?.toInt() ?? 1);
  }

  @override
  Future<void> closeLinks(String circle) => _call('close_circle_links', {'p_family': circle});

  @override
  Future<void> keepOut(String circle, String user) => _call('keep_out_of_circle', {'p_family': circle, 'p_user': user});

  @override
  Future<List<Hidden>> keptOut(String circle) => _try(() async => [for (final r in await _c.from('circle_blocks').select('user_id, display_name').eq('family_id', circle).order('at')) Hidden(r['user_id'] as String, r['display_name'] as String? ?? '')]);

  @override
  Future<void> letBack(String circle, String user) => _try(() async => await _c.from('circle_blocks').delete().eq('family_id', circle).eq('user_id', user));

  @override
  Future<HaraMe> me() async => HaraMe.from(await _call('hara_me') as Map);

  @override
  Future<HaraMe> enter(String side) async => HaraMe.from(await _call('enter_hara', {'p_side': side, 'p_adult': true, 'p_rules': haraRules}) as Map);

  @override
  Future<List<(FamilyGroup, Gathering)>> gatherings() => _try(() async {
        final rows = await _c.from('gatherings').select('*, families!inner(id, name, kind, created_by, created_at)').order('family_id');
        final out = [
          for (final r in rows)
            if (r['families'] case final Map f) (FamilyGroup(id: f['id'] as String, name: f['name'] as String, code: '', kind: f['kind'] as String, createdBy: f['created_by'] as String?), Gathering.from(r)),
        ];
        return out;
      });

  @override
  Future<FamilyGroup> start({required String kind, required String name, required String displayName, required String avatar, required Gathering g}) async {
    final r = await _call('start_gathering', {
      'p_kind': kind,
      'p_name': name,
      'p_display_name': displayName,
      'p_avatar': avatar,
      'p_what': g.what,
      'p_about': g.about,
      'p_place_kind': g.placeKind,
      'p_place': g.place,
      'p_weekday': g.weekday,
      'p_time': g.at,
    }) as Map;
    return FamilyGroup(id: r['id'] as String, name: r['name'] as String, code: '', kind: r['kind'] as String, createdBy: r['created_by'] as String?);
  }

  @override
  Future<void> change(String circle, Gathering g) => _call('change_gathering', {'p_family': circle, 'p_about': g.about, 'p_place_kind': g.placeKind, 'p_place': g.place, 'p_weekday': g.weekday, 'p_time': g.at});

  @override
  Future<Coming> coming(String circle, DateTime day) async => Coming.from(await _call('who_is_coming', {'p_family': circle, 'p_day': _day(day)}));

  @override
  Future<Coming> sayComing(String circle, DateTime day, bool yes) async => Coming.from(await _call('say_coming', {'p_family': circle, 'p_day': _day(day), 'p_yes': yes}));

  @override
  Future<void> neverSee(String circle, String user) => _call('never_see', {'p_family': circle, 'p_user': user});

  @override
  Future<List<Hidden>> neverSeen() => _try(() async => [for (final r in await _c.from('people_blocks').select('about_user, display_name').order('at')) Hidden(r['about_user'] as String, r['display_name'] as String? ?? '')]);

  @override
  Future<void> seeAgain(String user) => _try(() async => await _c.from('people_blocks').delete().eq('about_user', user));

  @override
  Future<void> report(String circle, String user, String why, String note) => _call('report_person', {'p_family': circle, 'p_user': user, 'p_why': why, 'p_note': note});

  @override
  Future<void> reportPaper(String code, String why, String note) => _call('report_gathering', {'p_code': code, 'p_why': why, 'p_note': note});

  @override
  Future<String> makeKnockKey() async => await _call('make_knock_key') as String;

  @override
  Future<void> dropKnockKey(String key) => _call('drop_knock_key', {'p_key': key});
}

/// The rules' number; a new one asks everyone to read them again.
const haraRules = 1;

/// In memory, for previews and tests. With [there] false it is a server that
/// hasn't had its step yet.
class MemoryDoorsBackend extends DoorsBackend {
  bool there;
  HaraMe who;
  final Map<String, DoorView> doors; // code → what's behind it
  final List<(FamilyGroup, Gathering)> all;
  final Map<String, Coming> says;
  final List<Hidden> out, unseen;
  final List<String> done = []; // what was asked of the server, in order
  int _made = 0;
  MemoryDoorsBackend({this.there = true, this.who = const HaraMe(), Map<String, DoorView>? doors, List<(FamilyGroup, Gathering)>? all, Map<String, Coming>? says, List<Hidden>? out, List<Hidden>? unseen})
      : doors = doors ?? {},
        all = all ?? [],
        says = says ?? {},
        out = out ?? [],
        unseen = unseen ?? [];

  void _need([String? what]) {
    if (!there) throw const NotThereYet();
    if (what != null) done.add(what);
  }

  @override
  Future<DoorView> peek(String code) async {
    _need();
    return doors[code] ?? const DoorView(DoorStatus.notFound);
  }

  @override
  Future<DoorInvite> link(String circle, {bool many = false}) async {
    _need('link $circle $many');
    const made = ['K7QM-PXRW-9DHT-4NAB', 'M3VC-ZE8L-QY2F-6GJS', 'T9WB-H4RN-XK7P-2CUD'];
    return DoorInvite(made[_made++ % made.length], seats: !many ? 1 : all.any((g) => g.$1.id == circle) ? 60 : 10);
  }

  @override
  Future<void> closeLinks(String circle) async => _need('close $circle');
  @override
  Future<void> keepOut(String circle, String user) async {
    _need('keepOut $user');
    out.add(Hidden(user, user));
  }

  @override
  Future<List<Hidden>> keptOut(String circle) async {
    _need();
    return List.of(out);
  }

  @override
  Future<void> letBack(String circle, String user) async {
    _need('letBack $user');
    out.removeWhere((h) => h.id == user);
  }

  @override
  Future<HaraMe> me() async {
    _need();
    return who;
  }

  @override
  Future<HaraMe> enter(String side) async {
    _need('enter $side');
    return who = HaraMe(inside: true, side: who.side ?? side);
  }

  @override
  Future<List<(FamilyGroup, Gathering)>> gatherings() async {
    _need();
    return List.of(all);
  }

  @override
  Future<FamilyGroup> start({required String kind, required String name, required String displayName, required String avatar, required Gathering g}) async {
    _need('start $kind $name');
    final f = FamilyGroup(id: 'g${all.length + 1}', name: name, code: '', kind: kind, createdBy: 'me');
    all.add((f, g));
    return f;
  }

  @override
  Future<void> change(String circle, Gathering g) async {
    _need('change $circle');
    final i = all.indexWhere((x) => x.$1.id == circle);
    all[i] = (all[i].$1, g);
  }

  @override
  Future<Coming> coming(String circle, DateTime day) async {
    _need();
    return says[circle] ?? const Coming(0);
  }

  @override
  Future<Coming> sayComing(String circle, DateTime day, bool yes) async {
    _need('coming $yes');
    final was = says[circle] ?? const Coming(0);
    return says[circle] = Coming(was.count + (yes ? 1 : 0) - (was.me == true ? 1 : 0), me: yes);
  }

  @override
  Future<void> neverSee(String circle, String user) async {
    _need('neverSee $user');
    unseen.add(Hidden(user, user));
  }

  @override
  Future<List<Hidden>> neverSeen() async {
    _need();
    return List.of(unseen);
  }

  @override
  Future<void> seeAgain(String user) async {
    _need('seeAgain $user');
    unseen.removeWhere((h) => h.id == user);
  }

  @override
  Future<void> report(String circle, String user, String why, String note) async => _need('report $user $why');
  @override
  Future<void> reportPaper(String code, String why, String note) async => _need('reportPaper $why');
  @override
  Future<String> makeKnockKey() async {
    _need('key');
    return 'key';
  }

  @override
  Future<void> dropKnockKey(String key) async => _need('dropKey');
}
