import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/docs/synced_doc.dart' show dayKey;
import '../l10n/app_localizations.dart';
import '../logic/prayer_schedule.dart' show currentTime;
import '../logic/swap.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/ai/quick_actions.dart' show showUrgeTimer;
import '../widgets/companion/coach_moment.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/calm_icons.dart';
import '../widgets/illustrations/coach.dart' show CoachMood;
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/illustrations/habit_icons.dart' show mushafPainter, prayingPainter;
import '../widgets/illustrations/held_icons.dart' show papersPainter;
import '../widgets/illustrations/pack_icons.dart' show breathPainter, earlyNightPainter, givingPainter, phoneAwayPainter;
import '../widgets/illustrations/scenes.dart' show duaaPainter;
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/paper_button.dart';
import '../widgets/ui/picture_card.dart';
import '../widgets/ui/undo.dart';

const swapColor = Color(0xFF4F9C95);

const _ownLook = (papersPainter, Color(0xFF8A7F6D));

(IlloPainterFn, Color) _fromLook(SwapFrom? x) => switch (x) {
      SwapFrom.lateNight => (earlyNightPainter, const Color(0xFF6C7BC4)),
      SwapFrom.phone => (phoneAwayPainter, const Color(0xFF5B86BD)),
      SwapFrom.anger => (kettlePainter, const Color(0xFFD2574B)),
      SwapFrom.smoking => (breathPainter, const Color(0xFF7DA35F)),
      SwapFrom.gossip => (whispersPainter, const Color(0xFFB77A9B)),
      SwapFrom.delay => (papersPainter, const Color(0xFFD9822F)),
      null => _ownLook,
    };

(IlloPainterFn, Color) _toLook(SwapTo x, bool her) => switch (x) {
      SwapTo.quran => (mushafPainter, const Color(0xFF3F8F6B)),
      SwapTo.istighfar => (beadsPainter, const Color(0xFF4F9C95)),
      SwapTo.twoRakahs => (prayingPainter(her: her), const Color(0xFF6C7BC4)),
      SwapTo.dua => (duaaPainter, const Color(0xFFD49A3A)),
      SwapTo.charity => (givingPainter, const Color(0xFFD9822F)),
      SwapTo.kindWord => (kindCallPainter, const Color(0xFFD95F6F)),
    };

/// «بدّل عادة بعادة»: one habit to leave, and a small good deed in its place,
/// with a time and a place. Leaving alone is hard; there's something to do
/// instead.
class SwapScreen extends ConsumerStatefulWidget {
  const SwapScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SwapScreen()));

  @override
  ConsumerState<SwapScreen> createState() => _SwapScreenState();
}

class _SwapScreenState extends ConsumerState<SwapScreen> {
  final _own = TextEditingController();
  bool _changing = false, _ownOn = false;
  SwapFrom? _from;
  SwapTo? _to;
  SwapAt? _at;
  SwapPlace? _place;

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  bool get _ready => (_from != null || (_ownOn && _own.text.trim().isNotEmpty)) && _to != null && _at != null && _place != null;

  void _change(Swap was) => setState(() {
        _changing = true;
        _from = was.from;
        _ownOn = was.from == null;
        _own.text = was.own;
        _to = was.to;
        _at = was.at;
        _place = was.place;
      });

  void _agree() {
    HapticFeedback.mediumImpact();
    PaperSounds.play(PaperSound.check);
    final was = ref.read(swapProvider);
    final own = _ownOn ? _own.text.trim() : '';
    ref.read(swapProvider.notifier).set(Swap(
          from: _ownOn ? null : _from,
          own: own,
          to: _to!,
          at: _at!,
          place: _place!,
          // another hour or deed for the same habit goes on from where it was
          done: was != null && was.from == (_ownOn ? null : _from) && was.own == own ? was.done : const {},
        ));
    setState(() => _changing = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final swap = ref.watch(swapProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.get('swTitle', her: ref.watch(speaksToHerProvider)))),
      body: SingleChildScrollView(
        child: PaperBackground(
          kind: PaperKind.ruled,
          margin: false,
          child: Container(
            constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).height),
            padding: EdgeInsets.fromLTRB(AppSpace.page, 12, AppSpace.page, 60 + MediaQuery.viewInsetsOf(context).bottom),
            child: swap == null || _changing ? _choose(context) : _agreed(context, swap),
          ),
        ),
      ),
    );
  }

  Widget _choose(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider);
    Widget head(String key) => Padding(
          padding: const EdgeInsets.only(top: 26, bottom: 12),
          child: Text(l10n.get(key, her: her), textAlign: TextAlign.center, style: context.text.headlineSmall?.copyWith(color: p.ink)),
        );
    Widget chip(String label, bool on, VoidCallback onTap, int seed) => Semantics(
          button: true,
          selected: on,
          child: TapScale(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(onTap);
            },
            child: SketchBorder(
              color: on ? swapColor : p.border,
              width: on ? 2.4 : 1.4,
              seed: seed,
              fill: on ? Color.alphaBlend(swapColor.withValues(alpha: 0.22), p.card) : p.card,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(label, style: context.text.titleMedium?.copyWith(color: p.ink)),
            ),
          ),
        );
    void pick(VoidCallback set) {
      HapticFeedback.selectionClick();
      setState(set);
    }

    final from = _ownOn || _from != null, to = _to;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Center(child: CoachPicture(CoachScene.hello, size: 170, doing: CoachMood.think)),
      const SizedBox(height: 8),
      Text(l10n.get('swLine', her: her), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.muted, height: 1.5)),
      head('swFrom'),
      PicturePairs([
        for (final x in SwapFrom.values)
          PictureCard(
            look: _fromLook(x),
            seed: x.index,
            size: 88,
            label: x.label.of(lang),
            on: !_ownOn && _from == x,
            onTap: () => pick(() {
              _from = x;
              _ownOn = false;
            }),
          ),
      ]),
      const SizedBox(height: 14),
      Center(child: chip(l10n.get('swOwn'), _ownOn, () {
        _ownOn = true;
        _from = null;
      }, 40)),
      if (_ownOn) ...[
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('swapOwn'),
          controller: _own,
          maxLength: 40,
          textAlign: TextAlign.center,
          decoration: InputDecoration(hintText: l10n.get('swOwnHint', her: her), counterText: ''),
          style: context.text.titleLarge?.copyWith(color: p.ink),
          onChanged: (_) => setState(() {}),
        ),
      ],
      if (from) ...[
        head('swTo'),
        PicturePairs([
          for (final x in SwapTo.values)
            PictureCard(
              look: _toLook(x, her),
              seed: x.index + 10,
              size: 88,
              label: x.label.of(lang),
              on: _to == x,
              onTap: () => pick(() {
                _to = x;
                if (_at?.fits(x) == false) _at = null;
                if (_place?.fits(x) == false) _place = null;
              }),
            ),
        ]),
      ],
      if (from && to != null) ...[
        head('swAt'),
        Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
          for (final x in SwapAt.values)
            if (x.fits(to)) chip(x.label.of(lang), _at == x, () => _at = x, 50 + x.index),
        ]),
        head('swPlace'),
        Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
          for (final x in SwapPlace.values)
            if (x.fits(to)) chip(x.label.of(lang), _place == x, () => _place = x, 60 + x.index),
        ]),
      ],
      if (_ready) ...[
        const SizedBox(height: 28),
        Center(child: PaperButton(label: l10n.get('swAgree'), color: swapColor, filled: true, onTap: _agree)),
      ],
      const SizedBox(height: 22),
      Text(l10n.get('heldPrivate'), textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: p.muted)),
    ]);
  }

  Widget _agreed(BuildContext context, Swap swap) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider);
    final now = currentTime(ref), done = swap.done.contains(dayKey(now));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(child: CoachPicture(done ? CoachScene.proud : CoachScene.hello, size: 190, doing: done ? null : CoachMood.thumb)),
      const SizedBox(height: 10),
      Text(l10n.get('swAgreed'), textAlign: TextAlign.center, style: bigTitle(context)),
      const SizedBox(height: 18),
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: PictureCard(look: _fromLook(swap.from), label: swap.leaving(lang), line: l10n.get('swInstead'), size: 100, onTap: null)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Center(child: SizedBox(width: 36, height: 30, child: CustomPaint(painter: _Arrow(p.ink, Directionality.of(context))))),
          ),
          Expanded(
            child: PictureCard(
              look: _toLook(swap.to, her),
              label: swap.to.label.of(lang),
              line: '${swap.at.label.of(lang)} ${swap.place.label.of(lang)}',
              size: 100,
              on: done,
              onTap: null,
            ),
          ),
        ]),
      ),
      const SizedBox(height: 22),
      Center(
        child: PaperButton(
          label: l10n.get(done ? 'swDone' : 'swDid'),
          color: swapColor,
          filled: !done,
          onTap: () {
            HapticFeedback.lightImpact();
            if (!done) PaperSounds.play(PaperSound.check);
            ref.read(swapProvider.notifier).mark(now, !done);
          },
        ),
      ),
      if (swap.done.isNotEmpty) ...[
        const SizedBox(height: 14),
        Text(l10n.fmt('swCount', {'n': swap.done.length}, her: her), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.ink)),
      ],
      const SizedBox(height: 6),
      Text(l10n.get('swMiss', her: her), textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: p.muted, height: 1.45)),
      const SizedBox(height: 18),
      Center(child: PaperButton(label: l10n.get('swNow'), color: const Color(0xFFD2574B), onTap: () => showUrgeTimer(context))),
      const SizedBox(height: 10),
      Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
        TextButton(onPressed: () => _change(swap), child: Text(l10n.get('swChange'), style: context.text.titleSmall?.copyWith(color: p.pen))),
        TextButton(
          onPressed: () {
            setState(() {
              _from = null;
              _to = null;
              _at = null;
              _place = null;
              _ownOn = _changing = false;
            });
            _own.clear();
            final kept = ref.read(swapProvider.notifier)..set(null);
            offerUndo(ScaffoldMessenger.of(context), l10n, l10n.get('swEnded'), () {
              if (kept.mounted) kept.set(swap);
            });
          },
          child: Text(l10n.get('swEnd'), style: context.text.titleSmall?.copyWith(color: p.muted)),
        ),
      ]),
      const SizedBox(height: 10),
      Text(l10n.get('heldPrivate'), textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: p.muted)),
    ]);
  }
}

/// A pen arrow from what's left to what takes its place.
class _Arrow extends CustomPainter {
  final Color ink;
  final TextDirection way;
  const _Arrow(this.ink, this.way);

  @override
  void paint(Canvas canvas, Size size) {
    if (way == TextDirection.rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final y = size.height / 2, end = size.width - 3;
    canvas.drawPath(
        Path()
          ..moveTo(3, y + 3)
          ..quadraticBezierTo(size.width / 2, y - 6, end, y)
          ..moveTo(end - 10, y - 9)
          ..lineTo(end, y)
          ..lineTo(end - 11, y + 7),
        strokeP(ink, 3));
  }

  @override
  bool shouldRepaint(_Arrow old) => old.ink != ink || old.way != way;
}
