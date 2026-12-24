import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/theme_mode_provider.dart';
import '../providers/preferences_provider.dart';
import '../widgets/habit_meta.dart';
import '../services/notification_service.dart';
import '../services/paper_sounds.dart';
import '../services/voice/voice_device.dart';
import 'onboarding_screen.dart' show HabitGrid, CityPicker, PrayerTimesPreview;
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/journal/decor.dart';
import '../widgets/journal/page_header.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/cards.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/paper_motion.dart';
import '../widgets/backup_gate.dart';
import '../widgets/change_password_sheet.dart';
import '../widgets/delete_account_sheet.dart';
import '../widgets/companion/companion_settings.dart';
import '../widgets/settings/fun_reminders.dart';
import '../widgets/ai/ai_widgets.dart';
import '../widgets/ai/coach_api_widgets.dart';
import '../widgets/ai/local_model_widgets.dart';
import '../widgets/journal/doodle_icons.dart';
import '../widgets/journal/ink_text.dart';
import '../widgets/voice/speech_widgets.dart';

/// The journal's back page: who's writing, language, paper color, account.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final role = ref.watch(userRoleProvider);
    final lang = ref.watch(localeProvider).languageCode;
    final mode = ref.watch(paperLookProvider);
    final user = ref.watch(authServiceProvider).currentUser;

    final sections = <Widget>[
      PageHeader(title: l10n.get('settings')),
      SectionCard(
        index: 0,
        title: l10n.get('profileType'),
        emoji: '✍️',
        color: p.pen,
        child: Row(
          children: [
            for (final r in UserRole.values) ...[
              Expanded(
                child: _Choice(
                  emoji: switch (r) {
                    UserRole.adultMale => '👨',
                    UserRole.adultFemale => '🧕',
                    UserRole.child => '🧒',
                  },
                  label: l10n.get(switch (r) {
                    UserRole.adultMale => 'man',
                    UserRole.adultFemale => 'woman',
                    UserRole.child => 'child',
                  }),
                  selected: role == r,
                  seed: r.index,
                  onTap: () => ref.read(userRoleProvider.notifier).setRole(r),
                ),
              ),
              if (r != UserRole.values.last) const SizedBox(width: 10),
            ],
          ],
        ),
      ),
      if (role != UserRole.child) ...[
        const SizedBox(height: 26),
        SectionCard(
          index: 4,
          title: l10n.get('myHabits'),
          subtitle: l10n.get('myHabitsSub'),
          emoji: '✅',
          color: p.pen,
          child: HabitGrid(
            metas: HabitMeta.forRole(female: role == UserRole.adultFemale),
            selected: ref.watch(habitsProvider),
            onToggle: ref.read(habitsProvider.notifier).toggle,
          ),
        ),
      ],
      const SizedBox(height: 26),
      SectionCard(
        index: 5,
        title: l10n.get('myCity'),
        subtitle: l10n.get('myCitySub'),
        emoji: '🕌',
        color: CategoryColors.prayer,
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [CityPicker(), SizedBox(height: 16), PrayerTimesPreview()],
        ),
      ),
      const SizedBox(height: 26),
      SectionCard(
        index: 6,
        title: l10n.get('reminders'),
        subtitle: l10n.get('remindersSub'),
        emoji: '🔔',
        color: CategoryColors.morning,
        child: Column(
          children: [
            CheckRow(
              emoji: '🕌',
              label: l10n.get('prayerReminders'),
              color: CategoryColors.prayer,
              checked: ref.watch(remindersProvider).prayers,
              onTap: () => _toggleReminder(context, ref, prayers: !ref.read(remindersProvider).prayers),
            ),
            CheckRow(
              emoji: '🌅',
              label: l10n.get('azkarReminders'),
              color: CategoryColors.morning,
              checked: ref.watch(remindersProvider).azkar,
              onTap: () => _toggleReminder(context, ref, azkar: !ref.read(remindersProvider).azkar),
            ),
          ],
        ),
      ),
      const SizedBox(height: 26),
      if (role != UserRole.child) ...[const CompanionSettingsCard(index: 8), const SizedBox(height: 26)],
      const AiSettingsCard(),
      const ApiSettingsCard(),
      const LocalModelsSettingsCard(),
      if (role != UserRole.child && VoiceDevice.supported) ...[
        const CoachVoiceCard(index: 10),
        const SizedBox(height: 26),
      ],
      const FunRemindersCard(index: 7),
      const SizedBox(height: 26),
      if (PaperSounds.supported) ...[
        SectionCard(
          index: 9,
          title: l10n.get('paperSounds'),
          emoji: '✍️',
          color: p.pen,
          child: CheckRow(
            label: l10n.get('paperSoundsOn'),
            subtitle: l10n.get('paperSoundsSub'),
            color: p.pen,
            checked: ref.watch(paperSoundsProvider),
            onTap: () => ref.read(paperSoundsProvider.notifier).set(!ref.read(paperSoundsProvider)),
          ),
        ),
        const SizedBox(height: 26),
      ],
      SectionCard(
        index: 1,
        title: l10n.get('language'),
        emoji: '🌐',
        color: CategoryColors.knowledge,
        child: Row(
          children: [
            Expanded(
              child: _Choice(
                emoji: 'ع',
                label: l10n.get('arabic'),
                selected: lang == 'ar',
                seed: 5,
                onTap: () => ref.read(localeProvider.notifier).setLocale('ar'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Choice(
                emoji: 'En',
                label: l10n.get('english'),
                selected: lang == 'en',
                seed: 6,
                onTap: () => ref.read(localeProvider.notifier).setLocale('en'),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 26),
      SectionCard(
        index: 2,
        title: l10n.get('appearance'),
        emoji: '🎨',
        color: p.accent,
        subtitle: mode == PaperLook.day ? l10n.get('lookDaySub') : null,
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final m in PaperLook.values)
              // Children always write on light paper.
              if (role != UserRole.child || m == PaperLook.day || m == PaperLook.light)
                FractionallySizedBox(
                  widthFactor: 0.47,
                  child: _Choice(
                    emoji: switch (m) {
                      PaperLook.day => '🌅',
                      PaperLook.light => '☀️',
                      PaperLook.dark => '🌙',
                      PaperLook.system => '🌓',
                    },
                    label: l10n.get(m == PaperLook.day ? 'lookDay' : m.name),
                    selected: mode == m,
                    seed: 10 + m.index,
                    onTap: () => ref.read(paperLookProvider.notifier).set(m),
                  ),
                ),
          ],
        ),
      ),
      if (user != null) ...[
        const SizedBox(height: 26),
        BackupCard(uid: user.id, index: 8),
      ],
      const SizedBox(height: 26),
      SectionCard(
        index: 3,
        title: l10n.get('account'),
        emoji: '👤',
        color: p.margin,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.get('signedInAs'), style: context.text.labelMedium?.copyWith(color: p.muted)),
            Text(user?.email ?? l10n.get('guest'), style: context.text.titleLarge),
            const SizedBox(height: 14),
            if (user != null)
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  TapScale(
                    onTap: () => showChangePasswordSheet(context, ref),
                    child: SketchBorder(
                      color: p.pen,
                      width: 2,
                      seed: 45,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: InkText('🔑 ${l10n.get('changePassword')}', style: context.text.titleMedium?.copyWith(color: p.pen)),
                    ),
                  ),
                  TapScale(
                    onTap: () => ref.read(authServiceProvider).signOut(),
                    child: SketchBorder(
                      color: p.margin,
                      width: 2,
                      seed: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: InkText('↩ ${l10n.get('signOut')}', style: context.text.titleMedium?.copyWith(color: p.margin)),
                    ),
                  ),
                ],
              ),
            if (user != null) ...[
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => showDeleteAccountSheet(context),
                  child: Text(l10n.get('deleteAccount'), style: context.text.titleSmall?.copyWith(color: p.margin)),
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 30),
      Center(
        child: InkStamp(center: '☾', ring: l10n.get('appTitle'), color: p.accent, size: 96, angle: 0.12),
      ),
    ];

    return SingleChildScrollView(
      child: PaperBackground(
        spacing: 30,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < sections.length; i++)
              i == 0 || sections[i] is SizedBox ? sections[i] : PaperIn(index: i ~/ 2, child: sections[i]),
            const SizedBox(height: 120),
          ],
        ),
      ),
    );
  }
}

/// Turning a reminder on asks the phone for notification permission first.
Future<void> _toggleReminder(BuildContext context, WidgetRef ref, {bool? prayers, bool? azkar}) async {
  final turningOn = (prayers ?? false) || (azkar ?? false);
  if (turningOn && !await NotificationService.requestPermission()) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).get('notifDenied'))));
    }
    return;
  }
  final cur = ref.read(remindersProvider);
  ref.read(remindersProvider.notifier).set(cur.copyWith(prayers: prayers, azkar: azkar));
}

/// Option drawn as a box on paper; the chosen one is circled and highlighted.
class _Choice extends StatelessWidget {
  final String emoji;
  final String label;
  final bool selected;
  final int seed;
  final VoidCallback onTap;

  const _Choice({
    required this.emoji,
    required this.label,
    required this.selected,
    required this.seed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      selected: selected,
      button: true,
      child: TapScale(
        onTap: onTap,
        child: AnimatedRotation(
          turns: selected ? -0.008 : 0,
          duration: AppMotion.medium,
          child: SketchBorder(
            color: selected ? p.pen : p.border,
            width: selected ? 2.4 : 1.3,
            seed: seed,
            fill: selected ? p.highlighter : null,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(
              children: [
                AnimatedScale(
                  scale: selected ? 1.2 : 1,
                  duration: AppMotion.slow,
                  curve: Curves.elasticOut,
                  child: EmojiGlyph(emoji, size: (28) * 1.1),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall?.copyWith(
                    color: selected ? p.pen : p.ink,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
