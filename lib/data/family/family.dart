import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../docs/synced_doc.dart';

/// A circle: the family, or the friends one keeps close ("صحبتي").
class FamilyGroup {
  final String id, name, code;
  final String kind; // 'family' or 'friends'; out in the square, 'club' or 'mosque'
  final String? createdBy;
  const FamilyGroup({required this.id, required this.name, required this.code, this.kind = 'family', this.createdBy});
}

/// Someone who used an invite and waits for the circle's keeper to say yes.
class JoinRequest {
  final String userId, name, avatar;
  final String? invitedBy; // whose link they came with, where the server says
  const JoinRequest({required this.userId, required this.name, required this.avatar, this.invitedBy});
}

/// What came of using an invite.
enum JoinStatus { asked, already, notFound, oldCode, tooMany, busy, full, rules, otherSide, held }

class JoinAnswer {
  final JoinStatus status;
  final String? name, kind;
  const JoinAnswer(this.status, {this.name, this.kind});
  bool get ok => status == JoinStatus.asked || status == JoinStatus.already;

  static JoinAnswer from(Map r) => JoinAnswer(
        switch (r['status']) {
          'asked' => JoinStatus.asked,
          'already' => JoinStatus.already,
          'old_code' => JoinStatus.oldCode,
          'too_many' => JoinStatus.tooMany,
          'busy' => JoinStatus.busy,
          'full' => JoinStatus.full,
          'rules' => JoinStatus.rules,
          'other_side' => JoinStatus.otherSide,
          'held' => JoinStatus.held,
          _ => JoinStatus.notFound,
        },
        name: r['name'] as String?,
        kind: r['kind'] as String?,
      );
}

/// An invite as people type or paste it: sixteen letters, maybe inside a
/// whole message, maybe with dashes or spaces. Null when there is none.
String? inviteIn(String text) {
  final m = RegExp(r'([A-HJ-NP-Z2-9]{4})[-\s]?([A-HJ-NP-Z2-9]{4})[-\s]?([A-HJ-NP-Z2-9]{4})[-\s]?([A-HJ-NP-Z2-9]{4})')
      .firstMatch(text.toUpperCase());
  return m == null ? null : '${m[1]}-${m[2]}-${m[3]}-${m[4]}';
}

/// One of the thirty parts of a khatma read together: who took it, and whether
/// it is read.
class KhatmaPart {
  final int juz;
  final String taker;
  final bool done;
  const KhatmaPart({required this.juz, required this.taker, this.done = false});
}

/// A khatma the circle reads together, one part each.
class SharedKhatma {
  final int round; // the first is 1; each finished one starts the next
  final Map<int, KhatmaPart> parts; // juz → who has it
  const SharedKhatma({this.round = 1, this.parts = const {}});

  int get read => parts.values.where((p) => p.done).length;
  bool get finished => read == 30;
  KhatmaPart? of(int juz) => parts[juz];
  List<int> takenBy(String user) => [for (final p in parts.values) if (p.taker == user) p.juz]..sort();
}

class FamilyMember {
  final String userId, name, avatar;
  const FamilyMember({required this.userId, required this.name, required this.avatar});
}

/// What a member shares about today: exactly what the page promises, the day's
/// share and its prayers. How they feel and what they read stay with them.
class MemberDay {
  final int percent, fard;
  const MemberDay({this.percent = 0, this.fard = 0});
}

class Cheer {
  final String id, fromUser, toUser, emoji, message;
  final bool seen;
  final DateTime at;
  const Cheer({
    required this.id,
    required this.fromUser,
    required this.toUser,
    required this.emoji,
    required this.message,
    required this.seen,
    required this.at,
  });
}

/// Where family data lives. Supabase in the app; in memory for previews/tests.
abstract class FamilyBackend {
  String? get myId;
  Future<FamilyGroup?> myFamily({String kind = 'family'});
  Future<List<FamilyMember>> members(String familyId);
  Future<Map<String, MemberDay>> statusOn(String familyId, String day);
  Future<List<Cheer>> inbox(String familyId);
  Future<FamilyGroup> create(String name, String displayName, String avatar, {String kind = 'family'});
  /// Uses an invite: asks the circle's keeper to let you in.
  Future<JoinAnswer> ask(String code, String displayName, String avatar);
  /// A new invite for one person, good for a day.
  Future<String> makeInvite(String familyId);
  /// Who waits to be let in (only the keeper sees them).
  Future<List<JoinRequest>> requests(String familyId);
  /// Whether you asked to join a circle and still wait.
  Future<bool> waiting();
  Future<void> answer(String familyId, String userId, bool yes);
  Future<void> remove(String familyId, String userId);
  Future<void> leave(String familyId);
  Future<void> publish(String familyId, String day, MemberDay d);
  Future<void> cheer(String familyId, String toUser, String emoji, String message);
  Future<void> markSeen(List<String> ids);
  Future<SharedKhatma> khatma(String familyId);
  Future<void> takePart(String familyId, int round, int juz);
  Future<void> dropPart(String familyId, int round, int juz);
  Future<void> markPart(String familyId, int round, int juz, bool done);
  Stream<void> changes(String familyId) => const Stream.empty();
}

class SupabaseFamilyBackend extends FamilyBackend {
  SupabaseClient? get _c {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  SupabaseClient get _client => _c!;

  @override
  String? get myId => _c?.auth.currentUser?.id;

  FamilyGroup _family(Map row) => FamilyGroup(
      id: row['id'] as String,
      name: row['name'] as String,
      code: row['code'] as String? ?? '',
      kind: row['kind'] as String? ?? 'family',
      createdBy: row['created_by'] as String?);

  @override
  Future<FamilyGroup?> myFamily({String kind = 'family'}) async {
    final uid = myId;
    if (uid == null) return null;
    final rows = await _client
        .from('family_members')
        .select('joined_at, families!inner(id, name, code, kind, created_by)')
        .eq('user_id', uid)
        .eq('families.kind', kind)
        .order('joined_at')
        .limit(1);
    if (rows.isEmpty || rows.first['families'] == null) return null;
    return _family(rows.first['families'] as Map);
  }

  @override
  Future<List<FamilyMember>> members(String familyId) async {
    final rows = await _client.from('family_members').select().eq('family_id', familyId).order('joined_at');
    return [
      for (final r in rows)
        FamilyMember(userId: r['user_id'] as String, name: r['display_name'] as String, avatar: r['avatar'] as String? ?? '🙂'),
    ];
  }

  @override
  Future<Map<String, MemberDay>> statusOn(String familyId, String day) async {
    final rows = await _client.from('family_status').select('user_id, percent, fard').eq('family_id', familyId).eq('day', day);
    return {
      for (final r in rows)
        r['user_id'] as String: MemberDay(
          percent: r['percent'] as int? ?? 0,
          fard: r['fard'] as int? ?? 0,
        ),
    };
  }

  @override
  Future<List<Cheer>> inbox(String familyId) async {
    final uid = myId;
    if (uid == null) return [];
    final rows = await _client
        .from('cheers')
        .select()
        .eq('family_id', familyId)
        .eq('to_user', uid)
        .order('created_at', ascending: false)
        .limit(20);
    return [
      for (final r in rows)
        Cheer(
          id: r['id'] as String,
          fromUser: r['from_user'] as String,
          toUser: r['to_user'] as String,
          emoji: r['emoji'] as String,
          message: r['message'] as String? ?? '',
          seen: r['seen'] as bool? ?? false,
          at: DateTime.tryParse(r['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
        ),
    ];
  }

  @override
  Future<FamilyGroup> create(String name, String displayName, String avatar, {String kind = 'family'}) async {
    final r = kind == 'family'
        ? await _client.rpc('create_family', params: {'p_name': name, 'p_display_name': displayName, 'p_avatar': avatar})
        : await _client.rpc('create_circle', params: {'p_name': name, 'p_display_name': displayName, 'p_avatar': avatar, 'p_kind': kind});
    return _family(r as Map);
  }

  @override
  Future<JoinAnswer> ask(String code, String displayName, String avatar) async {
    final r = await _client.rpc('ask_to_join_circle', params: {'p_code': code, 'p_display_name': displayName, 'p_avatar': avatar});
    return JoinAnswer.from(r as Map);
  }

  @override
  Future<String> makeInvite(String familyId) async => await _client.rpc('make_circle_invite', params: {'p_family': familyId}) as String;

  @override
  Future<List<JoinRequest>> requests(String familyId) async {
    final rows = await _client.from('circle_requests').select().eq('family_id', familyId).order('asked_at');
    return [
      for (final r in rows)
        if (r['user_id'] != myId) JoinRequest(userId: r['user_id'] as String, name: r['display_name'] as String, avatar: r['avatar'] as String? ?? '🙂', invitedBy: r['invited_by'] as String?),
    ];
  }

  @override
  Future<bool> waiting() async {
    final uid = myId;
    if (uid == null) return false;
    final rows = await _client.from('circle_requests').select('family_id').eq('user_id', uid).limit(1);
    return rows.isNotEmpty;
  }

  @override
  Future<void> answer(String familyId, String userId, bool yes) =>
      _client.rpc('answer_circle_request', params: {'p_family': familyId, 'p_user': userId, 'p_yes': yes});

  @override
  Future<void> remove(String familyId, String userId) => _client.rpc('remove_circle_member', params: {'p_family': familyId, 'p_user': userId});

  @override
  Future<void> leave(String familyId) async {
    await _client.from('family_members').delete().eq('family_id', familyId).eq('user_id', myId!);
  }

  @override
  Future<void> publish(String familyId, String day, MemberDay d) async {
    await _client.from('family_status').upsert({
      'family_id': familyId,
      'user_id': myId,
      'day': day,
      'percent': d.percent.clamp(0, 100),
      'fard': d.fard.clamp(0, 5),
      // emptied, in case an older version of the app had sent them today
      'quran_pages': 0,
      'mood': null,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'family_id,user_id,day');
  }

  @override
  Future<void> cheer(String familyId, String toUser, String emoji, String message) async {
    await _client.from('cheers').insert({'family_id': familyId, 'to_user': toUser, 'emoji': emoji, 'message': message});
  }

  @override
  Future<void> markSeen(List<String> ids) async {
    if (ids.isEmpty) return;
    await _client.from('cheers').update({'seen': true}).inFilter('id', ids);
  }

  @override
  Future<SharedKhatma> khatma(String familyId) async {
    final rows = await _client.from('family_khatma').select().eq('family_id', familyId).order('round', ascending: false).limit(60);
    if (rows.isEmpty) return const SharedKhatma();
    final round = rows.first['round'] as int;
    return SharedKhatma(round: round, parts: {
      for (final r in rows)
        if (r['round'] == round) r['juz'] as int: KhatmaPart(juz: r['juz'] as int, taker: r['user_id'] as String, done: r['done_at'] != null),
    });
  }

  @override
  Future<void> takePart(String familyId, int round, int juz) async {
    await _client.from('family_khatma').insert({'family_id': familyId, 'round': round, 'juz': juz});
  }

  @override
  Future<void> dropPart(String familyId, int round, int juz) async {
    await _client.from('family_khatma').delete().eq('family_id', familyId).eq('round', round).eq('juz', juz).eq('user_id', myId!);
  }

  @override
  Future<void> markPart(String familyId, int round, int juz, bool done) async {
    await _client
        .from('family_khatma')
        .update({'done_at': done ? DateTime.now().toUtc().toIso8601String() : null})
        .eq('family_id', familyId)
        .eq('round', round)
        .eq('juz', juz)
        .eq('user_id', myId!);
  }

  @override
  Stream<void> changes(String familyId) {
    final c = _c;
    if (c == null) return const Stream.empty();
    late final RealtimeChannel ch;
    final out = StreamController<void>(onCancel: () => c.removeChannel(ch));
    ch = c
        .channel('family-$familyId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'family_status',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'family_id', value: familyId),
          callback: (_) => out.add(null),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'cheers',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'to_user', value: myId ?? ''),
          callback: (_) => out.add(null),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'family_khatma',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'family_id', value: familyId),
          callback: (_) => out.add(null),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'circle_requests',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'family_id', value: familyId),
          callback: (_) => out.add(null),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'family_members',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'family_id', value: familyId),
          callback: (_) => out.add(null),
        )
        .subscribe();
    return out.stream;
  }
}

/// In-memory family, used by the preview build and tests.
class MemoryFamilyBackend extends FamilyBackend {
  @override
  final String? myId;
  FamilyGroup? family;
  SharedKhatma shared = const SharedKhatma();
  final List<FamilyMember> people;
  final Map<String, Map<String, MemberDay>> status; // day → user → status
  final List<Cheer> cheers;
  final List<JoinRequest> asks = [];
  final Set<String> invites = {};
  final Map<String, List<FamilyMember>> elsewhere = {}; // other circles' people, by circle
  final Map<String, List<JoinRequest>> asksAt = {};
  bool asked = false;

  MemoryFamilyBackend({this.myId = 'me', this.family, List<FamilyMember>? people, Map<String, Map<String, MemberDay>>? status, List<Cheer>? cheers})
      : people = people ?? [],
        status = status ?? {},
        cheers = cheers ?? [];

  @override
  Future<FamilyGroup?> myFamily({String kind = 'family'}) async => family?.kind == kind ? family : null;
  @override
  Future<List<FamilyMember>> members(String familyId) async => List.of(elsewhere[familyId] ?? people);
  @override
  Future<Map<String, MemberDay>> statusOn(String familyId, String day) async => Map.of(status[day] ?? {});
  @override
  Future<List<Cheer>> inbox(String familyId) async => cheers.where((c) => c.toUser == myId).toList().reversed.toList();

  @override
  Future<FamilyGroup> create(String name, String displayName, String avatar, {String kind = 'family'}) async {
    family = FamilyGroup(id: 'f1', name: name, code: 'A1B2C3', kind: kind, createdBy: myId);
    people
      ..clear()
      ..add(FamilyMember(userId: myId!, name: displayName, avatar: avatar));
    return family!;
  }

  @override
  Future<JoinAnswer> ask(String code, String displayName, String avatar) async {
    final c = inviteIn(code);
    if (c == null || !invites.remove(c)) {
      return JoinAnswer(code.trim().toUpperCase() == 'A1B2C3' ? JoinStatus.oldCode : JoinStatus.notFound);
    }
    asked = true;
    return JoinAnswer(JoinStatus.asked, name: family?.name ?? 'Family', kind: family?.kind ?? 'family');
  }

  @override
  Future<String> makeInvite(String familyId) async {
    const made = ['K7QM-PXRW-9DHT-4NAB', 'M3VC-ZE8L-QY2F-6GJS', 'T9WB-H4RN-XK7P-2CUD'];
    final c = made[invites.length % made.length];
    invites.add(c);
    return c;
  }

  @override
  Future<List<JoinRequest>> requests(String familyId) async => List.of(asksAt[familyId] ?? (elsewhere.containsKey(familyId) ? const [] : asks));

  @override
  Future<bool> waiting() async => asked;

  @override
  Future<void> answer(String familyId, String userId, bool yes) async {
    final all = asksAt[familyId] ?? asks, r = all.firstWhere((a) => a.userId == userId);
    all.remove(r);
    if (yes) (elsewhere[familyId] ?? people).add(FamilyMember(userId: r.userId, name: r.name, avatar: r.avatar));
  }

  @override
  Future<void> remove(String familyId, String userId) async => people.removeWhere((p) => p.userId == userId);

  @override
  Future<void> leave(String familyId) async {
    people.removeWhere((p) => p.userId == myId);
    family = null;
  }

  @override
  Future<void> publish(String familyId, String day, MemberDay d) async => (status[day] ??= {})[myId!] = d;

  @override
  Future<void> cheer(String familyId, String toUser, String emoji, String message) async => cheers.add(Cheer(
        id: 'c${cheers.length}',
        fromUser: myId!,
        toUser: toUser,
        emoji: emoji,
        message: message,
        seen: false,
        at: DateTime.now(),
      ));

  @override
  Future<SharedKhatma> khatma(String familyId) async => shared;

  @override
  Future<void> takePart(String familyId, int round, int juz) async {
    final now = round == shared.round ? shared.parts : const <int, KhatmaPart>{};
    if (now.containsKey(juz)) throw Exception('part taken');
    shared = SharedKhatma(round: round, parts: {...now, juz: KhatmaPart(juz: juz, taker: myId!)});
  }

  @override
  Future<void> dropPart(String familyId, int round, int juz) async {
    final p = shared.parts[juz];
    if (p == null || p.taker != myId || p.done) return; // a part read is kept
    shared = SharedKhatma(round: shared.round, parts: {...shared.parts}..remove(juz));
  }

  @override
  Future<void> markPart(String familyId, int round, int juz, bool done) async {
    final p = shared.parts[juz];
    if (p == null || p.taker != myId) return;
    shared = SharedKhatma(round: shared.round, parts: {...shared.parts, juz: KhatmaPart(juz: juz, taker: p.taker, done: done)});
  }

  @override
  Future<void> markSeen(List<String> ids) async {
    for (var i = 0; i < cheers.length; i++) {
      final c = cheers[i];
      if (ids.contains(c.id)) {
        cheers[i] = Cheer(id: c.id, fromUser: c.fromUser, toUser: c.toUser, emoji: c.emoji, message: c.message, seen: true, at: c.at);
      }
    }
  }
}

class FamilyState {
  final bool loading;
  final bool signedIn;
  final FamilyGroup? family;
  final List<FamilyMember> members;
  final Map<String, MemberDay> today;
  final List<Cheer> inbox;
  final String? error;
  final String? myId;
  final SharedKhatma khatma;
  final List<JoinRequest> requests;
  final bool waiting; // asked to join somewhere, not let in yet

  const FamilyState({
    this.loading = false,
    this.signedIn = false,
    this.family,
    this.members = const [],
    this.today = const {},
    this.inbox = const [],
    this.error,
    this.myId,
    this.khatma = const SharedKhatma(),
    this.requests = const [],
    this.waiting = false,
  });

  /// Who lets people in and can take them out: whoever made the circle while
  /// they are in it, otherwise whoever joined first (as on the server).
  String? get keeper {
    final maker = family?.createdBy;
    if (maker != null && members.any((m) => m.userId == maker)) return maker;
    return members.isEmpty ? null : members.first.userId;
  }

  bool get iKeep => myId != null && keeper == myId;

  int get unseen => inbox.where((c) => !c.seen).length;
  String nameOf(String userId) =>
      members.firstWhere((m) => m.userId == userId, orElse: () => const FamilyMember(userId: '', name: '…', avatar: '🙂')).name;
  String avatarOf(String userId) =>
      members.firstWhere((m) => m.userId == userId, orElse: () => const FamilyMember(userId: '', name: '…', avatar: '🙂')).avatar;
}

class FamilyGroupNotifier extends StateNotifier<FamilyState> {
  final FamilyBackend backend;
  final String kind;
  StreamSubscription<void>? _live;
  Timer? _publishTimer;
  MemberDay? _lastPublished;

  FamilyGroupNotifier(this.backend, {this.kind = 'family'}) : super(const FamilyState(loading: true)) {
    load();
  }

  /// Starts from a known state without loading (tests, previews).
  @visibleForTesting
  FamilyGroupNotifier.seeded(this.backend, FamilyState initial, {this.kind = 'family'}) : super(initial);

  String get _today => dayKey(DateTime.now());

  Future<void> load() async {
    final me = backend.myId;
    if (me == null) {
      state = const FamilyState(signedIn: false);
      return;
    }
    try {
      final fam = await backend.myFamily(kind: kind);
      if (fam == null) {
        final waiting = await backend.waiting().catchError((Object _) => false);
        if (!mounted) return;
        state = FamilyState(signedIn: true, myId: me, waiting: waiting);
        return;
      }
      final results = await Future.wait([
        backend.members(fam.id),
        backend.statusOn(fam.id, _today),
        backend.inbox(fam.id),
        // a circle made before the khatma came reads as one not started
        backend.khatma(fam.id).catchError((Object _) => const SharedKhatma()),
        backend.requests(fam.id).catchError((Object _) => <JoinRequest>[]),
      ]);
      if (!mounted) return;
      state = FamilyState(
        signedIn: true,
        myId: me,
        family: fam,
        members: results[0] as List<FamilyMember>,
        today: results[1] as Map<String, MemberDay>,
        inbox: results[2] as List<Cheer>,
        khatma: results[3] as SharedKhatma,
        requests: results[4] as List<JoinRequest>,
      );
      _live ??= backend.changes(fam.id).listen((_) => load());
    } catch (e) {
      debugPrint('family load failed: $e');
      if (mounted) state = FamilyState(signedIn: true, myId: me, family: state.family, members: state.members, error: '$e');
    }
  }

  Future<String?> create(String name, String displayName, String avatar) => _run(() => backend.create(name, displayName, avatar, kind: kind));
  /// Uses an invite. Throws when offline; otherwise says what came of it.
  Future<JoinAnswer> ask(String code, String displayName, String avatar) async {
    final a = await backend.ask(code, displayName, avatar);
    await load();
    return a;
  }

  Future<String> makeInvite() => backend.makeInvite(state.family!.id);
  Future<String?> answer(String userId, bool yes) => _run(() => backend.answer(state.family!.id, userId, yes));
  Future<String?> remove(String userId) => _run(() => backend.remove(state.family!.id, userId));

  Future<String?> leave() async {
    final f = state.family;
    if (f == null) return null;
    await _live?.cancel();
    _live = null;
    return _run(() => backend.leave(f.id));
  }

  /// Returns null on success, or an error message.
  Future<String?> _run(Future<Object?> Function() op) async {
    try {
      await op();
      await load();
      return null;
    } catch (e) {
      return '$e';
    }
  }

  Future<String?> cheer(String toUser, String emoji, String message) async {
    final f = state.family;
    if (f == null) return 'no family';
    try {
      await backend.cheer(f.id, toUser, emoji, message);
      return null;
    } catch (e) {
      return '$e';
    }
  }

  /// Takes a part of the khatma: the one asked for, or the first nobody has.
  /// Once all thirty are read, taking a part starts the next khatma.
  Future<String?> takePart(int juz) {
    final f = state.family, k = state.khatma;
    if (f == null) return Future.value('no family');
    return _run(() => backend.takePart(f.id, k.finished ? k.round + 1 : k.round, juz));
  }

  Future<String?> dropPart(int juz) {
    final f = state.family;
    if (f == null) return Future.value('no family');
    return _run(() => backend.dropPart(f.id, state.khatma.round, juz));
  }

  Future<String?> markPart(int juz, bool done) {
    final f = state.family;
    if (f == null) return Future.value('no family');
    return _run(() => backend.markPart(f.id, state.khatma.round, juz, done));
  }

  /// One of what was sent you has been taken.
  Future<void> seen(String id) => _run(() => backend.markSeen([id]));

  Future<void> markAllSeen() async {
    final ids = state.inbox.where((c) => !c.seen).map((c) => c.id).toList();
    if (ids.isEmpty) return;
    try {
      await backend.markSeen(ids);
      await load();
    } catch (e) {
      debugPrint('markSeen failed: $e');
    }
  }

  /// Shares today's numbers with the family (debounced; skipped if unchanged).
  void publishToday(MemberDay d) {
    final f = state.family;
    if (f == null) return;
    final last = _lastPublished;
    if (last != null && last.percent == d.percent && last.fard == d.fard) {
      return;
    }
    _publishTimer?.cancel();
    _publishTimer = Timer(const Duration(seconds: 4), () async {
      try {
        await backend.publish(f.id, _today, d);
        _lastPublished = d;
        if (mounted) state = FamilyState(
          signedIn: state.signedIn,
          myId: state.myId,
          family: state.family,
          members: state.members,
          today: {...state.today, if (state.myId != null) state.myId!: d},
          inbox: state.inbox,
          khatma: state.khatma,
          requests: state.requests,
          waiting: state.waiting,
        );
      } catch (e) {
        debugPrint('family publish failed: $e');
      }
    });
  }

  @override
  void dispose() {
    _live?.cancel();
    _publishTimer?.cancel();
    super.dispose();
  }
}

/// Swap for [MemoryFamilyBackend] in previews and tests.
final familyBackendProvider = Provider<FamilyBackend>((ref) => SupabaseFamilyBackend());

final familyProvider = StateNotifierProvider<FamilyGroupNotifier, FamilyState>((ref) {
  ref.watch(authUserIdProvider);
  return FamilyGroupNotifier(ref.watch(familyBackendProvider));
});

/// The friends one keeps close, a circle like the family ("صحبتي").
final friendsProvider = StateNotifierProvider<FamilyGroupNotifier, FamilyState>((ref) {
  ref.watch(authUserIdProvider);
  return FamilyGroupNotifier(ref.watch(familyBackendProvider), kind: 'friends');
});
