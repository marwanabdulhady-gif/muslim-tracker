import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/synced_doc.dart' show authUserIdProvider;
import '../data/family/doors.dart';
import '../data/family/family.dart';
import '../models/user_role.dart';
import 'app_providers.dart' show userRoleProvider;
import 'companion_provider.dart' show companionPrefsProvider;

/// Swap for [MemoryDoorsBackend] in previews and tests.
final doorsBackendProvider = Provider<DoorsBackend>((ref) => SupabaseDoorsBackend());

// ------------------------------------------------------------- an invite

/// An invite someone tapped, kept through installing, signing in and the
/// first questions, until they stand at its door.
class WaitingInvite extends StateNotifier<String?> {
  static const key = 'doorInvite', _lasts = Duration(days: 30); // the longest a link lives
  WaitingInvite() : super(_read());

  static String? _read() {
    final v = Hive.box('settings').get(key);
    if (v is! List || v.length != 2 || v[0] is! String || v[1] is! int) return null;
    final at = DateTime.fromMillisecondsSinceEpoch(v[1] as int), age = DateTime.now().difference(at);
    return age < _lasts ? v[0] as String : null;
  }

  void keep(String code) {
    Hive.box('settings').put(key, [code, DateTime.now().millisecondsSinceEpoch]);
    state = code;
  }

  void drop() {
    Hive.box('settings').delete(key);
    state = null;
  }
}

final waitingInviteProvider = StateNotifierProvider<WaitingInvite, String?>((ref) => WaitingInvite());

// ------------------------------------------------------------ the square

/// A club, or a sitting in a mosque, that I am in.
@immutable
class HaraCircle {
  final FamilyGroup group;
  final Gathering about;
  final List<FamilyMember> people; // without those I chose not to see
  final List<JoinRequest> knocks;
  final Coming coming;
  final String? myId;
  const HaraCircle({required this.group, required this.about, this.people = const [], this.knocks = const [], this.coming = const Coming(0), this.myId});

  String get id => group.id;
  bool get mosque => group.kind == 'mosque';
  List<FamilyMember> get others => [for (final p in people) if (p.userId != myId) p];
  FamilyMember? get me => people.where((p) => p.userId == myId).firstOrNull;

  /// As on the server: whoever made it while they're in it, then whoever has
  /// been in it longest.
  bool get iKeep => myId != null && (people.any((p) => p.userId == group.createdBy) ? group.createdBy == myId : people.firstOrNull?.userId == myId);

  HaraCircle copyWith({Gathering? about, List<FamilyMember>? people, List<JoinRequest>? knocks, Coming? coming}) =>
      HaraCircle(group: group, about: about ?? this.about, people: people ?? this.people, knocks: knocks ?? this.knocks, coming: coming ?? this.coming, myId: myId);
}

enum HaraStage {
  loading,

  /// The server hasn't had its step, or this is a child's account: no way out
  /// to the square is shown at all.
  away,
  offline,
  rules, // hasn't agreed to them yet
  inside,
}

@immutable
class HaraState {
  final HaraStage stage;
  final HaraMe me;
  final List<HaraCircle> circles;
  final List<Hidden> hidden;
  const HaraState({this.stage = HaraStage.loading, this.me = const HaraMe(), this.circles = const [], this.hidden = const []});

  bool get shown => stage != HaraStage.away && stage != HaraStage.loading;
  List<HaraCircle> get clubs => [for (final c in circles) if (!c.mosque) c];
  List<HaraCircle> get sittings => [for (final c in circles) if (c.mosque) c];
  HaraCircle? of(String id) => circles.where((c) => c.id == id).firstOrNull;
}

class HaraNotifier extends StateNotifier<HaraState> {
  final DoorsBackend doors;
  final FamilyBackend people;
  final bool grown;
  final DateTime Function() now;
  final Map<String, StreamSubscription<void>> _live = {};
  HaraNotifier(this.doors, this.people, {this.grown = true, this.now = DateTime.now}) : super(const HaraState()) {
    load();
  }

  String get _side => _sideNow;
  String _sideNow = 'men';
  set side(String s) => _sideNow = s;

  Future<void> load() async {
    if (!grown || people.myId == null) {
      state = const HaraState(stage: HaraStage.away);
      return;
    }
    try {
      final me = await doors.me();
      _seen(true);
      if (!me.inside) {
        if (mounted) state = HaraState(stage: HaraStage.rules, me: me);
        return;
      }
      final all = await doors.gatherings(), hidden = await doors.neverSeen().catchError((Object _) => <Hidden>[]);
      final circles = await Future.wait([for (final (group, about) in all) _one(group, about)]);
      if (!mounted) return;
      state = HaraState(stage: HaraStage.inside, me: me, circles: circles, hidden: hidden);
      _listen([for (final c in circles) c.id]);
    } on NotThereYet {
      _seen(false);
      if (mounted) state = const HaraState(stage: HaraStage.away);
    } catch (e) {
      debugPrint('hara: $e');
      if (!mounted) return;
      // what was there stays in sight while the internet is away; but where the
      // server was never seen with its step, the square isn't there to show
      state = state.circles.isNotEmpty ? state : _seen() ? HaraState(stage: HaraStage.offline, me: state.me) : const HaraState(stage: HaraStage.away);
    }
  }

  /// Whether this phone has once reached a server that has the square: kept on
  /// the phone, so that opening ونس without the internet shows no way out to a
  /// square that isn't there yet.
  static const seenKey = 'haraThere';
  bool _seen([bool? now]) {
    if (!Hive.isBoxOpen('settings')) return now ?? false;
    final box = Hive.box('settings');
    if (now != null && box.get(seenKey) != now) box.put(seenKey, now);
    return box.get(seenKey) == true;
  }

  Future<HaraCircle> _one(FamilyGroup group, Gathering about) async {
    final r = await Future.wait([
      people.members(group.id),
      people.requests(group.id).catchError((Object _) => <JoinRequest>[]),
      doors.coming(group.id, about.next(now())).catchError((Object _) => const Coming(0)),
    ]);
    return HaraCircle(group: group, about: about, people: r[0] as List<FamilyMember>, knocks: r[1] as List<JoinRequest>, coming: r[2] as Coming, myId: people.myId);
  }

  void _listen(List<String> ids) {
    for (final gone in _live.keys.where((k) => !ids.contains(k)).toList()) {
      _live.remove(gone)?.cancel();
    }
    for (final id in ids) {
      _live[id] ??= people.changes(id).listen((_) => load());
    }
  }

  /// Runs it, then reads everything again. Null when it worked, or what the
  /// server said.
  Future<String?> _run(Future<Object?> Function() op) async {
    try {
      await op();
      await load();
      return null;
    } catch (e) {
      return e is NotThereYet ? 'not there yet' : '$e';
    }
  }

  Future<String?> agree() => _run(() => doors.enter(_side));
  Future<String?> start({required String kind, required String name, required String displayName, required String avatar, required Gathering g}) =>
      _run(() => doors.start(kind: kind, name: name, displayName: displayName, avatar: avatar, g: g));
  Future<String?> change(String id, Gathering g) => _run(() => doors.change(id, g));
  Future<String?> leave(String id) => _run(() => people.leave(id));
  Future<String?> answer(String id, String user, bool yes) => _run(() => people.answer(id, user, yes));
  Future<String?> keepOut(String id, String user) => _run(() => doors.keepOut(id, user));
  Future<String?> letBack(String id, String user) => _run(() => doors.letBack(id, user));
  Future<String?> neverSee(String id, String user) => _run(() => doors.neverSee(id, user));
  Future<String?> seeAgain(String user) => _run(() => doors.seeAgain(user));
  Future<String?> report(String id, String user, String why, String note) => _run(() => doors.report(id, user, why, note));

  /// Said at once, put back if it didn't arrive.
  Future<String?> sayComing(String id, bool yes) async {
    final c = state.of(id);
    if (c == null) return 'gone';
    void put(Coming v) => state = HaraState(stage: state.stage, me: state.me, hidden: state.hidden, circles: [for (final x in state.circles) x.id == id ? x.copyWith(coming: v) : x]);
    final was = c.coming;
    put(Coming(was.count + (yes ? 1 : 0) - (was.me == true ? 1 : 0), me: yes));
    try {
      final v = await doors.sayComing(id, c.about.next(now()), yes);
      if (mounted) put(v);
      return null;
    } catch (e) {
      if (mounted) put(was);
      return '$e';
    }
  }

  @override
  void dispose() {
    for (final s in _live.values) {
      s.cancel();
    }
    super.dispose();
  }
}

final haraProvider = StateNotifierProvider<HaraNotifier, HaraState>((ref) {
  ref.watch(authUserIdProvider);
  final role = ref.watch(userRoleProvider);
  return HaraNotifier(ref.watch(doorsBackendProvider), ref.watch(familyBackendProvider), grown: role != UserRole.child)..side = role == UserRole.adultFemale ? 'women' : 'men';
});

// --------------------------------------------------------- at my own door

/// Someone at a door I keep.
@immutable
class Knock {
  final FamilyGroup circle;
  final JoinRequest who;
  final String? by; // whose link, when it isn't mine
  final bool mine; // my link
  const Knock(this.circle, this.who, {this.by, this.mine = false});
  String get id => '${circle.id}/${who.userId}';
}

/// Everyone waiting at a door I keep: the family's, the friends', a club's.
final knocksProvider = Provider<List<Knock>>((ref) {
  final out = <Knock>[];
  for (final c in [familyProvider, friendsProvider]) {
    final s = ref.watch(c);
    if (s.family == null || !s.iKeep) continue;
    for (final r in s.requests) {
      out.add(Knock(s.family!, r, mine: r.invitedBy == s.myId, by: s.members.where((m) => m.userId == r.invitedBy).firstOrNull?.name));
    }
  }
  for (final c in ref.watch(haraProvider.select((h) => h.circles))) {
    if (!c.iKeep) continue;
    for (final r in c.knocks) {
      out.add(Knock(c.group, r, mine: r.invitedBy == c.myId, by: c.people.where((m) => m.userId == r.invitedBy).firstOrNull?.name));
    }
  }
  return out;
});

/// Opens the door, or doesn't, whichever circle it is.
Future<String?> answerKnock(WidgetRef ref, Knock k, bool yes) => switch (k.circle.kind) {
      'family' => ref.read(familyProvider.notifier).answer(k.who.userId, yes),
      'friends' => ref.read(friendsProvider.notifier).answer(k.who.userId, yes),
      _ => ref.read(haraProvider.notifier).answer(k.circle.id, k.who.userId, yes),
    };

/// Everything at the doors, read again: on coming back to the app.
void lookAtTheDoors(WidgetRef ref) {
  ref.read(familyProvider.notifier).load();
  ref.read(friendsProvider.notifier).load();
  ref.read(haraProvider.notifier).load();
}

/// The name and the face I go out with, before anyone asks.
final haraNameProvider = Provider<String>((ref) => ref.watch(companionPrefsProvider).name.trim());
final haraAvatarProvider = Provider<String>((ref) => ref.watch(userRoleProvider) == UserRole.adultFemale ? '🧕' : '🧔');

/// A knock told outside the app was touched: which door, and whether someone is
/// at mine, or I was let in at theirs. Whoever opens it clears it.
final knockOpensProvider = StateProvider<(String kind, bool knock)?>((ref) => null);
