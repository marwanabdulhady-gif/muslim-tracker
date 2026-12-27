import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart' show speaksToHerProvider;
import '../providers/theme_mode_provider.dart';
import '../providers/text_scale_provider.dart';
import '../providers/preferences_provider.dart';
import '../providers/reward_term_provider.dart';
import '../providers/seasonal_provider.dart';
import '../logic/seasonal_resolver.dart';
import '../widgets/habit_meta.dart';
import '../services/notification_service.dart';
import '../services/paper_sounds.dart';
import '../widgets/settings/adhan_settings.dart';
import 'onboarding_screen.dart' show HabitGrid, CityPicker, PrayerTimesPreview;
import '../widgets/ui/city_map.dart';
import '../widgets/room/room_picture.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/journal/decor.dart';
import '../widgets/journal/page_header.dart';
import '../widgets/sky/page_scene.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/cards.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/paper_motion.dart';
import '../widgets/backup_gate.dart';
import '../widgets/change_password_sheet.dart';
import '../widgets/delete_account_sheet.dart';
import '../widgets/companion/companion_settings.dart';
import '../providers/companion_provider.dart';
import '../widgets/settings/coach_dialect_picker.dart';
import '../widgets/settings/fun_reminders.dart';
import '../widgets/settings/prayer_rules_picker.dart';
import '../widgets/settings/rukhsah_card.dart';
import '../widgets/settings/woop_card.dart';
import '../widgets/settings/worship_tools.dart';
import '../widgets/ai/ai_widgets.dart';
import '../widgets/ai/local_model_widgets.dart';
import '../widgets/journal/doodle_icons.dart';
import '../widgets/journal/ink_text.dart';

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
      PageHeader(title: l10n.get('settings'), scene: const PageScene(page: 'settings')),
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
          children: [
            CityMap(height: 200),
            SizedBox(height: 12),
            CityPicker(),
            SizedBox(height: 16),
            PrayerTimesPreview(),
            SizedBox(height: 16),
            PrayerRulesPicker(),
          ],
        ),
      ),
      if (role != UserRole.child) ...[const SizedBox(height: 26), const WorshipToolsCard(index: 10)],
      if (role != UserRole.child) ...[
        const SizedBox(height: 26),
        SectionCard(
          index: 13,
          title: l10n.get('roomLook'),
          subtitle: l10n.get('roomLookSub', her: ref.watch(speaksToHerProvider)),
          emoji: '🏠',
          color: CategoryColors.gold,
          child: const RoomLookPicker(),
        ),
      ],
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
              emoji: '⏰',
              label: l10n.get('prayerTimeNotice', her: role == UserRole.adultFemale),
              subtitle: l10n.get('prayerTimeNoticeSub'),
              color: CategoryColors.prayer,
              checked: ref.watch(remindersProvider).prayerTime,
              onTap: () => _toggleReminder(context, ref, prayerTime: !ref.read(remindersProvider).prayerTime),
            ),
            const AdhanSettings(),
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
      const LocalModelsSettingsCard(),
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
      if (lang == 'ar') ...[
        const SizedBox(height: 26),
        SectionCard(
          index: 12,
          title: l10n.get('coachDialect'),
          subtitle: l10n.get('coachDialectSub', her: ref.watch(speaksToHerProvider)),
          emoji: '💬',
          color: p.pen,
          child: const CoachDialectPicker(),
        ),
      ],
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
      if (role != UserRole.child) ...[
        const SizedBox(height: 26),
        SectionCard(
          index: 9,
          title: l10n.get('seasonTitle'),
          subtitle: l10n.get('seasonSub'),
          emoji: '🌙',
          color: p.accent,
          child: const _SeasonalSettingsBody(),
        ),
        const SizedBox(height: 26),
        SectionCard(
          index: 10,
          title: l10n.get('rewardTermTitle'),
          subtitle: l10n.get('rewardTermSub'),
          emoji: '✨',
          color: p.pen,
          child: const _RewardTermSettingsBody(),
        ),
        if (role == UserRole.adultFemale) ...[
          const SizedBox(height: 26),
          SectionCard(
            index: 11,
            title: l10n.get('rukhsahTitle'),
            subtitle: l10n.get('rukhsahSub'),
            emoji: '🌸',
            color: p.accent,
            child: const RukhsahCard(),
          ),
        ],
      ],
      const SizedBox(height: 26),
      SectionCard(
        index: 13,
        title: l10n.get('textSizeTitle'),
        subtitle: l10n.get('textSizeSub'),
        emoji: '🔤',
        color: p.pen,
        child: const _TextSizeSettingsBody(),
      ),
      const SizedBox(height: 26),
      SectionCard(
        index: 12,
        title: l10n.get('woopTitle'),
        subtitle: l10n.get('woopSub'),
        emoji: '🧭',
        color: CategoryColors.knowledge,
        child: const WoopCard(),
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
Future<void> _toggleReminder(BuildContext context, WidgetRef ref, {bool? prayers, bool? prayerTime, bool? azkar}) async {
  final turningOn = (prayers ?? false) || (prayerTime ?? false) || (azkar ?? false);
  if (turningOn && !await NotificationService.requestPermission()) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).get('notifDenied'))));
    }
    return;
  }
  final cur = ref.read(remindersProvider);
  ref.read(remindersProvider.notifier).set(cur.copyWith(prayers: prayers, prayerTime: prayerTime, azkar: azkar));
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

class _SeasonalSettingsBody extends ConsumerWidget {
  const _SeasonalSettingsBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final mode = ref.watch(seasonalModeProvider);
    final pinned = ref.watch(seasonalPinnedProvider);
    final offset = ref.watch(hijriOffsetProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final m in SeasonalMode.values) ...[
              Expanded(
                child: _Choice(
                  emoji: switch (m) {
                    SeasonalMode.automatic => '☾',
                    SeasonalMode.pinned => '📌',
                    SeasonalMode.off => '○',
                  },
                  label: l10n.get(switch (m) {
                    SeasonalMode.automatic => 'seasonAuto',
                    SeasonalMode.pinned => 'seasonPinned',
                    SeasonalMode.off => 'seasonOff',
                  }),
                  selected: mode == m,
                  seed: 30 + m.index,
                  onTap: () => ref.read(seasonalModeProvider.notifier).set(m),
                ),
              ),
              if (m != SeasonalMode.values.last) const SizedBox(width: 8),
            ],
          ],
        ),
        if (mode == SeasonalMode.pinned) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in SeasonalEvent.values.where((x) => x != SeasonalEvent.none))
                ChoiceChip(
                  label: Text(l10n.get(switch (e) {
                    SeasonalEvent.ramadan => 'seasonRamadan',
                    SeasonalEvent.lastTenNights => 'seasonLastTen',
                    SeasonalEvent.eidFitr => 'seasonEidFitr',
                    SeasonalEvent.dhulHijjah => 'seasonDhulHijjah',
                    SeasonalEvent.eidAdha => 'seasonEidAdha',
                    SeasonalEvent.muharram => 'seasonMuharram',
                    SeasonalEvent.israMiraj => 'seasonIsraMiraj',
                    SeasonalEvent.none => 'seasonAuto',
                  })),
                  selected: pinned == e,
                  onSelected: (_) => ref.read(seasonalPinnedProvider.notifier).set(e),
                  selectedColor: p.highlighter,
                  labelStyle: context.text.labelMedium?.copyWith(
                    color: pinned == e ? p.pen : p.ink,
                    fontWeight: pinned == e ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
            ],
          ),
        ],
        if (mode == SeasonalMode.automatic) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.get('hijriOffset'),
                  style: context.text.titleSmall?.copyWith(color: p.ink),
                ),
              ),
              IconButton(
                onPressed: offset > -2 ? () => ref.read(hijriOffsetProvider.notifier).set(offset - 1) : null,
                icon: const Icon(Icons.remove_circle_outline),
                color: p.pen,
              ),
              Text(
                offset > 0 ? '+$offset' : '$offset',
                style: context.text.titleMedium?.copyWith(color: p.pen, fontWeight: FontWeight.w800),
              ),
              IconButton(
                onPressed: offset < 2 ? () => ref.read(hijriOffsetProvider.notifier).set(offset + 1) : null,
                icon: const Icon(Icons.add_circle_outline),
                color: p.pen,
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _RewardTermSettingsBody extends ConsumerWidget {
  const _RewardTermSettingsBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final current = ref.watch(rewardTermProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final term in RewardTerm.values)
              // Big enough for older / non-technical thumbs (≥48dp height).
              ChoiceChip(
                label: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(l10n.get(term.l10nKey)),
                ),
                selected: current == term,
                onSelected: (_) => ref.read(rewardTermProvider.notifier).set(term),
                selectedColor: p.highlighter,
                labelStyle: context.text.labelMedium?.copyWith(
                  color: current == term ? p.pen : p.ink,
                  fontWeight: current == term ? FontWeight.w800 : FontWeight.w500,
                  fontSize: 15,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          l10n.get('rewardTermNote'),
          style: context.text.bodySmall?.copyWith(color: p.muted),
        ),
      ],
    );
  }
}

/// Grandmother test: four big tap targets for text size — no slider, no jargon.
class _TextSizeSettingsBody extends ConsumerWidget {
  const _TextSizeSettingsBody();

  static const _steps = <(double, String)>[
    (1.0, 'textSizeNormal'),
    (1.15, 'textSizeLarger'),
    (1.3, 'textSizeLargest'),
    (1.5, 'textSizeHuge'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final current = ref.watch(textScaleProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (scale, key) in _steps)
              ChoiceChip(
                label: Padding(
                  // ≥48dp tall with label — older thumbs, gloves, shaky hands.
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                  child: Text(
                    l10n.get(key),
                    style: TextStyle(fontSize: 14 + (scale - 1.0) * 20),
                  ),
                ),
                selected: (current - scale).abs() < 0.01,
                onSelected: (_) => ref.read(textScaleProvider.notifier).set(scale),
                selectedColor: p.highlighter,
                labelStyle: context.text.labelMedium?.copyWith(
                  color: current == scale ? p.pen : p.ink,
                  fontWeight: current == scale ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          l10n.get('textSizeNote'),
          style: context.text.bodySmall?.copyWith(color: p.muted),
        ),
      ],
    );
  }
}

