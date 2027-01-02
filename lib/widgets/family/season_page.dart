import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../data/docs/house_jar.dart';
import '../../data/docs/season_jar.dart';
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../l10n/app_localizations.dart';
import '../../logic/prayer_schedule.dart' show timeProvider;
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/seasonal_provider.dart' show hijriOffsetProvider;
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../companion/coach_moment.dart' show bigTitle;
import '../illustrations/room.dart' show JarsPainter, SeasonsPainter, TableJar;
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../revelation/mint_note.dart' show noteHand, noteNavy;
import '../room/notebook.dart' show InkWord, NotebookInk;
import '../room/page_marks.dart' show PageMark;
import '../ui/motion.dart';
import '../ui/undo.dart';

const _honey = Color(0xFFE9A93C), _green = Color(0xFF6BAA8A);

/// Which of the jar's pages is open. Left alone, the page shows the jar on the
/// shelf, or offers one when its season is near, or the ideas.
enum JarPageOf { auto, ideas, pick, start }

@immutable
class JarView {
  final JarPageOf page;
  final Season season; // on [JarPageOf.start]
  final String day; // the ideas stay in front for the day they were asked for
  const JarView({this.page = JarPageOf.auto, this.season = Season.ramadan, this.day = ''});
}

final jarViewProvider = StateProvider<JarView>((ref) => const JarView());

/// The first night of Ramadan, by the app's calendar.
final ramadanNightProvider = Provider<bool>((ref) {
  final shown = ref.watch(shownJarProvider), now = ref.watch(timeProvider);
  if (shown == null || shown.stage != JarStage.night) return false;
  final first = shown.jar.comes(ref.watch(hijriOffsetProvider))!;
  return dayKey(DateTime(now.year, now.month, now.day + 1)) == dayKey(first);
});

/// The jar on the family's table, while its page is open: on the night it's
/// opened, and until the day it was given is over.
final jarOnTableProvider = Provider<TableJar?>((ref) {
  final shown = ref.watch(shownJarProvider), view = ref.watch(jarViewProvider), day = dayKey(ref.watch(timeProvider));
  if (shown == null || shown.jar.season != Season.ramadan || shown.stage.index < JarStage.night.index) return null;
  if (shown.stage == JarStage.given && shown.jar.given != day) return null;
  if (view.page != JarPageOf.auto && !(view.page == JarPageOf.ideas && view.day != day)) return null;
  return (season: shown.jar.season, bits: shown.jar.count.clamp(0, 25), open: shown.stage != JarStage.night);
});

String seasonName(AppLocalizations l10n, Season s) => l10n.get('sjJar_${s.name}');
String jarName(AppLocalizations l10n, SeasonJar j) => j.season == Season.own && j.name.isNotEmpty ? j.name : seasonName(l10n, j.season);

/// The season's page that is in front now, if it isn't the ideas.
Widget? seasonPageFor(WidgetRef ref) {
  final view = ref.watch(jarViewProvider), now = ref.watch(timeProvider), shown = ref.watch(shownJarProvider);
  if (view.page == JarPageOf.pick) return const _Pick();
  if (view.page == JarPageOf.start) return _Start(view.season, key: ValueKey(view.season));
  if (view.page == JarPageOf.ideas && view.day == dayKey(now)) return null;
  if (shown != null) return _Jar(shown, key: ValueKey(shown.jar.id));
  final paper = ref.watch(houseJarProvider).paper;
  // a child isn't asked to begin one, and a paper in hand comes first
  if (ref.watch(userRoleProvider) == UserRole.child || (paper != null && !paper.kept)) return null;
  final offer = ref.watch(seasonJarProvider).offer(now, ref.watch(hijriOffsetProvider));
  return offer == null ? null : _Offer(offer.season, offer.day);
}

/// On the page of ideas: the way back to the season's jar, and to beginning one.
class JarWords extends ConsumerWidget {
  final bool top;
  const JarWords({super.key, required this.top});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), shown = ref.watch(shownJarProvider);
    void go(JarView v) => ref.read(jarViewProvider.notifier).state = v;
    if (top) {
      if (shown == null) return const SizedBox.shrink();
      return Wrap(alignment: WrapAlignment.center, spacing: 14, children: [
        InkWord(jarName(l10n, shown.jar), small: true, color: context.pencil, patch: context.pencil.withValues(alpha: 0.5), onTap: () => go(const JarView())),
        InkWord(l10n.get('sjIdeas'), small: true, on: true, patch: _honey, onTap: () {}),
      ]);
    }
    if (shown != null && shown.stage != JarStage.given) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Center(child: InkWord(l10n.get('sjMore'), small: true, color: context.pencil, patch: context.pencil.withValues(alpha: 0.5), onTap: () => go(const JarView(page: JarPageOf.pick)))),
    );
  }
}

// ------------------------------------------------------------------ the parts

const _pad = EdgeInsets.fromLTRB(8, 6, 8, 20);
const _gap = SizedBox(height: 8);

extension on BuildContext {
  Widget big(String s) => Text(s, textAlign: TextAlign.center, style: bigTitle(this, size: 23));
  Widget plain(String s) => Text(s, textAlign: TextAlign.center, style: text.bodyLarge?.copyWith(color: pencil, height: 1.45));
  Widget hand(String s, {double size = 22}) => Text(s, textAlign: TextAlign.center, style: noteHand(this, size: size, color: coachInk));
  InkWord soft(String s, VoidCallback tap, {bool small = false}) => InkWord(s, small: small, color: pencil, patch: pencil.withValues(alpha: 0.5), onTap: tap);
}

Widget _words(List<Widget> w) => Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 20, children: w);

/// The two jars on their board, and what each is for. Each opens its page.
class _Shelf extends ConsumerWidget {
  final Season season;
  final String name;
  final int bits;
  final bool pencil, ribbon;
  final double grown;
  const _Shelf({required this.season, required this.name, this.bits = 0, this.pencil = false, this.ribbon = false, this.grown = 0});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), papers = ref.watch(houseJarProvider).ideas.length.clamp(0, 5), sheep = season == Season.adha && !pencil;
    void ideas() => ref.read(jarViewProvider.notifier).state = JarView(page: JarPageOf.ideas, day: dayKey(ref.read(timeProvider)));
    // on a short phone it's smaller, so that what there is to do stays in sight
    final short = MediaQuery.sizeOf(context).height < 700, width = short ? 150.0 : 214.0;
    final (_, left) = JarsPainter.places(sheep);
    return Center(
      child: SizedBox(
        width: 254,
        child: Directionality(
          // the picture stands as it's drawn, whichever way the page is read
          textDirection: TextDirection.ltr,
          child: Column(children: [
            ExcludeSemantics(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => left.contains(d.localPosition * (200 / width)) ? ideas() : null,
                child: CustomPaint(
                  size: Size(width, width * 0.56),
                  painter: JarsPainter(season: season, bits: bits, papers: papers, pencil: pencil, ribbon: ribbon, grown: grown, lit: Theme.of(context).brightness == Brightness.dark ? 1 : 0.55),
                ),
              ),
            ),
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(
                flex: 4,
                child: Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: ideas,
                    child: ConstrainedBox(constraints: BoxConstraints(minHeight: short ? 36 : 44), child: Center(child: Text(l10n.get('sjIdeas'), textAlign: TextAlign.center, style: noteHand(context, size: 17, color: context.pencil)))),
                  ),
                ),
              ),
              Expanded(flex: 6, child: Text(name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: noteHand(context, size: 20, color: context.myInk))),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// A season is near: a jar in pencil, and a yes or a no.
class _Offer extends ConsumerWidget {
  final Season season;
  final DateTime day;
  const _Offer(this.season, this.day);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), last = ref.watch(seasonJarProvider).before(season);
    return Padding(
      padding: _pad,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Shelf(season: season, name: seasonName(l10n, season), pencil: true),
        context.big(l10n.get(last == null ? 'sjOffer_${season.name}' : 'sjAgain')),
        context.plain(last == null ? l10n.get('sjOfferHow_${season.name}') : (last.to.isEmpty ? l10n.get('sjAgainHow') : l10n.fmt('sjAgainTo', {'t': last.to}))),
        _gap,
        _words([
          InkWord(l10n.get('sjStart'), on: true, patch: _honey, onTap: () => ref.read(jarViewProvider.notifier).state = JarView(page: JarPageOf.start, season: season)),
          context.soft(l10n.get('sjNotNow'), () => ref.read(seasonJarProvider.notifier).skip(seasonKey(season, day, ref.read(hijriOffsetProvider)))),
        ]),
      ]),
    );
  }
}

/// What they could save up for, a jar for each, and what they did before.
class _Pick extends ConsumerWidget {
  const _Pick();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), lang = ref.watch(localeProvider).languageCode, now = ref.watch(timeProvider), offset = ref.watch(hijriOffsetProvider), doc = ref.watch(seasonJarProvider);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    void go(JarView v) => ref.read(jarViewProvider.notifier).state = v;
    // the Hijri seasons by which comes first; Eid's joy isn't asked about in Eid
    final moon = [Season.ramadan, Season.fitr, Season.adha]..sort((a, b) => seasonDay(a, now, offset)!.compareTo(seasonDay(b, now, offset)!));
    String when(Season s) {
      if (s == Season.school) return l10n.get('sjSchoolWhen');
      if (s == Season.winter) return l10n.get('sjWinterWhen');
      if (s == Season.own) return l10n.get('sjOwnHow');
      final day = seasonDay(s, now, offset)!, weeks = (DateTime.utc(day.year, day.month, day.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays / 7).round();
      return switch (weeks) { < 2 => l10n.get('sjNear'), 2 => l10n.get('sjWeeks2'), <= 10 => l10n.fmt('sjWeeks', {'n': weeks}), _ => l10n.fmt('sjAbout', {'m': DateFormat.MMMM(lang).format(day)}) };
    }

    String name(Season s) => s == Season.ramadan ? l10n.get('sjRamadan') : seasonName(l10n, s);
    Widget row(List<Season> of) => LayoutBuilder(
          builder: (context, box) => Stack(children: [
            ExcludeSemantics(child: CustomPaint(size: Size(box.maxWidth, 84), painter: SeasonsPainter(of, rtl: rtl))),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final s in of)
                Expanded(
                  child: Semantics(
                    button: true,
                    label: '${name(s)}: ${when(s)}',
                    excludeSemantics: true,
                    child: TapScale(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        go(JarView(page: JarPageOf.start, season: s));
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(top: 87, left: 2, right: 2),
                        child: Column(children: [
                          Text(name(s), textAlign: TextAlign.center, style: noteHand(context, size: 19, color: context.myInk)),
                          Text(when(s), textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: context.pencil, height: 1.25)),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ]),
        );
    final done = [for (final j in doc.jars.reversed) if (j.given.isNotEmpty) j];
    return Padding(
      padding: _pad,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        context.big(l10n.get('sjPick')),
        _gap,
        row(moon),
        const SizedBox(height: 14),
        row(const [Season.school, Season.winter, Season.own]),
        const SizedBox(height: 10),
        Center(child: context.soft(l10n.get('sjIdeas'), () => go(JarView(page: JarPageOf.ideas, day: dayKey(now))), small: true)),
        if (done.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(l10n.get('sjPast'), style: noteHand(context, size: 20, color: context.myInk)),
          for (final j in done)
            Row(children: [
              const Icon(Icons.check_rounded, size: 18, color: Color(0xFF4F8F6E)),
              const SizedBox(width: 8),
              Expanded(child: Text('${jarName(l10n, j)} ${DateTime.parse(j.given).year}${j.to.isEmpty ? '' : ': ${j.to}'}', style: context.text.bodyLarge?.copyWith(color: context.pencil, height: 1.45))),
              Semantics(
                button: true,
                label: '${l10n.get('talkRub')}: ${jarName(l10n, j)}',
                excludeSemantics: true,
                child: TapScale(
                  onTap: () {
                    PaperSounds.play(PaperSound.crinkle);
                    offerUndo(ScaffoldMessenger.of(context), l10n, jarName(l10n, j), ref.read(seasonJarProvider.notifier).remove(j.id));
                  },
                  child: SizedBox(width: 46, height: 46, child: Center(child: PageMark.eraser())),
                ),
              ),
            ]),
        ],
      ]),
    );
  }
}

/// Beginning one: what it's for, where that is theirs to say, and how often.
class _Start extends ConsumerStatefulWidget {
  final Season season;
  const _Start(this.season, {super.key});

  @override
  ConsumerState<_Start> createState() => _StartState();
}

class _StartState extends ConsumerState<_Start> {
  final _name = TextEditingController();
  JarPace _pace = JarPace.friday;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), s = widget.season, own = s == Season.own;
    return Padding(
      padding: _pad,
      child: ListenableBuilder(
        listenable: _name,
        builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Shelf(season: s, name: own && _name.text.trim().isNotEmpty ? _name.text.trim() : seasonName(l10n, s)),
          if (own) ...[
            context.big(l10n.get('sjWhat')),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: TextField(controller: _name, maxLength: 24, textAlign: TextAlign.center, style: noteHand(context, size: 23, color: context.myInk), decoration: _line(context, l10n.get('sjWhatHint')))),
            _gap,
          ],
          context.big(l10n.get('sjWhen')),
          _words([for (final p in JarPace.values) InkWord(l10n.get('sjPace_${p.name}'), on: _pace == p, patch: _green, onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _pace = p);
          })]),
          const SizedBox(height: 4),
          context.plain(l10n.get(const {Season.ramadan, Season.adha}.contains(s) ? 'sjMoney_${s.name}' : 'sjMoney')),
          _gap,
          _words([
            Opacity(
              opacity: own && _name.text.trim().isEmpty ? 0.45 : 1,
              child: InkWord(l10n.get('sjShelf'), on: true, patch: _honey, onTap: () {
                if (own && _name.text.trim().isEmpty) return;
                FocusScope.of(context).unfocus();
                HapticFeedback.mediumImpact();
                PaperSounds.play(PaperSound.check);
                ref.read(seasonJarProvider.notifier).start(s, _pace, ref.read(timeProvider), name: own ? _name.text : '');
                ref.read(jarViewProvider.notifier).state = const JarView();
              }),
            ),
            context.soft(l10n.get('sjBack', her: her), () => ref.read(jarViewProvider.notifier).state = const JarView(page: JarPageOf.pick)),
          ]),
        ]),
      ),
    );
  }
}

InputDecoration _line(BuildContext context, String hint) {
  final rule = UnderlineInputBorder(borderSide: BorderSide(color: context.palette.ruled));
  return InputDecoration(hintText: hint, hintStyle: noteHand(context, size: 21, color: context.pencil.withValues(alpha: 0.8)), isDense: true, filled: false, counterText: '', contentPadding: const EdgeInsets.symmetric(vertical: 8), border: rule, enabledBorder: rule);
}

/// The jar on the shelf: putting in, having enough, opening it, and giving.
class _Jar extends ConsumerStatefulWidget {
  final ShownJar shown;
  const _Jar(this.shown, {super.key});

  @override
  ConsumerState<_Jar> createState() => _JarState();
}

class _JarState extends ConsumerState<_Jar> {
  final _to = TextEditingController();
  bool _other = false;

  @override
  void dispose() {
    _to.dispose();
    super.dispose();
  }

  SeasonJar get _jar => widget.shown.jar;
  SeasonJarNotifier get _jars => ref.read(seasonJarProvider.notifier);

  void _tick([PaperSound sound = PaperSound.check]) {
    HapticFeedback.lightImpact();
    PaperSounds.play(sound);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), now = ref.watch(timeProvider);
    return Padding(
      padding: _pad,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: switch (widget.shown.stage) {
        JarStage.filling || JarStage.full => _filling(l10n, now),
        JarStage.night => _night(l10n, now),
        JarStage.open => _opened(l10n, now),
        JarStage.given => _given(l10n, now),
      }),
    );
  }

  /// A word of the season's own where it has one, else the one for any jar.
  String _of(AppLocalizations l10n, String key) {
    final own = '${key}_${_jar.season.name}', text = l10n.get(own);
    return text == own ? l10n.get(key) : text;
  }

  List<Widget> _filling(AppLocalizations l10n, DateTime now) {
    final her = ref.watch(speaksToHerProvider), offset = ref.watch(hijriOffsetProvider), today = _jar.on(now), full = widget.shown.stage == JarStage.full;
    final ramadan = _jar.season == Season.ramadan, comes = ramadan ? _jar.comes(offset) : null;
    final left = comes == null ? 999 : DateTime.utc(comes.year, comes.month, comes.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays, weeks = (left / 7).round();
    return [
      _Shelf(season: _jar.season, name: jarName(l10n, _jar), bits: _jar.count.clamp(0, 25), grown: _jar.grown(offset), ribbon: full),
      if (full) ...[
        context.hand(_of(l10n, 'sjFull')),
        context.plain(_of(l10n, 'sjFullHow')),
        _gap,
        _words([
          InkWord(l10n.get('sjUsed'), on: true, patch: _honey, onTap: () {
            _tick();
            _jars.give(_jar.id, now);
          }),
          context.soft(l10n.get('sjStill'), () {
            _tick(PaperSound.crinkle);
            _jars.full(_jar.id, null);
          }),
        ]),
      ] else ...[
        if (today) ...[
          context.hand(_of(l10n, 'sjIn')),
          _words([
            context.soft(l10n.get('sjRub', her: her), () {
              _tick(PaperSound.crinkle);
              _jars.put(_jar.id, now, false);
            }, small: true),
            if (!ramadan) _enough(l10n, now),
          ]),
        ] else ...[
          if (left <= 7) ...[
            context.hand(l10n.get('sjSoon')),
            context.plain(l10n.get('sjSoonHow')),
          ] else if (_jar.missed(now)) context.hand(_of(l10n, 'sjHello')),
          _gap,
          _words([
            InkWord(l10n.get('sjPut'), on: true, patch: _honey, onTap: () {
              _tick();
              _jars.put(_jar.id, now, true);
            }),
            if (!ramadan && _jar.count > 0) _enough(l10n, now),
          ]),
          // how it works, until they have the way of it
          if (_jar.count < 3) ...[const SizedBox(height: 4), context.plain(_of(l10n, 'sjHow'))],
        ],
        if (ramadan && left > 7 && weeks >= 2 && !_jar.missed(now)) ...[_gap, context.hand(weeks == 2 ? l10n.get('sjComes2') : l10n.fmt('sjComes', {'n': weeks}), size: 20)],
      ],
      const SizedBox(height: 18),
      Center(
        child: context.soft(l10n.get('sjDown'), () {
          PaperSounds.play(PaperSound.crinkle);
          offerUndo(ScaffoldMessenger.of(context), l10n, l10n.get('sjDowned'), _jars.remove(_jar.id));
        }, small: true),
      ),
    ];
  }

  Widget _enough(AppLocalizations l10n, DateTime now) => InkWord(l10n.get('sjEnough'), patch: _green, onTap: () {
        HapticFeedback.mediumImpact();
        PaperSounds.play(PaperSound.check);
        _jars.full(_jar.id, now);
      });

  List<Widget> _night(AppLocalizations l10n, DateTime now) {
    final first = ref.watch(ramadanNightProvider);
    return [
      context.big(l10n.get(first ? 'sjNight' : 'sjWaits')),
      const SizedBox(height: 4),
      context.plain(l10n.get(first ? 'sjNightHow' : 'sjWaitsHow')),
      _gap,
      _words([
        InkWord(l10n.get('sjOpen'), on: true, patch: _honey, onTap: () {
          HapticFeedback.mediumImpact();
          PaperSounds.play(PaperSound.crinkle);
          _jars.open(_jar.id, now);
        }),
        // the moon wasn't seen there: the page goes back to what it was
        if (first) context.soft(l10n.get('sjTomorrow'), () => ref.read(jarViewProvider.notifier).state = JarView(page: JarPageOf.ideas, day: dayKey(now))),
      ]),
    ];
  }

  List<Widget> _opened(AppLocalizations l10n, DateTime now) {
    final set = {for (final k in const ['known', 'iftar', 'charity']) l10n.get('sjTo_$k')};
    final own = _other || (_jar.to.isNotEmpty && !set.contains(_jar.to));
    if (own && _to.text.isEmpty && !set.contains(_jar.to)) _to.text = _jar.to;
    return [
      context.big(l10n.get('sjKareem')),
      const SizedBox(height: 4),
      context.plain(l10n.get('sjWho')),
      _words([
        for (final t in set)
          InkWord(t, on: !own && _jar.to == t, patch: _green, onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _other = false);
            _jars.choose(_jar.id, t);
          }),
        InkWord(l10n.get('sjTo_other'), on: own, patch: _green, onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _other = true);
          _jars.choose(_jar.id, _to.text);
        }),
      ]),
      if (own) Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: TextField(controller: _to, maxLength: 40, textAlign: TextAlign.center, style: noteHand(context, size: 22, color: context.myInk), decoration: _line(context, l10n.get('sjToHint')), onChanged: (t) => _jars.choose(_jar.id, t))),
      if (_jar.to.isNotEmpty) ...[
        _gap,
        context.plain(l10n.get('sjCarry')),
        _reached(l10n, now),
      ],
    ];
  }

  Widget _reached(AppLocalizations l10n, DateTime now) {
    final done = _jar.given.isNotEmpty;
    return Semantics(
      button: true,
      checked: done,
      label: l10n.get('sjGiven'),
      excludeSemantics: true,
      child: TapScale(
        scale: 0.98,
        onTap: () {
          done ? HapticFeedback.lightImpact() : _tick();
          _jars.give(_jar.id, done ? null : now);
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(mainAxisAlignment: done ? MainAxisAlignment.start : MainAxisAlignment.center, children: [
            SketchCheckbox(checked: done, color: _green, boxColor: context.pencil, size: 24),
            const SizedBox(width: 10),
            Flexible(child: Text(l10n.get('sjGiven'), style: noteHand(context, size: 21, color: context.myInk))),
          ]),
        ),
      ),
    );
  }

  List<Widget> _given(AppLocalizations l10n, DateTime now) {
    final ramadan = _jar.season == Season.ramadan;
    return [
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Stack(clipBehavior: Clip.none, children: [
          SizedBox(
            width: double.infinity,
            child: StickyNote(
              color: const Color(0xFFFBE3A6),
              angle: -0.012,
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l10n.get(ramadan ? 'sjGood_ramadan' : 'sjGood'), style: noteHand(context, size: 18)),
                Text(ramadan && _jar.to.isNotEmpty ? _jar.to : jarName(l10n, _jar), style: noteHand(context, size: 25, color: noteNavy)),
              ]),
            ),
          ),
          const PositionedDirectional(top: -9, start: 0, end: 0, child: Center(child: WashiTape(color: Color(0xFF8FA4D0), width: 66, height: 20, angle: -0.05))),
        ]),
      ),
      const SizedBox(height: 10),
      if (ramadan)
        _reached(l10n, now)
      else
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: context.soft(l10n.get('sjStill'), () {
            _tick(PaperSound.crinkle);
            _jars.give(_jar.id, null);
          }, small: true),
        ),
      const SizedBox(height: 4),
      Text(l10n.get(ramadan ? 'sjThanks' : 'sjThanksOwn'), style: noteHand(context, size: 20, color: context.coachInk)),
      const SizedBox(height: 10),
      Wrap(spacing: 16, children: [
        context.soft(l10n.get('sjIdeas'), () => ref.read(jarViewProvider.notifier).state = JarView(page: JarPageOf.ideas, day: dayKey(now)), small: true),
        context.soft(l10n.get('sjMore'), () => ref.read(jarViewProvider.notifier).state = const JarView(page: JarPageOf.pick), small: true),
      ]),
    ];
  }
}
