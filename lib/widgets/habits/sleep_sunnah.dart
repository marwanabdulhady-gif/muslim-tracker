import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../data/adhkar.dart' show AdhkarTime;
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../data/quran/quran_text.dart';
import '../../data/revelation.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/prayer_schedule.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../screens/adhkar_screen.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../journal/sketch.dart';
import '../revelation/mint_note.dart';
import '../room/notebook.dart' show InkWord;
import '../ui/motion.dart';

/// Three quiet steps before lying down: the phone away, wudu, and the sleep
/// adhkar. Ticked for the day that is open; nothing is counted.
class SleepSunnah extends ConsumerStatefulWidget {
  final Color color;
  const SleepSunnah({super.key, required this.color});

  @override
  ConsumerState<SleepSunnah> createState() => _SleepSunnahState();
}

class _SleepSunnahState extends ConsumerState<SleepSunnah> {
  static const _key = 'sleepSteps'; // the last day's two ticks
  static Box get _box => Hive.box('settings');

  Set<String> _ticked(String day) {
    final j = _box.get(_key);
    return j is Map && j['day'] == day ? {...(j['done'] as List).cast<String>()} : {};
  }

  void _tick(String day, String id) {
    final done = _ticked(day);
    if (!done.remove(id)) {
      done.add(id);
      PaperSounds.play(PaperSound.check);
    }
    HapticFeedback.selectionClick();
    _box.put(_key, {'day': day, 'done': done.toList()});
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), p = context.palette;
    final day = dayKey(ref.watch(currentDateProvider)), done = _ticked(day), said = ref.watch(dailyEntryProvider).azkar['sleep'] == true;
    Widget row(String key, bool on, VoidCallback onTap, {Widget? end}) => Row(children: [
          Expanded(
            child: Semantics(
              button: true,
              checked: on,
              child: TapScale(
                onTap: onTap,
                scale: 0.985,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(children: [
                    SketchCheckbox(checked: on, color: widget.color, boxColor: p.ink.withValues(alpha: 0.7), size: 28),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: l10n.get(key, her: her), style: context.text.titleSmall?.copyWith(color: p.ink, fontWeight: FontWeight.w700, fontSize: 16.5)),
                          TextSpan(text: '  ${l10n.get('${key}Line', her: her)}', style: context.text.bodyMedium?.copyWith(color: p.muted, fontSize: 13)),
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          if (end != null) end,
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      row('slPhone', done.contains('phone'), () => _tick(day, 'phone')),
      row('slWudu', done.contains('wudu'), () => _tick(day, 'wudu')),
      row('slAdhkar', said, () {
        if (!said) PaperSounds.play(PaperSound.check);
        ref.read(dailyEntryProvider.notifier).updateAzkar('sleep', !said);
      }, end: InkWord(l10n.get('slOpen', her: her), small: true, on: true, patch: widget.color, onTap: () => AdhkarScreen.open(context, AdhkarTime.sleep))),
    ]);
  }
}

/// On the day's page from Fajr to the forenoon, until it's said: the first
/// words on waking.
class WakeNote extends ConsumerStatefulWidget {
  const WakeNote({super.key});

  static bool due(DateTime now, DateTime day, PrayerSchedule schedule) =>
      wakeWord.shows && DateUtils.isSameDay(now, day) && !now.isBefore(schedule.fajr) && now.isBefore(schedule.dhuhr) && Hive.box('settings').get('wakeSaid') != dayKey(now);

  @override
  ConsumerState<WakeNote> createState() => _WakeNoteState();
}

class _WakeNoteState extends ConsumerState<WakeNote> {
  bool _gone = false;

  @override
  Widget build(BuildContext context) {
    final q = ref.watch(quranTextProvider).valueOrNull;
    if (_gone || q == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
      child: MintNote(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.get('wakeTitle', her: her), style: noteHand(context, size: 18)),
          WordText(wakeWord, q, size: 22, bare: true),
          Row(children: [
            Expanded(child: Text(wordSource(l10n, wakeWord, q), style: noteHand(context))),
            InkWord(l10n.get('calmSaid'), small: true, on: true, color: noteGreen, patch: const Color(0xFF5FA98A), onTap: () {
              HapticFeedback.lightImpact();
              Hive.box('settings').put('wakeSaid', dayKey(ref.read(currentDateProvider)));
              setState(() => _gone = true);
            }),
          ]),
        ]),
      ),
    );
  }
}
