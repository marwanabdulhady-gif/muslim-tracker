import '../data/docs/kid_room.dart';
import '../data/docs/relatives.dart';
import 'companion.dart' show Say;
import 'family_look.dart';

/// Someone on the tree. [person] is null for the one whose «أهلي» it is, for a
/// child who isn't written there, and for whoever joins two others but hasn't
/// been added yet.
class Kin {
  final String id;
  final bool her;
  final Relative? person;
  String? father, mother, spouse;
  Kin(this.id, this.her, [this.person]);

  bool get known => person != null || id == FamilyTree.me || id == FamilyTree.kid;
}

/// How the people of «أهلي» stand to one another, worked out from the one word
/// said about each of them. From it comes what anyone here calls anyone else.
class FamilyTree {
  static const me = 'me', kid = 'kid';

  /// Whoever joins two others without having been added is called by their
  /// place: 'v:father', 'v:mother', 'v:father.father'.
  static const _dad = 'v:father', _mum = 'v:mother';

  final Map<String, Kin> all = {};
  final List<Relative> loose = []; // whose place isn't known yet

  /// [her]: the one whose people these are is a woman.
  FamilyTree(List<Relative> people, {required bool her, KidRoomDoc? kidRoom}) {
    Kin add(String id, bool her, [Relative? p]) => all.putIfAbsent(id, () => Kin(id, her, p));
    final self = add(me, her);
    Relative? first(String relation) => people.where((p) => p.relation == relation).firstOrNull;
    for (final p in people) {
      add(p.id, isHer(p), p);
    }
    final dad = first('father')?.id ?? add(_dad, false).id, mum = first('mother')?.id ?? add(_mum, true).id;
    self
      ..father = dad
      ..mother = mum;
    all[dad]!.spouse = mum;
    all[mum]!.spouse = dad;
    final mate = first('spouse')?.id ?? 'v:spouse';
    void wed() {
      if (self.spouse != null) return;
      add(mate, !her).spouse = me;
      self.spouse = mate;
    }

    if (first('spouse') != null) wed();

    // the four grandparents, each couple in its own house
    String elder(String of, bool her) {
      final child = all[of == 'father' ? dad : mum]!, id = her ? child.mother : child.father;
      if (id != null) return id;
      final found = people.where((p) => p.relation == (her ? 'grandmother' : 'grandfather') && p.side == of).firstOrNull;
      final made = found?.id ?? add('v:$of.${her ? 'mother' : 'father'}', her).id;
      her ? child.mother = made : child.father = made;
      final f = child.father, m = child.mother;
      if (f != null && m != null) {
        all[f]!.spouse = m;
        all[m]!.spouse = f;
      }
      return made;
    }

    void under(Kin k, String of) => k
      ..father = elder(of, false)
      ..mother = elder(of, true);

    void childOf(Kin k, String parent) {
      final p = all[parent]!, other = p.spouse;
      p.her ? k.mother = parent : k.father = parent;
      if (other != null) p.her ? k.father = other : k.mother = other;
    }

    /// The aunt, brother or child [p] comes through: the one that was named, or
    /// a place kept for one who hasn't been added.
    String through(Relative p, String relation) {
      final named = people.where((x) => x.id == p.of && x.id != p.id && x.relation == relation).firstOrNull;
      if (named != null) return named.id;
      final only = people.where((x) => x.relation == relation).toList();
      if (only.length == 1 && p.of.isEmpty && relation != 'child') return only.single.id;
      final k = add('v:$relation', const {'paternalAunt', 'maternalAunt', 'sister'}.contains(relation));
      if (k.father == null && k.mother == null) _place(k, relation, under, dad, mum, self, childOf);
      return k.id;
    }

    final used = <String>{};
    for (final p in people) {
      final k = all[p.id]!;
      switch (p.relation) {
        case 'father' || 'mother' || 'spouse':
          if (!used.add(p.relation)) loose.add(p); // a second one: only they know how
        case 'grandfather' || 'grandmother':
          if (p.side != 'father' && p.side != 'mother') {
            loose.add(p);
          } else if (elder(p.side, k.her) != p.id) {
            loose.add(p);
          }
        case 'paternalUncle' || 'paternalAunt' || 'maternalUncle' || 'maternalAunt' || 'brother' || 'sister':
          _place(k, p.relation, under, dad, mum, self, childOf);
        case 'child':
          wed();
          childOf(k, me);
        case 'cousin':
          cousinSides.contains(p.side) ? childOf(k, through(p, p.side)) : loose.add(p);
        case 'brotherChild' || 'sisterChild':
          childOf(k, through(p, p.relation == 'brotherChild' ? 'brother' : 'sister'));
        case 'grandchild':
          final named = people.where((x) => x.id == p.of && x.relation == 'child').firstOrNull, only = people.where((x) => x.relation == 'child').toList();
          final parent = named?.id ?? (only.length == 1 ? only.single.id : null);
          if (parent == null) {
            wed();
            final v = add('v:child', false);
            if (v.father == null) childOf(v, me);
            childOf(k, v.id);
          } else {
            childOf(k, parent);
          }
        default:
          loose.add(p);
      }
    }
    // the child of this house, when they aren't among the people
    if (kidRoom != null && all[kidRoom.who]?.person?.relation != 'child') {
      wed();
      childOf(add(kid, kidRoom.girl ?? false), me);
    }
  }

  static void _place(Kin k, String relation, void Function(Kin, String) under, String dad, String mum, Kin self, void Function(Kin, String) childOf) {
    switch (relation) {
      case 'brother' || 'sister':
        k
          ..father = dad
          ..mother = mum;
      case _:
        under(k, relation.startsWith('paternal') ? 'father' : 'mother');
    }
  }

  /// Whose child a cousin may be.
  static const cousinSides = ['paternalUncle', 'paternalAunt', 'maternalUncle', 'maternalAunt'];

  /// The child who is looking, as they stand here.
  static String kidOf(FamilyTree tree, KidRoomDoc room) => tree.all.containsKey(kid) ? kid : room.who;

  Kin? operator [](String? id) => id == null ? null : all[id];

  List<Kin> childrenOf(String? id) => id == null ? const [] : [for (final k in all.values) if (k.father == id || k.mother == id) k];

  /// The brothers and sisters of [id], without them.
  List<Kin> siblings(String? id) {
    final k = this[id];
    if (k == null || (k.father == null && k.mother == null)) return const [];
    return [for (final x in all.values) if (x.id != id && _siblings(k, x)) x];
  }

  static bool _siblings(Kin a, Kin b) => a.id != b.id && (a.father != null && a.father == b.father || a.mother != null && a.mother == b.mother);

  /// What [from] calls [to]: «ابن عمتي». Null when it has no word here.
  Say? tie(String from, String to) {
    final v = this[from], t = this[to];
    if (v == null || t == null) return null;
    if (from == to) return const Say('أنا', 'Me');
    final h = t.her, dad = this[v.father], mum = this[v.mother];
    Say w(String his, String hers, String en, [String? enHer]) => h ? Say(hers, enHer ?? en) : Say(his, en);
    if (t.id == v.father) return const Say('بابا', 'Dad');
    if (t.id == v.mother) return const Say('ماما', 'Mum');
    if (t.father == from || t.mother == from) return w('ابني', 'بنتي', 'My son', 'My daughter');
    if (v.spouse == to) return w('جوزي', 'مراتي', 'My husband', 'My wife');
    if (_siblings(v, t)) return w('أخويا', 'أختي', 'My brother', 'My sister');

    for (final p in [dad, mum].nonNulls) {
      if (p.father == to || p.mother == to) return w('جدو', 'تيتة', 'Grandpa', 'Grandma');
      final his = !p.her;
      if (_siblings(p, t)) return his ? w('عمي', 'عمتي', 'My uncle', 'My aunt') : w('خالي', 'خالتي', 'My uncle', 'My aunt');
      // their husbands and wives
      if (this[t.spouse] case final s? when _siblings(p, s)) {
        return Say(h ? 'مرات ${his ? 'عمي' : 'خالي'}' : 'جوز ${his ? 'عمتي' : 'خالتي'}', h ? "My uncle's wife" : "My aunt's husband");
      }
    }
    final tp = [this[t.father], this[t.mother]].nonNulls.toList();
    for (final p in tp) {
      if (_siblings(v, p)) return Say('${h ? 'بنت' : 'ابن'} ${p.her ? 'أختي' : 'أخويا'}', "My ${p.her ? 'sister' : 'brother'}'s ${h ? 'daughter' : 'son'}");
      if (p.father == from || p.mother == from) return w('حفيدي', 'حفيدتي', 'My grandson', 'My granddaughter');
      for (final mine in [dad, mum].nonNulls) {
        if (_siblings(mine, p)) {
          final of = mine.her ? (p.her ? 'خالتي' : 'خالي') : (p.her ? 'عمتي' : 'عمي');
          return Say('${h ? 'بنت' : 'ابن'} $of', "My ${mine.her ? "mum" : "dad"}'s ${p.her ? 'sister' : 'brother'}'s ${h ? 'daughter' : 'son'}");
        }
      }
    }
    // the family one married into, and those married into it
    if (this[v.spouse] case final s?) {
      if (s.father == to) return const Say('حمايا', 'My father-in-law');
      if (s.mother == to) return const Say('حماتي', 'My mother-in-law');
      if (_siblings(s, t)) return Say('${h ? 'أخت' : 'أخو'} ${s.her ? 'مراتي' : 'جوزي'}', "My ${s.her ? 'wife' : 'husband'}'s ${h ? 'sister' : 'brother'}");
    }
    if (this[t.spouse] case final s?) {
      if (_siblings(v, s)) return Say(h ? 'مرات أخويا' : 'جوز أختي', h ? "My brother's wife" : "My sister's husband");
      if (s.father == from || s.mother == from) return Say(h ? 'مرات ابني' : 'جوز بنتي', h ? "My son's wife" : "My daughter's husband");
    }
    // one step further up: what a parent calls them, said as theirs
    for (final p in [dad, mum].nonNulls) {
      final said = _plain(tie(p.id, to));
      if (said == null) continue;
      final whose = p.her ? 'ماما' : 'بابا';
      if (said.ar == 'جدو' || said.ar == 'تيتة') return Say('${said.ar} $whose', "${p.her ? "Mum" : "Dad"}'s ${h ? 'grandma' : 'grandpa'}");
      return Say('${said.ar} $whose', "${p.her ? "Mum" : "Dad"}'s ${said.en}");
    }
    return null;
  }

  /// «ابن عمي» is «ابن عم» before another's name.
  static Say? _plain(Say? s) {
    if (s == null) return null;
    const plain = {'عمي': 'عم', 'عمتي': 'عمة', 'خالي': 'خال', 'خالتي': 'خالة'};
    final words = s.ar.split(' ');
    if (words.last == 'جدو' || words.last == 'تيتة') return s;
    if (!plain.containsKey(words.last)) return null;
    words[words.length - 1] = plain[words.last]!;
    return Say(words.join(' '), s.en.replaceFirst('My ', ''));
  }

  /// The next one to ask about, gently: a cousin, or a grandparent.
  Relative? get asks => loose.where((p) => p.relation == 'cousin' || ((p.relation == 'grandfather' || p.relation == 'grandmother') && p.side.isEmpty)).firstOrNull;
}

/// The word for [r] under their picture in «أهلي»: as it always was, and the
/// real one for a cousin whose side is known.
Say? sidedWord(Relative r) {
  final h = isHer(r), ibn = h ? 'بنت' : 'ابن', en = h ? 'daughter' : 'son';
  return switch ((r.relation, r.side)) {
    ('cousin', 'paternalUncle') => Say('$ibn عمي', "Dad's brother's $en"),
    ('cousin', 'paternalAunt') => Say('$ibn عمتي', "Dad's sister's $en"),
    ('cousin', 'maternalUncle') => Say('$ibn خالي', "Mum's brother's $en"),
    ('cousin', 'maternalAunt') => Say('$ibn خالتي', "Mum's sister's $en"),
    ('spouse', _) => h ? const Say('مراتي', 'My wife') : const Say('جوزي', 'My husband'),
    ('brotherChild', _) => Say('$ibn أخويا', "My brother's $en"),
    ('sisterChild', _) => Say('$ibn أختي', "My sister's $en"),
    ('grandchild', _) => h ? const Say('حفيدتي', 'My granddaughter') : const Say('حفيدي', 'My grandson'),
    _ => null,
  };
}
