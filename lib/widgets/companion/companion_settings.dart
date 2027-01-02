import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/companion.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../screens/coach_look_screen.dart';
import '../../screens/news_screen.dart';
import '../../screens/wellbeing_screen.dart';
import '../../data/wellbeing_words.dart';
import '../../services/notification_service.dart';
import '../../services/voice/voice_device.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/coach_scenes.dart';
import '../stateful_text_field.dart';
import '../ui/cards.dart';
import '../ui/paper_button.dart';
import '../../services/floating_coach.dart';
import 'coach_moment.dart';
import 'companion_card.dart';
import 'floating_settings.dart';

/// Settings: the coach's good morning and check-ins, its voice, and what it
/// calls the user.
class CompanionSettingsCard extends ConsumerWidget {
  final int index;
  const CompanionSettingsCard({super.key, this.index = 0});

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    final on = !ref.read(remindersProvider).companion;
    if (on && !await NotificationService.requestPermission()) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).get('notifDenied'))));
      }
      return;
    }
    ref.read(remindersProvider.notifier).set(ref.read(remindersProvider).copyWith(companion: on));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final reminders = ref.watch(remindersProvider);
    final prefs = ref.watch(companionPrefsProvider);
    final her = ref.watch(speaksToHerProvider);
    final wake = TimeOfDay(hour: reminders.wakeAt ~/ 60, minute: reminders.wakeAt % 60);
    return SectionCard(
      index: index,
      title: l10n.get('companionTitle'),
      subtitle: l10n.get('companionSub', her: her),
      emoji: '💬',
      color: CategoryColors.streak,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const CoachPicture(CoachScene.hello, size: 96),
            const SizedBox(width: 14),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  PaperButton(label: l10n.get('lookTitle', her: her), onTap: () => CoachLookScreen.open(context)),
                  TextButton(onPressed: () => NewsScreen.open(context), child: Text(l10n.get('newsOpen'))),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          StatefulTextField(
            initialValue: prefs.name,
            style: context.text.titleMedium,
            decoration: InputDecoration(labelText: l10n.get('companionName'), hintText: l10n.get('companionNameHint')),
            onChanged: (v) => ref.read(companionPrefsProvider.notifier).set(ref.read(companionPrefsProvider).copyWith(name: v)),
          ),
          const SizedBox(height: 10),
          CheckRow(
            label: l10n.get('companionOn'),
            subtitle: l10n.get('companionOnSub'),
            color: p.pen,
            checked: reminders.companion,
            onTap: () => _toggle(context, ref),
          ),
          if (reminders.companion) ...[
            const SizedBox(height: 6),
            Text(l10n.get('companionTalkLevel'), style: context.text.titleSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final t in TalkLevel.values)
                AnswerChip(
                  emoji: switch (t) { TalkLevel.little => '🌱', TalkLevel.normal => '🌿', TalkLevel.lots => '🌳' },
                  label: l10n.get('talk_${t.name}'),
                  selected: reminders.talk == t,
                  ink: p.ink,
                  onTap: () => ref.read(remindersProvider.notifier).set(ref.read(remindersProvider).copyWith(talk: t)),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(child: Text(l10n.get('companionWake'), style: context.text.titleSmall)),
                PaperButton(
                  label: MaterialLocalizations.of(context).formatTimeOfDay(wake),
                  onTap: () async {
                    final t = await showTimePicker(context: context, initialTime: wake);
                    if (t == null) return;
                    ref.read(remindersProvider.notifier).set(ref.read(remindersProvider).copyWith(wakeAt: t.hour * 60 + t.minute));
                  },
                ),
              ]),
            ),
          ],
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PaperButton(label: WellWords.title.of(ref.watch(localeProvider).languageCode), onTap: () => WellbeingScreen.open(context)),
          ),
          if (FloatingCoach.supported) const FloatingCoachRow(),
          if (VoiceDevice.supported)
            CheckRow(
              label: l10n.get('companionAloud'),
              subtitle: l10n.get('companionAloudSub'),
              color: p.pen,
              checked: prefs.aloud,
              onTap: () {
                final on = !prefs.aloud;
                ref.read(companionPrefsProvider.notifier).set(prefs.copyWith(aloud: on));
                if (on) {
                  // Let them hear it now, and learn at once if the phone has no voice.
                  final lang = ref.read(localeProvider).languageCode;
                  sayAloud(context, ref, opening(Visit.noon, day: DateTime.now(), name: prefs.name).of(lang, her: her), asked: true);
                }
              },
            ),
        ],
      ),
    );
  }
}
