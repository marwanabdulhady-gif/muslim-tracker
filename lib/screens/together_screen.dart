import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/docs/fitness.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import '../data/together_lines.dart';
import '../l10n/app_localizations.dart';
import '../logic/ambience.dart';
import '../logic/companion.dart' show Say;
import '../logic/prayer_schedule.dart' show scheduleProvider, timeProvider;
import '../logic/together.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../widgets/companion/coach_moment.dart' show bigTitle;
import '../widgets/dashboard/prayer_widgets.dart' show setFard;
import '../widgets/fitness/fitness_widgets.dart' show syncDayFitness;
import '../widgets/illustrations/figures.dart' show CoachMood;
import '../widgets/illustrations/flipbook.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/page_header.dart';
import '../widgets/journal/paper.dart';
import '../widgets/sky/page_air.dart';
import '../widgets/sky/page_scene.dart';

/// The coach does something beside the user for as long as it takes them. One
/// button ends it; what was done is then recorded on the page they came from,
/// where the coach is glad about it.
class TogetherScreen extends ConsumerStatefulWidget {
  final Deed deed;
  const TogetherScreen(this.deed, {super.key});

  /// Water is a matter of a moment, so it's recorded where the user is.
  static Future<void> open(BuildContext context, WidgetRef ref, Deed deed) async {
    final day = ref.read(dailyEntryProvider.notifier), data = ref.read(dailyEntryProvider);
    if (deed == Deed.water || deed == Deed.iftar) {
      HapticFeedback.lightImpact();
      return day.updateWaterIntake(data.waterIntake + 1);
    }
    final fard = ref.read(scheduleProvider).currentFard(ref.read(timeProvider));
    if (deed == Deed.prayer && fard == null) return;
    final took = await Navigator.of(context).push<Duration>(MaterialPageRoute(builder: (_) => TogetherScreen(deed)));
    if (took == null || !context.mounted) return;
    await WidgetsBinding.instance.endOfFrame; // the page below is awake again
    if (!context.mounted || !day.mounted) return;
    record(context, ref, deed, took, fard: fard);
  }

  /// Writes down what was done together, which [took] so long. [fard]: the
  /// prayer it was when they began.
  static void record(BuildContext context, WidgetRef ref, Deed deed, Duration took, {String? fard}) {
    final day = ref.read(dailyEntryProvider.notifier);
    switch (deed) {
      case Deed.prayer:
        if (fard != null) setFard(context, ref, fard, true);
        return;
      case Deed.quran:
        day.updateQuranRead(true);
      case Deed.task:
        day.updateMainTaskCompleted(true);
      case Deed.reading:
        day.updateKnowledgeCompleted(true);
      case Deed.sport:
        final key = dayKey(ref.read(currentDateProvider)), done = ref.read(fitnessProvider).on(key);
        ref.read(fitnessProvider.notifier).setMinutes(key, 'home', (done['home'] ?? 0) + (took.inSeconds / 60).ceil());
        syncDayFitness(ref, key);
      case Deed.water || Deed.iftar:
        break;
    }
    if (deed != Deed.quran) PaperSounds.play(PaperSound.check);
  }

  @override
  ConsumerState<TogetherScreen> createState() => _TogetherScreenState();
}

class _TogetherScreenState extends ConsumerState<TogetherScreen> {
  final _since = DateTime.now();

  @override
  void initState() {
    super.initState();
    Flipbook.stay(); // nobody touches the phone meanwhile
  }

  @override
  void dispose() {
    Flipbook.leave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette, deed = widget.deed, words = deedWords[deed]!;
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider), name = ref.watch(companionPrefsProvider).name;
    String say(Say s) => s.named(name).of(lang, her: her);
    final task = deed == Deed.task ? ref.watch(dailyEntryProvider).mainTask.trim() : '';
    final gentle = deed == Deed.sport && ref.watch(ambienceProvider).resting;
    return QuietPlace(on: deed == Deed.prayer || deed == Deed.quran, child: Scaffold(
      backgroundColor: p.paper,
      body: Airy(
        child: PaperBackground(
          kind: PaperKind.ruled,
          child: Column(children: [
            const CoverStrip(),
            PageScene(page: deed.page, mood: gentle ? CoachMood.stretch : deed.move, together: true),
            Expanded(
              child: SafeArea(
                top: false,
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(28, 20, 28, 16),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight - 36),
                      child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Column(children: [
                          Text(say(words.title), textAlign: TextAlign.center, style: bigTitle(context)),
                          const SizedBox(height: 8),
                          Text(task.isEmpty ? say(words.line) : task, textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.muted, height: 1.5)),
                          // prayer isn't timed
                          if (deed != Deed.prayer) ...[
                            const SizedBox(height: 12),
                            Flip(of: (_) => DateTime.now().difference(_since).inSeconds, builder: (context, _, __) {
                              final s = DateTime.now().difference(_since).inSeconds;
                              return Text('${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}', textDirection: TextDirection.ltr, style: context.text.headlineMedium?.copyWith(color: p.pen));
                            }),
                          ],
                        ]),
                        Column(children: [
                          const SizedBox(height: 18),
                          InkButton(label: say(words.done), onPressed: () => Navigator.of(context).pop(DateTime.now().difference(_since))),
                          const SizedBox(height: 4),
                          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(AppLocalizations.of(context).get('nsLater'), style: context.text.titleSmall?.copyWith(color: p.muted))),
                        ]),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    ));
  }
}
