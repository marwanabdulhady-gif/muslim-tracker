import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'synced_doc.dart';

/// Relation presets (emoji + l10n key). "other" lets the user type anything.
const relations = [
  ('mother', '👩'),
  ('father', '👨'),
  ('grandmother', '👵'),
  ('grandfather', '👴'),
  ('sister', '👧'),
  ('brother', '👦'),
  ('maternalAunt', '🧕'),
  ('paternalAunt', '🧕'),
  ('maternalUncle', '🧔'),
  ('paternalUncle', '🧔'),
  ('spouse', '❤️'),
  ('child', '🧒'),
  ('cousin', '🙂'),
  ('brotherChild', '🧒'),
  ('sisterChild', '🧒'),
  ('grandchild', '🧒'),
  ('otherRelative', '💞'),
];

String relationEmoji(String relation) => relations.firstWhere((r) => r.$1 == relation, orElse: () => ('', '💞')).$2;

/// How you kept the tie today.
enum TieWay { call, visit, message, duaa }

const tieWayEmoji = {TieWay.call: '📞', TieWay.visit: '🏠', TieWay.message: '💬', TieWay.duaa: '🤲'};

class Relative {
  final String id;
  final String name;
  final String relation; // key from [relations]
  final bool passedAway; // only remembered in duaa, never in call reminders
  final String look; // a CoachLook, or empty for the one that fits the relation
  final int ink; // their colour; -1 gives them one
  final bool her; // for relations that don't tell

  /// Where they stand in the family, when it's known. A cousin: the relation of
  /// the aunt or uncle whose child they are. A grandparent: 'father' or
  /// 'mother', whose parent they are. [of] is that aunt, brother or child
  /// themselves, when they are among the people.
  final String side, of;
  const Relative({required this.id, required this.name, required this.relation, this.passedAway = false, this.look = '', this.ink = -1, this.her = false, this.side = '', this.of = ''});

  String get emoji => passedAway ? '🤍' : relationEmoji(relation);

  Relative copyWith({String? name, String? relation, bool? passedAway, String? look, int? ink, bool? her, String? side, String? of}) => Relative(
        id: id,
        name: name ?? this.name,
        relation: relation ?? this.relation,
        passedAway: passedAway ?? this.passedAway,
        look: look ?? this.look,
        ink: ink ?? this.ink,
        her: her ?? this.her,
        // another relation stands somewhere else
        side: side ?? (relation == null || relation == this.relation ? this.side : ''),
        of: of ?? (relation == null || relation == this.relation ? this.of : ''),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'relation': relation,
        'passedAway': passedAway,
        if (look.isNotEmpty) 'look': look,
        if (ink >= 0) 'ink': ink,
        if (her) 'her': her,
        if (side.isNotEmpty) 'side': side,
        if (of.isNotEmpty) 'of': of,
      };
  factory Relative.fromJson(Map<String, dynamic> j) => Relative(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        relation: j['relation'] as String? ?? 'otherRelative',
        passedAway: j['passedAway'] as bool? ?? false,
        look: j['look'] as String? ?? '',
        ink: j['ink'] as int? ?? -1,
        her: j['her'] as bool? ?? false,
        side: j['side'] as String? ?? '',
        of: j['of'] as String? ?? '',
      );
}

class RelativesDoc {
  final List<Relative> people;
  final Map<String, List<String>> plan; // day → relative ids you mean to reach
  final Map<String, Map<String, String>> done; // day → relative id → TieWay.name

  const RelativesDoc({this.people = const [], this.plan = const {}, this.done = const {}});

  List<Relative> get living => people.where((p) => !p.passedAway).toList();
  List<Relative> get remembered => people.where((p) => p.passedAway).toList();
  Relative? byId(String id) {
    for (final p in people) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<String> planOn(String day) => plan[day] ?? const [];
  Map<String, String> doneOn(String day) => done[day] ?? const {};

  /// Last day each relative was reached (null if never).
  String? lastContact(String id) {
    String? last;
    done.forEach((day, m) {
      if (m.containsKey(id) && m[id] != TieWay.duaa.name && (last == null || day.compareTo(last!) > 0)) last = day;
    });
    return last;
  }

  /// Reached before, but not for two weeks: they'd love to hear from you.
  bool misses(String id, String day) {
    final last = lastContact(id);
    return last != null && DateTime.parse(day).difference(DateTime.parse(last)).inDays >= 14;
  }

  /// Who to nudge about on [day]: someone planned but not reached yet,
  /// otherwise the living relative you haven't reached for longest.
  Relative? whoToNudge(String day) {
    final reached = doneOn(day);
    for (final id in planOn(day)) {
      final r = byId(id);
      if (r != null && !r.passedAway && !reached.containsKey(id)) return r;
    }
    final alive = living;
    if (alive.isEmpty) return null;
    alive.sort((a, b) => (lastContact(a.id) ?? '').compareTo(lastContact(b.id) ?? ''));
    return alive.first;
  }

  Map<String, dynamic> toJson() => {
        'people': [for (final p in people) p.toJson()],
        'plan': plan,
        'done': done,
      };

  factory RelativesDoc.fromJson(Map<String, dynamic> j) => RelativesDoc(
        people: [for (final p in (j['people'] as List? ?? [])) Relative.fromJson(Map<String, dynamic>.from(p as Map))],
        plan: {for (final e in (j['plan'] as Map? ?? {}).entries) e.key as String: List<String>.from(e.value as List)},
        done: {for (final e in (j['done'] as Map? ?? {}).entries) e.key as String: Map<String, String>.from(e.value as Map)},
      );

  RelativesDoc _with({List<Relative>? people, Map<String, List<String>>? plan, Map<String, Map<String, String>>? done}) =>
      RelativesDoc(people: people ?? this.people, plan: plan ?? this.plan, done: done ?? this.done);
}

class RelativesNotifier extends SyncedDocNotifier<RelativesDoc> {
  RelativesNotifier() : super('relatives', const RelativesDoc());

  @override
  RelativesDoc decode(Map<String, dynamic> json) => RelativesDoc.fromJson(json);

  @override
  Map<String, dynamic> encode(RelativesDoc value) => value.toJson();

  void add(String name, String relation, {bool passedAway = false, String look = '', int ink = -1, bool her = false, String side = '', String of = ''}) {
    final r = Relative(
        id: 'r${DateTime.now().microsecondsSinceEpoch}', name: name.trim(), relation: relation, passedAway: passedAway, look: look, ink: ink, her: her, side: side, of: of);
    save(state._with(people: [...state.people, r]));
  }

  void update(Relative r) => save(state._with(people: [for (final p in state.people) p.id == r.id ? r : p]));

  /// What comes back undoes it, with the days they were planned for.
  void Function() remove(String id) {
    final at = state.people.indexWhere((p) => p.id == id);
    if (at < 0) return () {};
    final gone = state.people[at];
    final planned = [for (final e in state.plan.entries) if (e.value.contains(id)) e.key];
    save(state._with(
      people: state.people.where((p) => p.id != id).toList(),
      plan: {for (final e in state.plan.entries) e.key: e.value.where((x) => x != id).toList()},
    ));
    return () {
      if (!mounted || state.byId(id) != null) return;
      save(state._with(
        people: putAt(state.people, at, gone),
        plan: {...state.plan, for (final d in planned) d: [...state.planOn(d), id]},
      ));
    };
  }

  /// Adds/removes someone from today's "who will I reach" list.
  void togglePlan(String day, String id) {
    final list = [...state.planOn(day)];
    list.contains(id) ? list.remove(id) : list.add(id);
    save(state._with(plan: {...state.plan, day: list}));
  }

  /// Records (or clears, when the same way is tapped again) how you reached someone.
  void mark(String day, String id, TieWay? way) {
    final m = {...state.doneOn(day)};
    if (way == null || m[id] == way.name) {
      m.remove(id);
    } else {
      m[id] = way.name;
    }
    save(state._with(done: {...state.done, day: m}));
  }
}

final relativesProvider = StateNotifierProvider<RelativesNotifier, RelativesDoc>((ref) {
  ref.watch(authUserIdProvider);
  return RelativesNotifier();
});
