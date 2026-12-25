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
  ('child', '🧒'),
  ('cousin', '🙂'),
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
  const Relative({required this.id, required this.name, required this.relation, this.passedAway = false});

  String get emoji => passedAway ? '🤍' : relationEmoji(relation);

  Relative copyWith({String? name, String? relation, bool? passedAway}) =>
      Relative(id: id, name: name ?? this.name, relation: relation ?? this.relation, passedAway: passedAway ?? this.passedAway);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'relation': relation, 'passedAway': passedAway};
  factory Relative.fromJson(Map<String, dynamic> j) => Relative(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        relation: j['relation'] as String? ?? 'otherRelative',
        passedAway: j['passedAway'] as bool? ?? false,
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
    // lastContact scans every recorded day, so resolve it once per
    // relative instead of twice per sort comparison. Same keys, same
    // order, same result.
    final lastById = {for (final r in alive) r.id: lastContact(r.id) ?? ''};
    alive.sort((a, b) => lastById[a.id]!.compareTo(lastById[b.id]!));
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

  void add(String name, String relation, {bool passedAway = false}) {
    final r = Relative(id: 'r${DateTime.now().microsecondsSinceEpoch}', name: name.trim(), relation: relation, passedAway: passedAway);
    save(state._with(people: [...state.people, r]));
  }

  void update(Relative r) => save(state._with(people: [for (final p in state.people) p.id == r.id ? r : p]));

  void remove(String id) {
    save(state._with(
      people: state.people.where((p) => p.id != id).toList(),
      plan: {for (final e in state.plan.entries) e.key: e.value.where((x) => x != id).toList()},
    ));
  }

  /// Undo a delete: same person, and back on the plan days they were on.
  void restore(Relative r, {List<String> planDays = const []}) {
    if (state.people.any((p) => p.id == r.id)) return;
    save(state._with(
      people: [...state.people, r],
      plan: {
        for (final e in state.plan.entries)
          e.key: planDays.contains(e.key) && !e.value.contains(r.id) ? [...e.value, r.id] : e.value,
        for (final d in planDays)
          if (!state.plan.containsKey(d)) d: [r.id],
      },
    ));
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
