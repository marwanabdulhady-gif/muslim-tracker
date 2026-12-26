import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/gentle_words.dart';
import '../l10n/app_localizations.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/dashboard/door_pill.dart';
import '../widgets/illustrations/calm_icons.dart';
import '../widgets/illustrations/coach.dart' show CoachMood;
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/paper.dart';
import '../widgets/ui/quote_card.dart';

const _anger = Color(0xFFD2574B), _calm = Color(0xFF4F9C95);

/// The way into [CalmScreen], on the day's own page.
class CalmDoor extends ConsumerWidget {
  const CalmDoor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => DoorPill(
        painter: kettlePainter,
        color: _anger,
        seed: 31,
        label: AppLocalizations.of(context).get('calmDoor', her: ref.watch(speaksToHerProvider)),
        onTap: () => CalmScreen.open(context),
      );
}

/// «اهدى»: for a moment of anger. One thing on the page at a time, and the
/// coach does it too: say the words, sit down, breathe. Nothing is asked and
/// nothing is kept.
class CalmScreen extends ConsumerStatefulWidget {
  const CalmScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CalmScreen()));

  @override
  ConsumerState<CalmScreen> createState() => _CalmScreenState();
}

class _CalmScreenState extends ConsumerState<CalmScreen> {
  int _step = 0; // say it, sit, breathe, and after

  void _next() {
    HapticFeedback.selectionClick();
    setState(() => _step = (_step + 1) % 4);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider);
    String say(String key) => l10n.get(key, her: her);
    Text line(String key) => Text(say(key), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.muted, height: 1.5));

    final body = switch (_step) {
      0 => [
          const CoachPicture(CoachScene.hello, size: 210, doing: CoachMood.dua),
          const SizedBox(height: 14),
          line('calmSay'),
          const SizedBox(height: 6),
          Text('أعوذ بالله من الشيطان الرجيم',
              textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: bigTitle(context, size: 31).copyWith(fontFamily: 'Amiri', height: 1.6)),
          const SizedBox(height: 16),
          QuoteCard(angerWord, color: _anger, lang: lang),
        ],
      1 => [
          const CoachPicture(CoachScene.rest, size: 230, doing: CoachMood.calm),
          const SizedBox(height: 14),
          Text(say('calmSit'), textAlign: TextAlign.center, style: bigTitle(context)),
          const SizedBox(height: 6),
          line('calmSitLine'),
          const SizedBox(height: 16),
          QuoteCard(angerSit, color: _calm, lang: lang),
        ],
      2 => [
          Text(say('calmBreathe'), textAlign: TextAlign.center, style: bigTitle(context)),
          const SizedBox(height: 6),
          line('calmBreatheLine'),
          const SizedBox(height: 22),
          BreathRing(onDone: _next),
        ],
      _ => [
          const CoachPicture(CoachScene.rest, size: 230),
          const SizedBox(height: 14),
          Text(say('calmAfter'), textAlign: TextAlign.center, style: bigTitle(context)),
          const SizedBox(height: 6),
          line('calmAfterLine'),
        ],
    };

    return Scaffold(
      backgroundColor: p.paper,
      body: PaperBackground(
        child: SafeArea(
          child: Column(children: [
            Row(children: [
              const BackButton(),
              Expanded(child: Text(say('calmTitle'), textAlign: TextAlign.center, style: bigTitle(context, size: 24))),
              const SizedBox(width: 48),
            ]),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  child: AnimatedSwitcher(
                    duration: AppMotion.medium,
                    child: Column(key: ValueKey(_step), children: body),
                  ),
                ),
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < 3; i++)
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.all(5),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: i <= _step ? _calm : p.border),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
              child: InkButton(
                label: say(const ['calmSaid', 'calmSat', 'calmEnough', 'calmBetter'][_step]),
                onPressed: _step == 3 ? () => Navigator.of(context).pop() : _next,
              ),
            ),
            SizedBox(
              height: 48,
              child: _step == 3 ? TextButton(onPressed: _next, child: Text(say('calmAgain'), style: context.text.titleSmall?.copyWith(color: p.pen))) : null,
            ),
          ]),
        ),
      ),
    );
  }
}

/// Four seconds in and six out, five times. The words change on their own, so
/// it works with animations off too.
class BreathRing extends ConsumerStatefulWidget {
  final VoidCallback onDone;
  const BreathRing({super.key, required this.onDone});

  @override
  ConsumerState<BreathRing> createState() => _BreathRingState();
}

class _BreathRingState extends ConsumerState<BreathRing> {
  static const breaths = 5, inFor = Duration(seconds: 4), outFor = Duration(seconds: 6);
  int _half = 0; // even: in, odd: out
  bool _started = false;
  Timer? _timer;

  bool get _in => _half.isEven;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _started = true);
    });
    _wait();
  }

  void _wait() => _timer = Timer(_in ? inFor : outFor, () {
        if (_half + 1 >= breaths * 2) return widget.onDone();
        HapticFeedback.selectionClick();
        setState(() => _half++);
        _wait();
      });

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final wide = still ? 250.0 : (_started && _in ? 290.0 : 200.0);
    return Column(children: [
      SizedBox(
        height: 300,
        child: Center(
          child: AnimatedContainer(
            duration: still ? Duration.zero : (_in ? inFor : outFor),
            curve: Curves.easeInOut,
            width: wide,
            height: wide,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _calm.withValues(alpha: 0.16),
              border: Border.all(color: _calm, width: 3),
            ),
            child: const CoachPicture(CoachScene.rest, size: 170, doing: CoachMood.calm),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Semantics(
        liveRegion: true,
        child: Text(l10n.get(_in ? 'calmIn' : 'calmOut', her: ref.watch(speaksToHerProvider)), style: bigTitle(context, color: _calm)),
      ),
      const SizedBox(height: 4),
      Text(l10n.fmt('calmCount', {'n': _half ~/ 2 + 1, 'm': breaths}), style: context.text.labelLarge?.copyWith(color: p.muted)),
    ]);
  }
}
