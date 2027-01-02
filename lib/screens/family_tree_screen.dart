import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/docs/kid_room.dart';
import '../data/docs/relatives.dart';
import '../data/home_words.dart';
import '../logic/ambience.dart';
import '../logic/companion.dart' show Say;
import '../logic/family_look.dart';
import '../logic/family_tree.dart';
import '../logic/kid_age.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../services/paper_sounds.dart';
import '../services/voice/voice_device.dart';
import '../theme/app_palette.dart';
import '../widgets/companion/companion_card.dart' show sayAloud;
import '../widgets/family/door_parts.dart' show Slip, slipWord;
import '../widgets/family/face_round.dart';
import '../widgets/family/relatives_widgets.dart' show showRelativeSheet;
import '../widgets/illustrations/coach.dart';
import '../widgets/illustrations/room.dart';
import '../widgets/room/majlis.dart' show SlipPaper;
import '../widgets/room/notebook.dart' show InkWord;
import '../widgets/sky/page_scene.dart' show RoomStill;
import '../widgets/ui/motion.dart';
import '../providers/looks_provider.dart';
import 'wardrobe_screen.dart';

/// The tree as it stands now. In a child's hands the one whose people these
/// are is their father or mother.
final familyTreeProvider = Provider<FamilyTree>((ref) {
  final room = ref.watch(kidRoomProvider), child = ref.watch(userRoleProvider) == UserRole.child;
  return FamilyTree(ref.watch(relativesProvider).people, her: child ? room.mothers ?? false : ref.watch(speaksToHerProvider), kidRoom: child ? room : null);
});

/// Whether a child has someone to see.
final kidHasTreeProvider = Provider<bool>((ref) => ref.watch(kidAgeProvider) != null && ref.watch(relativesProvider).people.isNotEmpty);

const _aref = 'Aref Ruqaa';
TextStyle _name(BuildContext c, double size, Color color) => TextStyle(fontFamily: Directionality.of(c) == TextDirection.rtl ? _aref : 'Caveat', fontFamilyFallback: const [_aref], fontWeight: FontWeight.w700, fontSize: size, height: 1.2, color: color);

String _short(String s) => s.length > 11 ? '${s.substring(0, 10)}…' : s;

/// Words that are names only to whoever wrote them: «ماما» is the child's
/// grandmother.
const _onlyMine = {'بابا', 'ماما', 'أبويا', 'أمي', 'والدي', 'والدتي', 'جدو', 'تيتة', 'تيته', 'ستي', 'جدي', 'جدتي', 'عمي', 'عمتي', 'عمتو', 'خالي', 'خالو', 'خالتي', 'خالتو', 'أخويا', 'أختي', 'مراتي', 'جوزي', 'Mum', 'Mom', 'Dad', 'Grandma', 'Grandpa'};

/// What someone is called on the tree, for whoever looks: nothing for the one
/// it belongs to when they haven't said their name.
String _nameOf(WidgetRef ref, Kin k, {bool mine = true}) => !mine && _onlyMine.contains(k.person?.name.trim()) ? '' : k.person?.name.trim() ?? (k.id == FamilyTree.me && ref.read(userRoleProvider) != UserRole.child ? ref.read(companionPrefsProvider).name.trim() : '');

/// One person's place on the page.
typedef _Spot = ({Kin kin, Offset at, Color ink});

/// Where everyone stands, seen from [viewer]: the father's house on the right
/// and the mother's on the left, each with its aunts and uncles and their
/// children under them; then the viewer with their brothers and sisters, and
/// whoever came after.
class TreePlan {
  final List<_Spot> spots = [];
  final List<(Rect, Color)> crowns = [];
  final List<Branch> branches = [];
  final List<(String, Offset, Color)> houses = [];
  final List<Kin> others = [];
  late final Offset mine;
  double width = 0, height = 0;

  static const cell = 76.0;

  TreePlan(FamilyTree t, String viewer, {required double screen, double k = 1}) {
    const his = TreePaperPainter.his, hers = TreePaperPainter.hers, ours = TreePaperPainter.ours;
    final v = t[viewer]!, wide = cell * k, row = 132.0 * k, half = 30.0 * k, words = 46.0 * k;
    final shown = <String>{};
    bool worth(Kin? x) => x != null && (x.known || t.childrenOf(x.id).any((c) => c.id != v.id && c.known));

    // each house: the couple, then its children from the outside in
    ({List<Kin> olds, List<Kin> greats, List<(Kin, List<Kin>)> row, double wide}) house(String? of, bool right) {
      final p = t[of];
      if (p == null) return (olds: const [], greats: const [], row: const [], wide: 0);
      final olds = [for (final x in [t[p.father], t[p.mother]]) if (x != null && x.known) x];
      final greats = [for (final o in olds) for (final x in [t[o.father], t[o.mother]]) if (x != null && x.known) x];
      final kin = [for (final s in t.siblings(of)) if (worth(s)) s];
      final row = [for (final s in kin) (s, [for (final c in t.childrenOf(s.id)) if (c.known) c]), (p, const <Kin>[])];
      final cells = row.fold(0, (n, e) => n + math.max(1, e.$2.length));
      return (olds: olds, greats: greats, row: row, wide: math.max(cells, math.max(olds.length, greats.length)) * wide);
    }

    final dads = house(v.father, true), mums = house(v.mother, false);
    final mate = t[v.spouse];
    final own = [for (final s in t.siblings(viewer)) if (worth(s)) s];
    final before = own.take((own.length + 1) ~/ 2).toList(), after = own.skip(before.length).toList();
    final line = [...before, v, if (mate != null && mate.known) mate, ...after];
    List<Kin> kids(Kin x) => x.id == mate?.id ? const [] : [for (final c in t.childrenOf(x.id)) if (c.known) c];
    int span(Kin x) => math.max(1, kids(x).fold(0, (n, c) => n + math.max(1, t.childrenOf(c.id).where((g) => g.known).length)));
    final ownWide = line.fold(0, (n, x) => n + span(x)) * wide;

    // leaves reach a little past whoever stands at the edge
    double reach(({List<Kin> olds, List<Kin> greats, List<(Kin, List<Kin>)> row, double wide}) h) => math.max(h.wide + (h.row.length > 1 || h.olds.isNotEmpty ? 30 : 6) * k, ownWide / 2 + 4);
    final spare = math.max(0.0, screen - reach(dads) - reach(mums)) / 2, right = reach(dads) + spare, left = reach(mums) + spare;
    width = right + left;
    final mid = left;
    void put(Kin x, double cx, double y, Color ink) {
      spots.add((kin: x, at: Offset(cx, y), ink: ink));
      shown.add(x.id);
    }

    void join(Offset a, Offset b, [double w = 4]) => branches.add((from: a, to: b, wide: w * k));

    final greats = dads.greats.isNotEmpty || mums.greats.isNotEmpty, olds = dads.olds.isNotEmpty || mums.olds.isNotEmpty;
    var y = 84.0 * k + half;
    final greatY = y;
    if (greats) y += row;
    final oldY = y;
    if (olds) y += row;
    final parentY = y;
    final cousins = [...dads.row, ...mums.row].any((e) => e.$2.isNotEmpty);
    y += row;
    final cousinY = y;
    if (cousins) y += row;
    final trunk = Offset(mid, y - row * 0.06), ownY = y + row * 0.34;

    for (final (h, isRight, ink, leaf) in [(dads, true, his, const Color(0xFFA9CDB0)), (mums, false, hers, const Color(0xFFE6CE93))]) {
      if (h.row.isEmpty) continue;
      final side = isRight ? 1.0 : -1.0, far = h.wide, centre = mid + side * (h.row.length == 1 ? math.max(far / 2, wide * 0.62) : far / 2 + 3 * k);
      final top = h.greats.isNotEmpty ? greatY : (h.olds.isNotEmpty ? oldY : parentY);
      final bottom = h.row.any((e) => e.$2.isNotEmpty) ? cousinY : parentY;
      final across = math.max(far, (h.olds.length == 1 ? 1.3 : 2) * wide);
      if (h.olds.isNotEmpty || h.row.length > 1) {
        crowns.add((Rect.fromLTRB(centre - across / 2 - 4, top - half - 30 * k, centre + across / 2 + 4, bottom + half + words + 6 * k), leaf));
        houses.add((isRight ? 'his' : 'hers', Offset(centre, top - half - 22 * k), ink));
      }
      // each of the oldest stands over their own son or daughter
      final under = [for (final x in h.greats) h.olds.indexWhere((o) => o.father == x.id || o.mother == x.id)], crowded = h.greats.length > h.olds.length;
      for (final (i, x) in h.greats.indexed) {
        final below = centre + (under[i] - (h.olds.length - 1) / 2) * -wide * 0.94, gx = crowded ? centre + (i - (h.greats.length - 1) / 2) * -wide : below;
        put(x, gx, greatY, ink);
        join(Offset(gx, greatY + half + words * 1.04), Offset(below, oldY - half - 3), 3);
      }
      for (final (i, x) in h.olds.indexed) {
        put(x, centre + (i - (h.olds.length - 1) / 2) * -wide * 0.94, oldY, ink);
      }
      final fork = Offset(centre, h.olds.isEmpty ? parentY - half - 30 * k : oldY + half + words * 1.04);
      // from the outside in, so that the parent stands by the trunk
      var cx = mid + side * far;
      for (final (x, under) in h.row) {
        final w = math.max(1, under.length) * wide, at = h.row.length == 1 ? centre : cx - side * w / 2;
        cx -= side * w;
        put(x, at, parentY, ink);
        if (h.olds.isNotEmpty || h.row.length > 1) join(fork, Offset(at, parentY - half - 2), 4.4);
        for (final (i, c) in under.indexed) {
          final ux = at + (i - (under.length - 1) / 2) * -wide;
          put(c, ux, cousinY, ink);
          join(Offset(at, parentY + half + words), Offset(ux, cousinY - half - 2), 3.4);
        }
        if (x.id == v.father || x.id == v.mother) join(Offset(at, parentY + half + words), trunk, 4.6);
      }
    }

    // the home the two houses meet in
    var cx = mid + ownWide / 2, deep = ownY;
    for (final x in line) {
      final w = span(x) * wide, at = cx - w / 2;
      cx -= w;
      put(x, at, ownY, ours);
      if (x.id == viewer) mine = Offset(at, ownY);
      if (x.id != mate?.id) join(trunk - Offset(0, 2 * k), Offset(at, ownY - half - 4), 4);
      var ux = at + w / 2;
      for (final c in kids(x)) {
        final grand = [for (final g in t.childrenOf(c.id)) if (g.known) g], cw = math.max(1, grand.length) * wide, ca = ux - cw / 2;
        ux -= cw;
        put(c, ca, ownY + row, ours);
        join(Offset(at, ownY + half + words), Offset(ca, ownY + row - half - 2), 3.4);
        deep = math.max(deep, ownY + row);
        for (final (i, g) in grand.indexed) {
          final gx = ca + (i - (grand.length - 1) / 2) * -wide;
          put(g, gx, ownY + row * 2, ours);
          join(Offset(ca, ownY + row + half + words), Offset(gx, ownY + row * 2 - half - 2), 3);
          deep = math.max(deep, ownY + row * 2);
        }
      }
    }
    height = deep + half + words + 14 * k;
    others.addAll([for (final x in t.all.values) if (x.known && !shown.contains(x.id)) x]);
  }
}

class FamilyTreeScreen extends ConsumerStatefulWidget {
  const FamilyTreeScreen({super.key});
  static Future<void> open(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FamilyTreeScreen()));

  @override
  ConsumerState<FamilyTreeScreen> createState() => _FamilyTreeScreenState();
}

class _FamilyTreeScreenState extends ConsumerState<FamilyTreeScreen> {
  ScrollController? _across;
  String? _from; // whose eyes it is seen with
  static final _later = <String>{}; // not asked about again while the app is open

  @override
  void dispose() {
    _across?.dispose();
    super.dispose();
  }

  bool get _child => ref.read(userRoleProvider) == UserRole.child;
  String _w(Say s, {String n = ''}) => s.of(ref.read(localeProvider).languageCode, her: _child ? ref.read(kidRoomProvider).girl ?? false : ref.read(speaksToHerProvider)).replaceAll('{n}', n);

  void _see(String? id) {
    HapticFeedback.selectionClick();
    PaperSounds.play(PaperSound.page);
    setState(() {
      _from = id;
      _across?.dispose();
      _across = null;
    });
  }

  /// One word about [r], and they have their place.
  void _say(Relative r, {String side = '', String of = ''}) {
    HapticFeedback.mediumImpact();
    PaperSounds.play(PaperSound.check);
    ref.read(relativesProvider.notifier).update(r.copyWith(side: side, of: of));
  }

  @override
  Widget build(BuildContext context) {
    final tree = ref.watch(familyTreeProvider), room = ref.watch(kidRoomProvider), lang = ref.watch(localeProvider).languageCode, child = ref.watch(userRoleProvider) == UserRole.child;
    ref.watch(speaksToHerProvider);
    final me = child ? FamilyTree.kidOf(tree, room) : FamilyTree.me, from = _from != null && tree[_from] != null ? _from! : me;
    final media = MediaQuery.of(context), dark = context.isDark;
    final k = media.textScaler.scale(1).clamp(1.0, 1.25);
    final asks = child ? null : tree.loose.where((p) => tree.asks != null && !_later.contains(p.id) && (p.relation == 'cousin' || p.side.isEmpty && const {'grandfather', 'grandmother'}.contains(p.relation))).firstOrNull;
    final viewers = child ? const <Kin>[] : [for (final c in tree.childrenOf(FamilyTree.me)) if (c.person != null && !c.person!.passedAway) c];
    final name = _nameOf(ref, tree[from]!);
    final ink = dark ? const Color(0xFFF1E9D8) : const Color(0xFF2A3350), soft = dark ? const Color(0xFFCFC4B0) : const Color(0xFF5C5140);

    return Scaffold(
      backgroundColor: dark ? const Color(0xFF2B2A33) : const Color(0xFFFFF9EA),
      body: LayoutBuilder(builder: (context, box) {
        final plan = TreePlan(tree, from, screen: box.maxWidth, k: k);
        final start = (plan.mine.dx - box.maxWidth / 2).clamp(0.0, plan.width - box.maxWidth);
        // the page is laid from the left, whichever way the words go
        final across = _across ??= ScrollController(initialScrollOffset: start);
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(k)),
          child: Column(children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(children: [
                  SizedBox(height: media.padding.top + 6),
                  SizedBox(
                    height: 50,
                    width: double.infinity,
                    child: Stack(alignment: Alignment.center, children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 52),
                        child: FittedBox(fit: BoxFit.scaleDown, child: Text(from == FamilyTree.me || (child && name.isEmpty) ? _w(treeMine) : _w(treeOf, n: name), style: _name(context, 31, ink))),
                      ),
                      PositionedDirectional(
                        start: 4,
                        child: IconButton(tooltip: MaterialLocalizations.of(context).backButtonTooltip, icon: Icon(Icons.arrow_back_rounded, color: soft), onPressed: () => Navigator.of(context).maybePop()),
                      ),
                    ]),
                  ),
                  if (viewers.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Wrap(alignment: WrapAlignment.center, spacing: 10, children: [
                        InkWord(_w(treeFromMe), small: true, on: from == me, patch: const Color(0xFF6BAA8A), onTap: () => _see(null)),
                        for (final c in viewers) InkWord(_w(treeFrom, n: _short(c.person!.name)), small: true, on: from == c.id, patch: const Color(0xFF6BAA8A), onTap: () => _see(c.id)),
                      ]),
                    ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: SingleChildScrollView(
                      key: ValueKey('across $from'),
                      controller: across,
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: plan.width,
                        height: plan.height,
                        child: Stack(clipBehavior: Clip.none, children: [
                          Positioned.fill(
                            child: RoomStill(size: Size(plan.width, plan.height), scale: media.devicePixelRatio.clamp(1.0, 2.5) * math.min(1, 1600 / plan.width), painter: TreePaperPainter(crowns: plan.crowns, branches: plan.branches, dark: dark)),
                          ),
                          for (final (which, at, col) in plan.houses)
                            Positioned(left: at.dx - 90, width: 180, top: at.dy - 15 * k, child: Text(_w(which == 'his' ? treeHis : treeHers), textAlign: TextAlign.center, maxLines: 1, style: _name(context, 20, Color.lerp(col, ink, dark ? 0.5 : 0.1)!))),
                          for (final (i, s) in plan.spots.indexed) _leaf(context, tree, from, me, s, room, i, k, lang, dark),
                        ]),
                      ),
                    ),
                  ),
                  if (plan.others.isNotEmpty) ...[
                    Text(_w(treeWith), style: _name(context, 21, soft)),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Wrap(alignment: WrapAlignment.center, runSpacing: 10, children: [
                        for (final (i, x) in plan.others.indexed) SizedBox(width: TreePlan.cell * k + 8, child: _body(context, tree, from, me, (kin: x, at: Offset.zero, ink: TreePaperPainter.ours), room, i, k, lang, dark)),
                      ]),
                    ),
                  ],
                  if (!child && tree.all.values.every((x) => x.person == null)) Padding(padding: const EdgeInsets.fromLTRB(26, 8, 26, 0), child: Text(_w(treeEmpty), textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: soft, height: 1.5))),
                  if (!child) Padding(padding: const EdgeInsets.only(top: 8), child: InkWord(_w(treeAdd), color: dark ? const Color(0xFF9FD3B8) : null, onTap: () => showRelativeSheet(context, ref))),
                  SizedBox(height: 26 + (asks == null ? media.padding.bottom : 0)),
                ]),
              ),
            ),
            AnimatedSize(
              duration: MediaQuery.maybeDisableAnimationsOf(context) ?? false ? Duration.zero : const Duration(milliseconds: 260),
              child: asks == null ? const SizedBox(width: double.infinity) : Padding(padding: EdgeInsets.fromLTRB(14, 4, 14, 12 + media.padding.bottom), child: _ask(tree, asks)),
            ),
          ]),
        );
      }),
    );
  }

  Widget _leaf(BuildContext context, FamilyTree t, String from, String me, _Spot s, KidRoomDoc room, int i, double k, String lang, bool dark) =>
      Positioned(left: s.at.dx - TreePlan.cell * k / 2 - 3, width: TreePlan.cell * k + 6, top: s.at.dy - (s.kin.id == from ? 36 : 29) * k, child: _body(context, t, from, me, s, room, i, k, lang, dark));

  Widget _body(BuildContext context, FamilyTree t, String from, String me, _Spot s, KidRoomDoc room, int i, double k, String lang, bool dark) {
    final x = s.kin, own = x.id == from, tie = t.tie(from, x.id)?.of(lang) ?? '', name = _nameOf(ref, x, mine: from == FamilyTree.me), gone = x.person?.passedAway ?? false, asks = tie.isEmpty && x.person != null;
    final (look, her) = faceOf(x, ref.watch(wornProvider));
    final ink = dark ? const Color(0xFFF1E9D8) : const Color(0xFF2A3350);
    final word = own ? const Color(0xFFB4463A) : Color.lerp(s.ink, ink, dark ? 0.65 : 0.35)!;
    // «ماما» is enough when that's what was written as her name
    final under = gone ? (x.her ? mercyHer : mercyHim).of(lang) : (name == tie ? '' : _short(name));
    // under a face there is room for one word; whose child they are is a touch away
    final top = tie.isEmpty ? _short(name) : (lang != 'ar' && tie.length > 14 && RegExp(r'(son|daughter)$').hasMatch(tie) ? 'My cousin' : tie);
    Widget fit(Widget w) => ConstrainedBox(constraints: BoxConstraints(maxWidth: (TreePlan.cell - 7) * k), child: w);
    return Semantics(
      button: true,
      label: [top, if (under.isNotEmpty) under].join('، '),
      excludeSemantics: true,
      child: TapScale(
        onTap: () {
          HapticFeedback.selectionClick();
          if (!x.known) {
            if (!_child) showRelativeSheet(context, ref, relation: switch (x.id) { 'v:father' => 'father', 'v:mother' => 'mother', 'v:spouse' => 'spouse', _ => null });
            return;
          }
          if (asks && !_child && _later.remove(x.id)) return setState(() {});
          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => KinPage(x.id, from: me)));
        },
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          FaceRound(look, her: her, size: (own ? 72 : 58) * k, seed: 0.2 + i % 5 * 0.1, ring: own ? const Color(0xFFB4463A) : s.ink, light: own ? const Color(0xFFFFE9A6) : const Color(0xFFFFF6E0), waiting: !x.known, kept: gone),
          const SizedBox(height: 3),
          fit(FittedBox(fit: BoxFit.scaleDown, child: Text(top, maxLines: 1, style: _name(context, own ? 21 : 17.5, word)))),
          if (under.isNotEmpty)
            fit(under.length > 16
                ? FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 92 * k, child: Text(under, maxLines: 2, textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(fontSize: 10.5, height: 1.15, color: dark ? const Color(0xFFCFC4B0) : const Color(0xFF5C5140)))))
                : FittedBox(fit: BoxFit.scaleDown, child: Text(under, maxLines: 1, style: context.text.labelMedium?.copyWith(fontSize: 12.5, height: 1.25, color: dark ? const Color(0xFFCFC4B0) : const Color(0xFF5C5140))))),
        ]),
      ),
    );
  }

  /// Asked about one person at a time, and fine to leave.
  Widget _ask(FamilyTree t, Relative r) {
    final h = isHer(r), cousin = r.relation == 'cousin', lang = ref.read(localeProvider).languageCode, people = ref.read(relativesProvider).people;
    return Slip(
      key: ValueKey('ask ${r.id}'),
      head: _w(cousin ? (h ? treeAskCousinHer : treeAskCousin) : (h ? treeAskElderHer : treeAskElder), n: r.name),
      says: _w(h ? treeAskWhyHer : treeAskWhy),
      doing: [
        if (cousin)
          for (final (side, of, word) in cousinChoices(people, lang)) slipWord(word, () => _say(r, side: side, of: of), main: true)
        else ...[
          slipWord(_w(ofDad), () => _say(r, side: 'father'), main: true),
          slipWord(_w(ofMum), () => _say(r, side: 'mother'), main: true),
        ],
        slipWord(_w(treeLater), () => setState(() => _later.add(r.id))),
      ],
    );
  }
}

/// Whose child a cousin may be: the aunts and uncles by name, and one word for
/// those who haven't been added.
List<(String side, String of, String word)> cousinChoices(List<Relative> people, String lang) => [
      for (final side in FamilyTree.cousinSides)
        if (people.where((p) => p.relation == side).toList() case final named when named.isNotEmpty)
          for (final p in named) (side, p.id, p.name.trim() == cousinOf[side]!.ar ? cousinOf[side]!.of(lang) : '${cousinOf[side]!.of(lang)} ${_short(p.name)}')
        else
          (side, '', cousinOf[side]!.of(lang)),
    ];

/// One person, large, and what each of the family calls them.
class KinPage extends ConsumerWidget {
  final String id, from; // whose app it is
  const KinPage(this.id, {super.key, required this.from});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tree = ref.watch(familyTreeProvider), room = ref.watch(kidRoomProvider), lang = ref.watch(localeProvider).languageCode, child = ref.watch(userRoleProvider) == UserRole.child, night = ref.watch(ambienceProvider).light.stars;
    final x = tree[id], me = child ? room.girl ?? false : ref.watch(speaksToHerProvider);
    if (x == null) return const Scaffold(backgroundColor: Color(0xFFE9C38E));
    final (look, her) = faceOf(x, ref.watch(wornProvider));
    final gone = x.person?.passedAway ?? false, name = _nameOf(ref, x, mine: from == FamilyTree.me), mine = tree.tie(from, id)?.of(lang) ?? '';
    // whoever looks first, then the ones whose words differ most
    final said = <String>{}, rows = <(Kin, String)>[];
    void hear(Kin? v) {
      if (v == null || v.id == id || !v.known || (v.person?.passedAway ?? false) || rows.length >= 4) return;
      final word = tree.tie(v.id, id)?.of(lang);
      if (word != null && said.add(word)) rows.add((v, word));
    }

    hear(tree[from]);
    for (final v in [...tree.childrenOf(x.id), tree[x.father], tree[x.mother], ...tree.childrenOf(FamilyTree.me), tree[FamilyTree.me], ...tree.siblings(FamilyTree.me), tree[x.spouse], ...tree.siblings(x.id), ...tree.all.values]) {
      hear(v);
    }
    final media = MediaQuery.of(context), k = media.textScaler.scale(1).clamp(1.0, 1.25), short = media.size.height < 700;
    const ink = Color(0xFF2A3350);
    final big = short ? 138.0 : 184.0;
    return Scaffold(
      backgroundColor: const Color(0xFFE9C38E),
      body: MediaQuery(
        data: media.copyWith(textScaler: TextScaler.linear(k)),
        child: Stack(fit: StackFit.expand, children: [
          Positioned.fill(child: LayoutBuilder(builder: (c, box) => RoomStill(size: box.biggest, scale: media.devicePixelRatio.clamp(1.0, 3.0), painter: FacesWallPainter(night: night)))),
          SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, media.padding.top + 34, 20, 20 + media.padding.bottom),
            child: Column(children: [
              Center(child: FaceRound(look, her: her, size: big, ring: const Color(0xFFB4463A), light: const Color(0xFFFFE9A6), mood: gone ? CoachMood.calm : CoachMood.wave, seed: 0.35, kept: gone)),
              const SizedBox(height: 8),
              Text(name.isEmpty ? mine : name, textAlign: TextAlign.center, style: _name(context, 35, ink)),
              if (gone) Text((her ? mercyHer : mercyHim).of(lang), style: context.text.titleMedium?.copyWith(color: const Color(0xFF6B4A2E))),
              if (rows.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text((her ? callsHer : callsHim).of(lang), style: context.text.titleMedium?.copyWith(color: const Color(0xFF6B4A2E))),
                const SizedBox(height: 10),
                for (final (i, (v, word)) in rows.indexed) _Calls(v, v.id == from ? const Say('أنا', 'Me').of(lang) : (_nameOf(ref, v, mine: from == FamilyTree.me).isEmpty ? tree.tie(from, v.id)?.of(lang) ?? '' : _nameOf(ref, v)), word, right: i.isEven, worn: ref.watch(wornProvider), size: short ? 66 : 80),
              ],
              const SizedBox(height: 10),
              Wrap(alignment: WrapAlignment.center, spacing: 16, children: [
                if (x.id == from) InkWord(wearMe.of(lang, her: her), on: true, patch: const Color(0xFFFFF6E0), onTap: () => WardrobeScreen.open(context)),
                if (child && VoiceDevice.supported) InkWord(const Say('اسمع', 'Listen').of(lang), on: true, patch: const Color(0xFF6BAA8A), onTap: () => sayAloud(context, ref, [if (mine.isNotEmpty && mine != name) mine, name].join('، '), asked: true)),
                if (!child && x.person != null) InkWord(treeEdit.of(lang, her: me), on: true, patch: const Color(0xFFFFF6E0), onTap: () => showRelativeSheet(context, ref, existing: x.person)),
              ]),
            ]),
          ),
          PositionedDirectional(
            top: media.padding.top + 20,
            start: 4,
            child: IconButton(tooltip: MaterialLocalizations.of(context).backButtonTooltip, icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF6B4A2E)), onPressed: () => Navigator.of(context).maybePop()),
          ),
        ]),
      ),
    );
  }
}

class _Calls extends StatelessWidget {
  final Kin who;
  final String name, word;
  final bool right;
  final Worn worn;
  final double size;
  const _Calls(this.who, this.name, this.word, {required this.right, required this.worn, required this.size});

  @override
  Widget build(BuildContext context) {
    final (look, her) = faceOf(who, worn);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(textDirection: right ? TextDirection.rtl : TextDirection.ltr, children: [
        SizedBox(
          width: size + 24,
          child: Column(children: [
            FaceRound(look, her: her, size: size, light: const Color(0xFFDDE8E4)),
            FittedBox(fit: BoxFit.scaleDown, child: Text(_short(name), maxLines: 1, style: context.text.titleSmall?.copyWith(color: const Color(0xFF5C5140), fontWeight: FontWeight.w700))),
          ]),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: CustomPaint(
              painter: const SlipPaper(),
              child: Padding(padding: const EdgeInsets.fromLTRB(20, 6, 20, 10), child: FittedBox(fit: BoxFit.scaleDown, child: Text(word, maxLines: 1, style: _name(context, 27, const Color(0xFF2A3350))))),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The family as large faces, to touch and hear: for a child who doesn't read
/// yet, and for a grandmother who'd rather not.
class FamilyFacesScreen extends ConsumerWidget {
  final void Function(BuildContext context, Kin kin) onTap;
  const FamilyFacesScreen({super.key, required this.onTap});
  static Future<void> open(BuildContext context, {required void Function(BuildContext context, Kin kin) onTap}) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FamilyFacesScreen(onTap: onTap)));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tree = ref.watch(familyTreeProvider), room = ref.watch(kidRoomProvider), lang = ref.watch(localeProvider).languageCode, child = ref.watch(userRoleProvider) == UserRole.child, night = ref.watch(ambienceProvider).light.stars;
    final me = child ? FamilyTree.kidOf(tree, room) : FamilyTree.me, media = MediaQuery.of(context);
    final all = [for (final x in tree.all.values) if (x.id != me && x.known && !(x.person?.passedAway ?? false)) x];
    // the nearest first: the house, then the grandparents, then everyone
    int far(Kin x) => switch (tree.tie(me, x.id)?.ar) { 'بابا' || 'ماما' => 0, 'أخويا' || 'أختي' || 'ابني' || 'بنتي' || 'جوزي' || 'مراتي' => 1, 'جدو' || 'تيتة' || 'حفيدي' || 'حفيدتي' => 2, null => 9, _ => 3 };
    all.sort((a, b) => far(a) != far(b) ? far(a) - far(b) : tree.all.keys.toList().indexOf(a.id) - tree.all.keys.toList().indexOf(b.id));
    // two sisters are told apart by their names
    final ties = [for (final x in all) tree.tie(me, x.id)?.ar];
    bool many(Kin x) => ties.where((t) => t == tree.tie(me, x.id)?.ar).length > 1;
    return Scaffold(
      backgroundColor: const Color(0xFFE9C38E),
      body: Stack(fit: StackFit.expand, children: [
        Positioned.fill(child: LayoutBuilder(builder: (c, box) => RoomStill(size: box.biggest, scale: media.devicePixelRatio.clamp(1.0, 3.0), painter: FacesWallPainter(night: night)))),
        LayoutBuilder(builder: (context, box) {
          final size = math.min((box.maxWidth - 60) / 2, 168.0);
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, media.padding.top + 40, 16, 30 + media.padding.bottom),
            child: Center(
              child: Wrap(alignment: WrapAlignment.center, spacing: 22, runSpacing: 16, children: [
                for (final (i, x) in all.indexed)
                  Builder(builder: (context) {
                    final (look, her) = faceOf(x, ref.watch(wornProvider));
                    final tie = tree.tie(me, x.id)?.of(lang) ?? '', name = _nameOf(ref, x, mine: !child);
                    return Semantics(
                      button: true,
                      label: [tie, name].where((s) => s.isNotEmpty).toSet().join('، '),
                      excludeSemantics: true,
                      child: TapScale(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onTap(context, x);
                        },
                        child: SizedBox(
                          width: size,
                          child: Column(children: [
                            FaceRound(look, her: her, size: size - 12, seed: 0.2 + i % 5 * 0.1, light: peopleInks[i % peopleInks.length].withValues(alpha: 1).withLight(0.72), mood: CoachMood.calm),
                            const SizedBox(height: 4),
                            FittedBox(fit: BoxFit.scaleDown, child: Text(child && tie.isNotEmpty && !(many(x) && name.isNotEmpty) ? tie : (name.isEmpty ? tie : name), maxLines: 1, style: _name(context, 30, const Color(0xFF2A3350)))),
                          ]),
                        ),
                      ),
                    );
                  }),
              ]),
            ),
          );
        }),
        PositionedDirectional(
          top: media.padding.top + 20,
          start: 4,
          child: IconButton(iconSize: 34, tooltip: MaterialLocalizations.of(context).backButtonTooltip, icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF6B4A2E)), onPressed: () => Navigator.of(context).maybePop()),
        ),
      ]),
    );
  }
}

extension on Color {
  Color withLight(double t) => Color.lerp(this, const Color(0xFFFFFBF2), t)!;
}
