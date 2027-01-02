import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/companion/coach_moment.dart';
import '../data/docs/heart.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import '../l10n/app_localizations.dart';
import '../logic/companion.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../providers/preferences_provider.dart';
import '../services/voice/voice_device.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/companion/companion_card.dart';
import '../widgets/illustrations/figures.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/doodle_icons.dart';
import '../widgets/journal/ink_text.dart';
import '../widgets/journal/page_header.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/sky/sky_strip.dart';
import '../widgets/ui/paper_button.dart';
import '../widgets/ui/paper_motion.dart';
import '../data/adhkar.dart';
import 'adhkar_screen.dart';

/// The first page of the day: the coach says good morning, asks how the user
/// slept and what matters today, then opens the journal. Comes up once, the
/// first time the app is opened after Fajr.
class MorningScreen extends ConsumerStatefulWidget {
  const MorningScreen({super.key});

  @override
  ConsumerState<MorningScreen> createState() => _MorningScreenState();
}

class _MorningScreenState extends ConsumerState<MorningScreen> {
  late final TextEditingController _task;
  MoodOption? _slept;

  @override
  void initState() {
    super.initState();
    _task = TextEditingController(text: ref.read(dailyEntryProvider).mainTask);
    final mood = ref.read(heartProvider).moodsOn(dayKey(DateTime.now()))['morning'];
    for (final m in adultMoods) {
      if (m.emoji == mood) _slept = m;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(visitsProvider.notifier).close(Visit.morning, DateTime.now());
      if (ref.read(companionPrefsProvider).aloud) _hear();
    });
  }

  @override
  void dispose() {
    _task.dispose();
    super.dispose();
  }

  String _line() {
    final lang = ref.read(localeProvider).languageCode;
    return opening(Visit.morning, day: DateTime.now(), name: ref.read(companionPrefsProvider).name, gentle: ref.read(gentleProvider)).of(lang, her: ref.read(speaksToHerProvider));
  }

  void _hear({bool asked = false}) =>
      sayAloud(context, ref, '${_line()}. ${AppLocalizations.of(context).get('morningSlept')}', asked: asked);

  void _sleep(MoodOption m) {
    HapticFeedback.selectionClick();
    final day = dayKey(DateTime.now());
    if (ref.read(heartProvider).moodsOn(day)['morning'] != m.emoji) ref.read(heartProvider.notifier).setMood(day, 'morning', m.emoji);
    setState(() => _slept = m);
    if (ref.read(companionPrefsProvider).aloud) {
      sayAloud(context, ref, replyToMood(m.score, morning: true).of(ref.read(localeProvider).languageCode, her: ref.read(speaksToHerProvider)));
    }
  }

  void _keepTask() {
    openToday(ref);
    final text = _task.text.trim();
    if (text != ref.read(dailyEntryProvider).mainTask.trim()) ref.read(dailyEntryProvider.notifier).updateMainTask(text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final prefs = ref.watch(remindersProvider);
    final asksName = ref.watch(companionPrefsProvider.select((c) => c.asksName));
    final her = ref.watch(speaksToHerProvider);
    final now = DateTime.now();
    final hardDay = wasLow(ref.watch(heartProvider), DateTime(now.year, now.month, now.day - 1), 'night');
    final entry = ref.watch(dailyEntryProvider);
    final asksTasks = ref.watch(habitsProvider).contains(Habit.tasks);
    final slept = _slept;
    final head = context.text.titleLarge?.copyWith(color: p.ink);
    final adhkar = entry.azkar['morning'] != true && ref.watch(habitsProvider).contains(Habit.quran);
    var i = 0;

    return Scaffold(
      backgroundColor: p.paper,
      body: PaperBackground(
        spacing: 30,
        child: Column(
          children: [
            const CoverStrip(),
            const SkyStrip(low: true),
            Expanded(
              child: ListView(
                padding: EdgeInsetsDirectional.fromSTEB(AppSpace.page + 30, 18, AppSpace.page, 16),
                children: [
                  Row(
                    children: [
                      CoachPicture(CoachScene.hello,
                          // a narrow phone keeps room for the words
                          size: (MediaQuery.sizeOf(context).width - 236).clamp(84, 124), doing: slept == null ? CoachMood.stretch : (slept.score == 1 ? CoachMood.care : (slept.score == 2 ? CoachMood.come : CoachMood.clap))),
                      const SizedBox(width: 14),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, box) => InkWrite(
                            child: InkText(_line(), style: wholeWords(context, _line(), context.text.displaySmall!.copyWith(color: p.ink, fontSize: 34, height: 1.2), box.maxWidth)),
                          ),
                        ),
                      ),
                      if (VoiceDevice.supported)
                        IconButton(
                          tooltip: l10n.get('companionHear'),
                          icon: Doodle(Icons.volume_up_rounded, size: 22, color: p.muted),
                          onPressed: () => _hear(asked: true),
                        ),
                    ],
                  ),
                  if (hardDay)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(afterHardDay.of(lang, her: her), style: context.text.titleMedium?.copyWith(color: p.pen, height: 1.5)),
                    ),
                  if (asksName) ...[
                    const SizedBox(height: 24),
                    Text(l10n.get('companionAskName', her: her), style: head),
                    NameField(ink: p.ink),
                  ],
                  const SizedBox(height: 24),
                  PaperIn(
                    index: i++,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l10n.get('morningSlept'), style: head),
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final m in adultMoods)
                          AnswerChip(emoji: m.emoji, label: l10n.get('slept${m.score}'), selected: slept == m, ink: p.ink, onTap: () => _sleep(m)),
                      ]),
                      if (slept != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(replyToMood(slept.score, morning: true).of(lang, her: her), style: context.text.bodyLarge?.copyWith(color: p.pen)),
                        ).animate(key: ValueKey(slept)).fadeIn(duration: 300.ms),
                    ]),
                  ),
                  if (asksTasks) ...[
                    const SizedBox(height: 26),
                    PaperIn(
                      index: i++,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(l10n.get('morningTask'), style: head),
                        TextField(
                          controller: _task,
                          textInputAction: TextInputAction.done,
                          onChanged: (_) => _keepTask(),
                          style: context.text.titleMedium?.copyWith(color: p.ink),
                          decoration: InputDecoration(hintText: l10n.get('morningTaskHint')),
                        ),
                      ]),
                    ),
                  ],
                  if (!prefs.companion || !prefs.azkar) ...[
                    const SizedBox(height: 26),
                    PaperIn(
                      index: i++,
                      child: SketchBorder(
                        color: p.border,
                        seed: 71,
                        fill: p.card,
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          Expanded(child: Text(l10n.get('morningRemind'), style: context.text.bodyLarge?.copyWith(color: p.ink))),
                          const SizedBox(width: 10),
                          PaperButton(label: l10n.get('morningRemindYes'), onTap: () => letItTalk(context, ref, adhkar: true)),
                        ]),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(AppSpace.page + 30, 8, AppSpace.page, 12 + MediaQuery.paddingOf(context).bottom),
              child: Column(children: [
                if (adhkar) ...[
                  InkButton(
                    label: l10n.get('morningAzkar'),
                    onPressed: () => Navigator.of(context)
                        .pushReplacement(MaterialPageRoute<void>(builder: (_) => const AdhkarScreen(AdhkarTime.morning))),
                  ),
                  TextButton(onPressed: () => Navigator.of(context).maybePop(), child: Text(l10n.get('morningOpen'))),
                ] else
                  InkButton(label: l10n.get('morningOpen'), onPressed: () => Navigator.of(context).maybePop()),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
