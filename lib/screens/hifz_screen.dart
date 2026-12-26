import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/quran_data.dart';
import '../l10n/app_localizations.dart';
import '../logic/hifz.dart';
import '../logic/prayer_schedule.dart' show currentTime;
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../services/notification_service.dart';
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/dashboard/door_pill.dart';
import '../widgets/habits/my_habits_card.dart' show clockOf;
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/coach.dart' show CoachMood;
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/illustrations/habit_icons.dart' show mushafPainter;
import '../widgets/illustrations/hifz_icons.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/paper_button.dart';
import '../widgets/ui/picture_card.dart';
import '../widgets/ui/undo.dart';

const hifzColor = Color(0xFF3F8F6B);

String _verses(AppLocalizations l10n, int a, int b) => a == b ? l10n.fmt('hzVerse', {'a': a}) : l10n.fmt('hzVerses', {'a': a, 'b': b});

/// The way in from the Quran section.
class HifzDoor extends ConsumerWidget {
  const HifzDoor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final key = ref.watch(hifzProvider).isEmpty ? 'hzDoor' : (ref.watch(hifzDueProvider) ? 'hzDoorDue' : 'hzTitle');
    return DoorPill(
      painter: booksPainter,
      color: hifzColor,
      label: l10n.get(key, her: ref.watch(speaksToHerProvider)),
      seed: 47,
      onTap: () => HifzScreen.open(context),
    );
  }
}

/// «الحفظ والمراجعة»: a few verses a day, and the old ones brought back before
/// they slip. The verses themselves are read from the user's own mushaf.
class HifzScreen extends ConsumerStatefulWidget {
  const HifzScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const HifzScreen()));

  @override
  ConsumerState<HifzScreen> createState() => _HifzScreenState();
}

class _HifzScreenState extends ConsumerState<HifzScreen> {
  int _more = 0; // reviews asked for beyond today's share
  String? _said; // the coach's answer to the last tap
  CoachMood? _mood;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _set(Hifz next, {String? said, CoachMood? mood}) {
    ref.read(hifzProvider.notifier).set(next);
    setState(() {
      _said = said;
      _mood = mood;
    });
    // up to the coach, who has something to say about it
    if (said != null && _scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 450), curve: Curves.easeOut);
  }

  void _undoTo(Hifz was, String text) {
    final kept = ref.read(hifzProvider.notifier);
    offerUndo(ScaffoldMessenger.of(context), AppLocalizations.of(context), text, () {
      if (kept.mounted) kept.set(was);
      if (mounted) setState(() => _said = _mood = null);
    });
  }

  void _review(HifzPart part, bool firm) {
    HapticFeedback.lightImpact();
    if (firm) PaperSounds.play(PaperSound.check);
    final l10n = AppLocalizations.of(context), lang = ref.read(localeProvider).languageCode;
    final now = currentTime(ref), was = ref.read(hifzProvider);
    final gap = reviewGaps[part.reviewed(now, firm: firm).step];
    final said = firm ? l10n.fmt('hzFirmSaid', {'d': countOf(gap, lang, of: dayWords)}) : l10n.get('hzShakySaid');
    _set(was.review(part, now, firm: firm), said: said, mood: firm ? CoachMood.cheer : CoachMood.care);
    _undoTo(was, '${surahName(part.surah, lang)} · ${l10n.get(firm ? 'hzFirm' : 'hzShaky')}');
  }

  void _learn() {
    HapticFeedback.mediumImpact();
    PaperSounds.play(PaperSound.check);
    final l10n = AppLocalizations.of(context), lang = ref.read(localeProvider).languageCode, her = ref.read(speaksToHerProvider);
    final now = currentTime(ref), was = ref.read(hifzProvider), next = was.learn(now), s = was.surah!;
    final finished = next.surah == null;
    _set(next,
        said: finished ? l10n.fmt('hzSurahDone', {'s': surahName(s, lang)}, her: her) : l10n.get('hzLearnedSaid'),
        mood: finished ? CoachMood.hug : CoachMood.cheer);
    _undoTo(was, '${surahName(s, lang)} · ${l10n.get('hzFresh')}');
  }

  Future<void> _pick(bool known) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SurahPicker(known: known)));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final h = ref.watch(hifzProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.get('hzTitle'))),
      body: SingleChildScrollView(
        controller: _scroll,
        child: PaperBackground(
          kind: PaperKind.ruled,
          margin: false,
          child: Container(
            constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).height),
            padding: const EdgeInsets.fromLTRB(AppSpace.page, 12, AppSpace.page, 70),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: h.isEmpty ? _empty(context) : _today(context, h)),
          ),
        ),
      ),
    );
  }

  List<Widget> _empty(BuildContext context) {
    final l10n = AppLocalizations.of(context), p = context.palette, her = ref.watch(speaksToHerProvider);
    return [
      const Center(child: CoachPicture(CoachScene.hello, size: 210, doing: CoachMood.read)),
      const SizedBox(height: 10),
      Text(l10n.get('hzStart'), textAlign: TextAlign.center, style: bigTitle(context)),
      const SizedBox(height: 8),
      Text(l10n.get('hzStartLine'), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.muted, height: 1.5)),
      const SizedBox(height: 22),
      PicturePairs([
        PictureCard(look: (mushafPainter, hifzColor), size: 116, label: l10n.get('hzNew'), line: l10n.get('hzNewLine'), onTap: () => _pick(false)),
        PictureCard(look: (booksPainter, bookColors[1]), size: 116, seed: 3, label: l10n.get('hzKnown', her: her), line: l10n.get('hzKnownLine', her: her), onTap: () => _pick(true)),
      ]),
    ];
  }

  List<Widget> _today(BuildContext context, Hifz h) {
    final l10n = AppLocalizations.of(context), p = context.palette;
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider);
    final now = currentTime(ref), reviews = h.reviewsOn(now, more: _more), fresh = h.newOn(now);
    final done = reviews.isEmpty && fresh == null;
    final title = _said ?? l10n.get(done ? 'hzDone' : (reviews.isNotEmpty ? 'hzReviewFirst' : 'hzNewTime'));
    return [
      Center(child: CoachPicture(done ? CoachScene.proud : CoachScene.hello, size: 180, doing: _mood ?? (done ? null : CoachMood.read))),
      const SizedBox(height: 8),
      Semantics(liveRegion: true, child: Text(title, textAlign: TextAlign.center, style: bigTitle(context, size: 25))),
      if (done) ...[
        const SizedBox(height: 6),
        Text(l10n.get('hzDoneLine', her: her), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.muted, height: 1.45)),
      ],
      if (reviews.isNotEmpty) ...[const SizedBox(height: 18), _reviewCard(context, reviews.first, reviews.length, lang, her)],
      if (fresh != null) ...[const SizedBox(height: 18), _newCard(context, h, fresh, lang, her)],
      if (reviews.isEmpty && h.waiting(now).isNotEmpty) ...[
        const SizedBox(height: 16),
        Center(child: PaperButton(label: l10n.get('hzMore'), color: hifzColor, onTap: () => setState(() => _more = math.max(0, h.reviewedOn(now) - Hifz.mostReviews) + 1))),
      ],
      if (h.surah == null) ...[
        const SizedBox(height: 18),
        Center(child: PaperButton(label: l10n.get('hzNext'), color: hifzColor, filled: done, onTap: () => _pick(false))),
      ],
      if (h.parts.isNotEmpty) ..._shelf(context, h, now, lang),
      const SizedBox(height: 26),
      _reminder(context, h, her),
      const SizedBox(height: 8),
      Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
        TextButton(onPressed: () => _pick(true), child: Text(l10n.get('hzAddKnown', her: her), style: context.text.titleSmall?.copyWith(color: p.pen))),
        if (h.surah != null) ...[
          TextButton(onPressed: () => _pick(false), child: Text(l10n.get('hzChange'), style: context.text.titleSmall?.copyWith(color: p.pen))),
          TextButton(
            onPressed: () {
              _set(h.stop());
              _undoTo(h, l10n.get('hzStopped', her: her));
            },
            child: Text(l10n.get('hzStop'), style: context.text.titleSmall?.copyWith(color: p.muted)),
          ),
        ],
      ]),
    ];
  }

  Widget _card(BuildContext context, Color color, int seed, String tag, List<Widget> children) => SketchBorder(
        color: color,
        width: 2.2,
        seed: seed,
        fill: Color.alphaBlend(color.withValues(alpha: 0.13), context.palette.card),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tag, style: context.text.titleSmall?.copyWith(color: Color.lerp(color, context.palette.ink, 0.35))),
          ...children,
        ]),
      );

  Widget _reviewCard(BuildContext context, HifzPart part, int left, String lang, bool her) {
    final l10n = AppLocalizations.of(context), p = context.palette, color = bookColor(part.surah);
    return _card(context, color, 31, '${l10n.get('hzOld')}${left > 1 ? ' · $left' : ''}', [
      Row(children: [
        Transform.rotate(angle: -0.09, child: _Spine(part.surah, lang, strength: part.strength, learned: 1, height: 120)),
        const SizedBox(width: 18),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(surahName(part.surah, lang), style: bigTitle(context, size: 26)),
            Text(_verses(l10n, part.from, part.to), style: context.text.titleMedium?.copyWith(color: p.ink)),
            const SizedBox(height: 6),
            Text(l10n.get('hzRecite', her: her), style: context.text.bodyLarge?.copyWith(color: p.muted, height: 1.4)),
          ]),
        ),
      ]),
      const SizedBox(height: 14),
      Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 10, children: [
        PaperButton(label: l10n.get('hzFirm'), color: hifzColor, filled: true, onTap: () => _review(part, true)),
        PaperButton(label: l10n.get('hzShaky'), color: const Color(0xFFB8672A), onTap: () => _review(part, false)),
      ]),
    ]);
  }

  Widget _newCard(BuildContext context, Hifz h, (int, int) part, String lang, bool her) {
    final l10n = AppLocalizations.of(context), p = context.palette, s = h.surah!;
    final n = ayahCounts[s - 1], firm = {for (final x in h.parts) if (x.surah == s) for (var v = x.from; v <= x.to; v++) v: x.strength};
    return _card(context, hifzColor, 32, l10n.get('hzFresh'), [
      Row(children: [
        const Illustration(painter: mushafPainter, color: hifzColor, size: 84),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(surahName(s, lang), style: bigTitle(context, size: 26)),
            Text(_verses(l10n, part.$1, part.$2), style: context.text.titleMedium?.copyWith(color: p.ink)),
            Text(l10n.fmt('hzEach', {'n': countOf(h.perDay, lang, of: ayahWords), 'd': countOf(h.daysLeft, lang, of: dayWords)}),
                style: context.text.bodyMedium?.copyWith(color: p.muted)),
          ]),
        ),
      ]),
      const SizedBox(height: 10),
      Semantics(
        label: l10n.fmt('hzLearnedOf', {'n': h.learnedIn(s), 't': n}),
        child: LayoutBuilder(
          builder: (_, box) => CustomPaint(
            size: Size(box.maxWidth, VersesPainter.heightFor(n, box.maxWidth)),
            painter: VersesPainter(
                verses: n, strength: (v) => firm[v] ?? -1, today: part, color: hifzColor, ink: p.ink, number: context.text.titleSmall!, way: Directionality.of(context)),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Text(l10n.get(part.$1 == part.$2 ? 'hzLearnHowOne' : 'hzLearnHow', her: her), textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: p.muted, height: 1.4)),
      const SizedBox(height: 12),
      Center(child: PaperButton(label: l10n.get(part.$1 == part.$2 ? 'hzLearnedOne' : 'hzLearned'), color: hifzColor, filled: true, onTap: _learn)),
    ]);
  }

  List<Widget> _shelf(BuildContext context, Hifz h, DateTime now, String lang) {
    final l10n = AppLocalizations.of(context), p = context.palette;
    final waiting = {for (final x in h.waiting(now)) x.surah}, books = h.known.toList()..sort();
    return [
      const SizedBox(height: 30),
      Text(l10n.get('hzShelf'), textAlign: TextAlign.center, style: context.text.headlineSmall?.copyWith(color: p.ink)),
      Text(l10n.get('hzShelfLine'), textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.4)),
      const SizedBox(height: 14),
      LayoutBuilder(builder: (context, box) {
        const wide = 50.0;
        final across = math.max(1, ((box.maxWidth - 16) / wide).floor());
        return Column(children: [
          for (var i = 0; i < books.length; i += across)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (final s in books.skip(i).take(across))
                      SizedBox(
                        width: wide,
                        child: Semantics(
                          button: true,
                          label: surahName(s, lang),
                          excludeSemantics: true,
                          onTap: () => _book(s),
                          child: TapScale(
                            onTap: () => _book(s),
                            child: Transform.rotate(
                              angle: waiting.contains(s) ? -0.08 : 0,
                              alignment: Alignment.bottomRight,
                              child: Center(child: _Spine(s, lang, strength: h.strengthOf(s), learned: h.learnedIn(s) / ayahCounts[s - 1], height: 104 + (s * 7) % 19)),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
                SketchBorder(color: const Color(0xFF6E4524), width: 1.8, seed: 70 + i, fill: const Color(0xFFB98350), child: const SizedBox(height: 11)),
              ]),
            ),
        ]);
      }),
    ];
  }

  /// One book taken off the shelf to look at.
  Future<void> _book(int s) {
    final l10n = AppLocalizations.of(context), lang = ref.read(localeProvider).languageCode;
    final h = ref.read(hifzProvider), now = currentTime(ref), today = DateTime(now.year, now.month, now.day);
    final due = DateTime.parse(h.parts.where((x) => x.surah == s).map((x) => x.due).reduce((a, b) => a.compareTo(b) < 0 ? a : b));
    final days = (due.difference(today).inHours / 24).round();
    final when = days <= 0 ? l10n.get('hzToday') : (days == 1 ? l10n.get('hzTomorrow') : l10n.fmt('hzIn', {'d': countOf(days, lang, of: dayWords)}));
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: context.palette.card,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _Spine(s, lang, strength: h.strengthOf(s), learned: h.learnedIn(s) / ayahCounts[s - 1], height: 130),
            const SizedBox(height: 10),
            Text(surahName(s, lang), style: bigTitle(context)),
            Text(l10n.fmt('hzLearnedOf', {'n': h.learnedIn(s), 't': ayahCounts[s - 1]}), style: context.text.titleMedium?.copyWith(color: context.palette.ink)),
            Text(l10n.fmt('hzNextReview', {'d': when}), style: context.text.titleMedium?.copyWith(color: context.palette.muted)),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                Navigator.of(sheet).pop();
                final was = ref.read(hifzProvider);
                _set((was.surah == s ? was.stop() : was).forget(s));
                _undoTo(was, l10n.get('hzTaken'));
              },
              child: Text(l10n.get('hzTakeOff'), style: context.text.titleSmall?.copyWith(color: context.palette.muted)),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _reminder(BuildContext context, Hifz h, bool her) {
    final l10n = AppLocalizations.of(context), at = h.remindAt;
    return Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 6, children: [
      Text(l10n.get('hzRemind', her: her), style: context.text.titleMedium?.copyWith(color: context.palette.ink)),
      PaperButton(
        label: at == null ? l10n.get('hzNoRemind') : clockOf(context, at),
        color: hifzColor,
        filled: at != null,
        onTap: () async {
          if (at != null) return ref.read(hifzProvider.notifier).set(ref.read(hifzProvider).remind(null));
          final messenger = ScaffoldMessenger.of(context);
          final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 20, minute: 30));
          if (t == null || !mounted) return;
          if (!await NotificationService.requestPermission()) {
            messenger.showSnackBar(SnackBar(content: Text(l10n.get('notifDenied'))));
            return;
          }
          if (mounted) ref.read(hifzProvider.notifier).set(ref.read(hifzProvider).remind(t.hour * 60 + t.minute));
        },
      ),
    ]);
  }
}

/// A book standing, its surah's name down the spine.
class _Spine extends StatelessWidget {
  final int surah;
  final String lang;
  final double strength, learned, height;
  const _Spine(this.surah, this.lang, {required this.strength, required this.learned, required this.height});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: height * 0.34,
        height: height,
        child: CustomPaint(
          painter: SpinePainter(bookColor(surah), strength, learned),
          child: RotatedBox(
            quarterTurns: 1,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 3),
              child: FittedBox(
                child: Text(surahName(surah, lang), textScaler: TextScaler.noScaling, style: context.text.titleMedium?.copyWith(color: const Color(0xFF1F2A44), height: 1.2)),
              ),
            ),
          ),
        ),
      );
}

/// Choosing a surah to learn, or all those already known. The short ones come
/// first, from the end of the mushaf, the way most people learn.
class SurahPicker extends ConsumerStatefulWidget {
  final bool known;
  const SurahPicker({super.key, required this.known});

  @override
  ConsumerState<SurahPicker> createState() => _SurahPickerState();
}

class _SurahPickerState extends ConsumerState<SurahPicker> {
  final _picked = <int>{};
  String _search = '';
  late int _perDay = ref.read(hifzProvider).perDay;

  /// The surahs that begin in juz 30, then in 29, then the rest as they come.
  static final _groups = () {
    int first(int juz) => surahNames.indexWhere((s) => s.ar == QuranData.juzToSurahsVector[juz]!.first['ar']) + 1;
    final amma = first(30), tabarak = first(29);
    return [
      (30, [for (var s = 114; s >= amma; s--) s]),
      (29, [for (var s = amma - 1; s >= tabarak; s--) s]),
      (0, [for (var s = 1; s < tabarak; s++) s]),
    ];
  }();

  static String _plain(String s) => s.toLowerCase().replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ة', 'ه').replaceAll('ى', 'ي').replaceAll(RegExp("[-' ]"), '');

  void _tap(int s) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_picked.contains(s)) {
        _picked.remove(s);
      } else {
        if (!widget.known) _picked.clear();
        _picked.add(s);
      }
    });
  }

  void _go() {
    PaperSounds.play(PaperSound.check);
    final now = currentTime(ref);
    var h = ref.read(hifzProvider);
    if (widget.known) {
      for (final s in _picked) {
        h = h.know(s, now);
      }
    } else {
      h = h.start(_picked.single, _perDay);
    }
    ref.read(hifzProvider.notifier).set(h);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), p = context.palette;
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider), h = ref.watch(hifzProvider);
    bool open(int s) => widget.known ? !h.known.contains(s) && h.surah != s : !h.whole(s);
    final find = _plain(_search);
    final rows = <Widget>[];
    for (final (juz, all) in _groups) {
      final list = [for (final s in all) if (find.isEmpty || _plain(surahName(s, 'ar')).contains(find) || _plain(surahName(s, 'en')).contains(find)) s];
      if (list.isEmpty) continue;
      rows.add(Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Text(juz == 0 ? l10n.get('hzRest') : l10n.fmt('hzJuz', {'n': juz}), textAlign: TextAlign.center, style: context.text.headlineSmall?.copyWith(color: p.ink)),
      ));
      for (var i = 0; i < list.length; i += 3) {
        rows.add(Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var j = i; j < i + 3; j++) ...[
                if (j > i) const SizedBox(width: 10),
                Expanded(child: j < list.length ? _tile(context, list[j], lang, open(list[j])) : const SizedBox()),
              ],
            ]),
          ),
        ));
      }
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.get(widget.known ? 'hzPickKnown' : 'hzPick', her: her))),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.page, 8, AppSpace.page, 4),
          child: TextField(
            decoration: InputDecoration(hintText: l10n.get('hzSearch')),
            style: context.text.titleMedium?.copyWith(color: p.ink),
            onChanged: (v) => setState(() => _search = v),
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? Center(child: Text(l10n.get('hzNoMatch'), style: context.text.titleMedium?.copyWith(color: p.muted)))
              : ListView.builder(padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, 24), itemCount: rows.length, itemBuilder: (_, i) => rows[i]),
        ),
        if (_picked.isNotEmpty) _agree(context, h, lang, her),
      ]),
    );
  }

  Widget _tile(BuildContext context, int s, String lang, bool open) {
    final p = context.palette, on = _picked.contains(s) || !open, color = bookColor(s);
    return Semantics(
      button: open,
      selected: on,
      child: Opacity(
        opacity: open ? 1 : 0.55,
        child: TapScale(
          onTap: open ? () => _tap(s) : () {},
          child: SketchBorder(
            color: on ? color : color.withValues(alpha: 0.5),
            width: on ? 2.6 : 1.6,
            seed: s,
            fill: Color.alphaBlend(color.withValues(alpha: on ? 0.42 : 0.15), p.card),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(surahName(s, lang), style: context.text.titleLarge?.copyWith(color: p.ink, height: 1.25))),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(countOf(ayahCounts[s - 1], lang, of: ayahWords), style: context.text.labelLarge?.copyWith(color: Color.lerp(p.ink, p.muted, 0.6)))),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _agree(BuildContext context, Hifz h, String lang, bool her) {
    final l10n = AppLocalizations.of(context), p = context.palette;
    final s = _picked.first, plan = widget.known ? null : h.start(s, _perDay);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(color: p.card, border: Border(top: BorderSide(color: p.border, width: 1.4))),
      padding: EdgeInsets.fromLTRB(AppSpace.page, 14, AppSpace.page, 14 + MediaQuery.paddingOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (plan != null) ...[
          Text(l10n.get('hzPerDay'), style: context.text.titleMedium?.copyWith(color: p.ink)),
          const SizedBox(height: 8),
          Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
            for (final n in const [1, 3, 5, 10])
              PaperButton(label: countOf(n, lang, of: ayahWords), color: hifzColor, filled: _perDay == n, onTap: () => setState(() => _perDay = n)),
          ]),
          const SizedBox(height: 10),
          Text(l10n.fmt('hzFinish', {'s': surahName(s, lang), 'd': countOf(plan.daysLeft, lang, of: dayWords)}, her: her),
              textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.muted)),
          const SizedBox(height: 10),
        ],
        PaperButton(label: l10n.get(widget.known ? 'hzPutUp' : 'hzBegin', her: her), color: hifzColor, filled: true, onTap: _go),
      ]),
    );
  }
}
