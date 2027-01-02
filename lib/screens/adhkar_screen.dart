import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../widgets/illustrations/figures.dart';
import '../data/adhkar.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import '../data/quran/quran_text.dart' show openTanween;
import '../l10n/app_localizations.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../logic/room_map.dart';
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/journal/doodle_icons.dart';
import '../widgets/journal/page_header.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/revelation/mint_note.dart';
import '../widgets/revelation/room_round.dart';
import '../widgets/sky/sky_strip.dart';
import '../widgets/ui/motion.dart';

/// The morning, evening or sleep adhkar, one to a page. A tap anywhere counts one;
/// when a dhikr is complete the next page comes up by itself.
class AdhkarScreen extends ConsumerStatefulWidget {
  final AdhkarTime time;
  const AdhkarScreen(this.time, {super.key});

  static Future<void> open(BuildContext context, AdhkarTime time) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => AdhkarScreen(time)));

  @override
  ConsumerState<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends ConsumerState<AdhkarScreen> {
  static const _key = 'adhkarProgress'; // where the user stopped, today only

  late final List<Dhikr> _list = adhkarFor(widget.time);
  // Said after midnight, the sleep adhkar are still those of the day before.
  late final DateTime _date = DateTime.now().subtract(Duration(hours: widget.time == AdhkarTime.sleep ? 5 : 0));
  late final String _day = dayKey(_date);
  late final Map<String, int> _said = _load();
  late final PageController _pages = PageController(initialPage: _firstOpen.clamp(0, _list.length));
  late int _page = _firstOpen.clamp(0, _list.length);

  String get _part => widget.time.name;
  int _count(Dhikr d) => _said[d.id] ?? 0;
  bool _isDone(Dhikr d) => _count(d) >= d.times;
  int get _firstOpen => _list.indexWhere((d) => !_isDone(d));

  Map<String, int> _load() {
    final saved = Hive.box('settings').get(_key);
    if (saved is! Map || saved['for'] != '$_day $_part') return {};
    final said = {
      for (final e in saved.entries)
        if (e.value is int) '${e.key}': e.value as int,
    };
    // Finished already: start over rather than open on the last page.
    return _list.every((d) => (said[d.id] ?? 0) >= d.times) ? {} : said;
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _tap() {
    if (_page >= _list.length) return;
    final d = _list[_page];
    if (_isDone(d)) return _next();
    setState(() => _said[d.id] = _count(d) + 1);
    Hive.box('settings').put(_key, {'for': '$_day $_part', ..._said});
    if (_isDone(d)) {
      HapticFeedback.mediumImpact();
      if (_list.every(_isDone)) _record();
      final page = _page;
      Future.delayed(const Duration(milliseconds: 650), () {
        if (mounted && _page == page) _next();
      });
    } else {
      HapticFeedback.selectionClick();
    }
  }

  void _next() {
    // A page skipped on the way comes back before the end.
    final open = _list.indexWhere((d) => !_isDone(d), _page + 1);
    final to = open >= 0 ? open : (_firstOpen >= 0 && _page == _list.length - 1 ? _firstOpen : (_firstOpen < 0 ? _list.length : _page + 1));
    _pages.animateToPage(to, duration: const Duration(milliseconds: 480), curve: Curves.easeInOutCubic);
  }

  /// Ticks their day's adhkar, whichever day is open in the journal.
  void _record() {
    if (!DateUtils.isSameDay(ref.read(currentDateProvider), _date)) {
      ref.read(currentDateProvider.notifier).state = _date;
    }
    if (ref.read(dailyEntryProvider).azkar[_part] != true) ref.read(dailyEntryProvider.notifier).updateAzkar(_part, true);
  }

  /// Before sleep it is quieter: one dhikr on its note, and one button.
  Widget _sleep(BuildContext context, AppLocalizations l10n, AppPalette p) {
    final open = _page < _list.length ? _list[_page] : null, left = open == null ? 0 : open.times - _count(open);
    return QuietPlace(
      child: Scaffold(
        backgroundColor: p.paper,
        body: PaperBackground(
          child: SafeArea(
            child: Column(children: [
              Row(children: [
                const BackButton(),
                Expanded(child: Text(l10n.get('sleepAzkar'), textAlign: TextAlign.center, style: bigTitle(context, size: 24))),
                const SizedBox(width: 48),
              ]),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemCount: _list.length + (_list.every(_isDone) ? 1 : 0),
                  itemBuilder: (context, i) => i == _list.length ? _Finished(widget.time) : _SleepPage(dhikr: _list[i], said: _count(_list[i]), onTap: _tap),
                ),
              ),
              if (open != null) ...[
                Text(
                  [l10n.fmt('slOf', {'n': _page + 1, 'm': _list.length}), if (open.times > 1 && left > 0) l10n.fmt('slLeft', {'n': left})].join(' · '),
                  style: context.text.titleMedium?.copyWith(color: p.muted),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 22),
                  child: InkButton(label: '${left == 0 ? '✓ ' : ''}${l10n.get('calmSaid')}', onPressed: _tap),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final done = _list.where(_isDone).length;
    if (widget.time == AdhkarTime.sleep) return _sleep(context, l10n, p);
    return QuietPlace(child: Scaffold(
      backgroundColor: p.paper,
      body: PaperBackground(
        margin: false,
        spacing: 30,
        child: Column(
          children: [
            const CoverStrip(),
            const SkyStrip(low: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.page, 10, AppSpace.page, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                    icon: Doodle(Icons.arrow_back_rounded, color: p.ink),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Text(l10n.get('${_part}Azkar'), style: context.text.headlineSmall?.copyWith(color: p.ink)),
                  ),
                  Text('$done / ${_list.length}', style: context.text.titleMedium?.copyWith(color: p.muted)),
                  const SizedBox(width: 8),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                onPageChanged: (i) => setState(() => _page = i),
                itemCount: _list.length + (_list.every(_isDone) ? 1 : 0),
                itemBuilder: (context, i) => i == _list.length
                    ? _Finished(widget.time)
                    : _DhikrPage(dhikr: _list[i], said: _count(_list[i]), onTap: _tap),
              ),
            ),
          ],
        ),
      ),
    ));
  }
}

/// A sleep dhikr: the guide in the room at this hour, and the words on a note.
class _SleepPage extends ConsumerWidget {
  final Dhikr dhikr;
  final int said;
  final VoidCallback onTap;
  const _SleepPage({required this.dhikr, required this.said, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), lang = ref.watch(localeProvider).languageCode, high = MediaQuery.sizeOf(context).height;
    final length = dhikr.text.length, long = length > 220;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 8, 28, 12),
          child: Column(children: [
            RoomRound(RoomNook.seat, dhikr.quran ? CoachMood.care : CoachMood.dua, size: (high * (long ? 0.17 : 0.25)).clamp(104.0, 216.0)),
            const SizedBox(height: 16),
            MintNote(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(l10n.get('rsSeek', her: ref.watch(speaksToHerProvider)), textAlign: TextAlign.center, style: noteHand(context, size: 17)),
                Text(
                  dhikr.quran ? openTanween(dhikr.text) : dhikr.text,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(color: noteInk, fontFamily: dhikr.quran ? 'Amiri Quran' : 'Amiri', fontSize: long ? 20 : (length > 110 ? 23 : 26), height: dhikr.quran ? 2.0 : 1.85),
                ),
                const SizedBox(height: 2),
                Text(dhikr.source(lang), textAlign: TextAlign.center, style: noteHand(context)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _DhikrPage extends ConsumerWidget {
  final Dhikr dhikr;
  final int said;
  final VoidCallback onTap;
  const _DhikrPage({required this.dhikr, required this.said, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final done = said >= dhikr.times;
    final long = dhikr.text.length > 220;
    final base = TextStyle(color: p.ink, fontSize: long ? 23 : 28, height: dhikr.quran ? 2.1 : 1.95);
    return Semantics(
      button: true,
      label: l10n.fmt('adhkarSaid', {'n': said, 'of': dhikr.times}),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(26, 12, 26, 12),
                  child: Column(
                    children: [
                      Text(
                        dhikr.quran ? openTanween(dhikr.text) : dhikr.text,
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                        style: base.copyWith(fontFamily: dhikr.quran ? 'Amiri Quran' : 'Amiri'),
                      ),
                      const SizedBox(height: 14),
                      Text(dhikr.source(lang), textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: p.muted)),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(bottom: 22 + MediaQuery.paddingOf(context).bottom, top: 8),
              child: TweenAnimationBuilder<double>(
                key: ValueKey(said),
                tween: Tween(begin: said == 0 ? 1 : 1.09, end: 1),
                duration: AppMotion.medium,
                curve: Curves.easeOutBack,
                builder: (context, v, child) => Transform.scale(scale: v, child: child),
                child: SketchRing(
                  progress: said / dhikr.times,
                  size: 112,
                  stroke: 4,
                  color: done ? p.success : p.accent,
                  track: p.border.withValues(alpha: 0.6),
                  seed: 303,
                  child: done
                      ? Doodle(Icons.check_rounded, size: 44, color: p.success)
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('${dhikr.times - said}', style: context.text.displaySmall?.copyWith(color: p.ink, height: 1)),
                            Text(l10n.get(said == 0 ? 'tap' : 'adhkarLeft'), style: context.text.labelMedium?.copyWith(color: p.muted)),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Finished extends StatelessWidget {
  final AdhkarTime time;
  const _Finished(this.time);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: CoachMoment(
          scene: CoachScene.hello,
          doing: time == AdhkarTime.sleep ? CoachMood.sleepy : CoachMood.happy,
          title: l10n.get('adhkarDone'),
          line: l10n.get(switch (time) { AdhkarTime.morning => 'adhkarDoneAm', AdhkarTime.evening => 'adhkarDonePm', AdhkarTime.sleep => 'adhkarDoneSleep' }),
          button: l10n.get('adhkarBack'),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
    );
  }
}

/// "Read them": opens the adhkar from today's page.
class ReadAdhkarButton extends StatelessWidget {
  final AdhkarTime time;
  final Color color;
  const ReadAdhkarButton(this.time, {super.key, required this.color});

  @override
  Widget build(BuildContext context) => Center(
        child: TapScale(
          onTap: () => AdhkarScreen.open(context, time),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Doodle(Icons.menu_book_rounded, size: 18, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(AppLocalizations.of(context).get('adhkarRead'),
                    style: context.text.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
      );
}
