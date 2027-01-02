import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/fitness.dart';
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../data/wellbeing_words.dart';
import '../../logic/companion.dart' show Say;
import '../../logic/prayer_schedule.dart';
import '../../logic/wellbeing.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/wellbeing_provider.dart';
import '../../screens/wellbeing_screen.dart';
import '../../services/notification_service.dart';
import '../../services/wellbeing.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../companion/coach_moment.dart';
import '../illustrations/coach_scenes.dart';
import '../illustrations/figures.dart';
import '../journal/decor.dart';
import '../journal/doodle_icons.dart';
import '../ui/motion.dart';
import '../ui/paper_button.dart';

/// A line in the user's language, said to them.
String wellSay(WidgetRef ref, Say line) =>
    line.named(ref.watch(companionPrefsProvider).name).of(ref.watch(localeProvider).languageCode, her: ref.watch(speaksToHerProvider));

/// "6:40": hours and minutes.
String hoursText(int minutes) => '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}';

String clockText(BuildContext context, DateTime at) => MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(at));

/// Turns it on: explains the one permission, then opens the phone's page. The
/// app's own page waits behind it, as it tells what to do if the phone refuses.
Future<void> startWellbeing(BuildContext context, WidgetRef ref, {bool onPage = false}) async {
  final lang = ref.read(localeProvider).languageCode, her = ref.read(speaksToHerProvider);
  String say(Say s) => s.of(lang, her: her);
  final notifier = ref.read(wellbeingProvider.notifier);
  if (!await Wellbeing.allowed()) {
    if (!context.mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(say(WellWords.askTitle)),
        content: Text(say(WellWords.ask)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(say(WellWords.notNow))),
          PaperButton(label: say(WellWords.askGo), filled: true, onTap: () => Navigator.pop(context, true)),
        ],
      ),
    );
    if (go != true) return;
  }
  // Moving is part of it; its reminder has a switch on the page.
  if (await NotificationService.requestPermission()) {
    ref.read(remindersProvider.notifier).set(ref.read(remindersProvider).copyWith(exercise: true));
  }
  notifier.set(ref.read(wellbeingProvider).copyWith(on: true));
  if (await Wellbeing.allowed()) return notifier.refresh();
  if (!onPage && context.mounted) unawaited(WellbeingScreen.open(context));
  await Wellbeing.askAccess(); // coming back reads it
}

/// Asks when the user slept and woke up on [day].
Future<void> askNight(BuildContext context, WidgetRef ref, DateTime day) async {
  final lang = ref.read(localeProvider).languageCode, her = ref.read(speaksToHerProvider);
  final state = ref.read(wellbeingProvider), known = state.nightOf(day);
  final a = await showTimePicker(
    context: context,
    helpText: WellWords.sleptAt.of(lang, her: her),
    initialTime: known == null ? TimeOfDay(hour: state.bedAt ~/ 60, minute: state.bedAt % 60) : TimeOfDay.fromDateTime(known.from),
  );
  if (a == null || !context.mounted) return;
  final b = await showTimePicker(
    context: context,
    helpText: WellWords.wokeAt.of(lang, her: her),
    initialTime: known == null ? const TimeOfDay(hour: 7, minute: 0) : TimeOfDay.fromDateTime(known.to),
  );
  if (b == null || !context.mounted) return;
  final from = DateTime(day.year, day.month, day.day - (a.hour >= 15 ? 1 : 0), a.hour, a.minute);
  final to = DateTime(day.year, day.month, day.day, b.hour, b.minute);
  final long = to.difference(from);
  if (long < const Duration(minutes: 30) || long > const Duration(hours: 16) || to.isAfter(DateTime.now())) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(WellWords.oddTimes.of(lang, her: her))));
    return;
  }
  ref.read(wellbeingProvider.notifier).tell(day, Night.told(from, to));
}

/// On the Today page: last night's sleep, time on the phone and movement, with
/// one line from the coach. Before it's turned on, an invitation. Adults only.
class WellbeingCard extends ConsumerWidget {
  const WellbeingCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(userRoleProvider) == UserRole.child) return const SizedBox.shrink();
    final s = ref.watch(wellbeingProvider);
    if (!s.on && (s.dismissed || ref.watch(wellbeingSupportedProvider).value != true)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.page, 22, AppSpace.page, 0),
      child: JournalNote(index: 3, child: s.on ? const _Numbers() : const _Invitation()),
    );
  }
}

class _Invitation extends ConsumerWidget {
  const _Invitation();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const CoachPicture(CoachScene.hello, doing: CoachMood.sleepy, size: 92),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(wellSay(ref, WellWords.invite), style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.4)),
            const SizedBox(height: 4),
            Text(wellSay(ref, WellWords.inviteSub), style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.4)),
          ]),
        ),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        PaperButton(label: wellSay(ref, WellWords.start), filled: true, onTap: () => startWellbeing(context, ref)),
        TextButton(
          onPressed: () => ref.read(wellbeingProvider.notifier).set(ref.read(wellbeingProvider).copyWith(dismissed: true)),
          child: Text(wellSay(ref, WellWords.notNow)),
        ),
      ]),
    ]);
  }
}

class _Numbers extends ConsumerWidget {
  const _Numbers();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final now = currentTime(ref);
    final s = ref.watch(wellbeingProvider);
    final night = s.nightOf(now);
    final topic = ref.watch(wellTopicProvider);
    final moved = ref.watch(fitnessProvider).minutesOn(dayKey(now));
    final phone = s.access ? s.phone[dayKey(now)] ?? 0 : null;
    final mood = switch (topic) {
      WellTopic.shortNight || WellTopic.lateNight => CoachMood.sleepy,
      WellTopic.muchPhone => CoachMood.phone,
      WellTopic.move => CoachMood.run,
      WellTopic.goodNight => CoachMood.stretch,
      WellTopic.fine => CoachMood.happy,
      WellTopic.unknown => CoachMood.write,
    };
    final tired = night != null && night.asleep < const Duration(hours: 6);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TapScale(
        onTap: () => WellbeingScreen.open(context),
        scale: 0.99,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            CoachPicture(CoachScene.hello, doing: mood, size: 84),
            const SizedBox(width: 12),
            Expanded(child: Text(wellSay(ref, wellLine(topic, tired: tired)), style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.45))),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            _Number('😴', night == null ? '؟' : hoursText(night.asleep.inMinutes), wellSay(ref, WellWords.sleep)),
            _Number('📱', phone == null ? '؟' : hoursText(phone), wellSay(ref, WellWords.phone)),
            _Number('🏃', hoursText(moved), wellSay(ref, WellWords.move)),
          ]),
        ]),
      ),
      if (night == null || !night.sure) ...[
        const SizedBox(height: 12),
        if (night != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              wellSay(ref, WellWords.guess).replaceAll('{a}', clockText(context, night.from)).replaceAll('{b}', clockText(context, night.to)),
              style: context.text.bodyLarge?.copyWith(color: p.ink, height: 1.4),
            ),
          ),
        Wrap(spacing: 10, runSpacing: 8, children: [
          if (night != null)
            PaperButton(label: wellSay(ref, WellWords.right), filled: true, onTap: () => ref.read(wellbeingProvider.notifier).tell(now, night.confirmed())),
          PaperButton(label: wellSay(ref, night == null ? WellWords.tellSleep : WellWords.fix), onTap: () => askNight(context, ref, now)),
        ]),
      ],
    ]);
  }
}

class _Number extends StatelessWidget {
  final String emoji, value, label;
  const _Number(this.emoji, this.value, this.label);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Expanded(
      child: Semantics(
        label: '$label $value',
        excludeSemantics: true,
        child: Column(children: [
          EmojiGlyph(emoji, size: 30),
          const SizedBox(height: 4),
          Text(value, style: context.text.headlineSmall?.copyWith(color: p.ink, height: 1.1)),
          Text(label, style: context.text.labelMedium?.copyWith(color: p.muted)),
        ]),
      ),
    );
  }
}
