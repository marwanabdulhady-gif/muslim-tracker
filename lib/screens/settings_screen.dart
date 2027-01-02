import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart' show speaksToHerProvider;
import '../providers/theme_mode_provider.dart';
import '../providers/text_scale_provider.dart';
import '../providers/preferences_provider.dart';
import '../providers/seasonal_provider.dart';
import '../logic/seasonal_resolver.dart';
import '../widgets/habit_meta.dart';
import '../services/notification_service.dart';
import '../services/paper_sounds.dart';
import '../services/voice/voice_device.dart';
import '../widgets/settings/adhan_settings.dart';
import '../widgets/ui/paper_button.dart';
import 'assistants_screen.dart';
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
import '../widgets/settings/vault_export_card.dart';
import '../widgets/quran/flag_picker.dart';
import '../widgets/settings/licences_card.dart';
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
import '../widgets/ai/coach_api_widgets.dart';
import '../widgets/ai/local_model_widgets.dart';
import '../widgets/journal/doodle_icons.dart';
import '../widgets/journal/ink_text.dart';
import '../widgets/voice/speech_widgets.dart';
import '../data/docs/kid_room.dart';
import '../data/home_words.dart';
import '../logic/kid_age.dart';
import '../widgets/room/notebook.dart' show InkWord;
import '../widgets/room/room_door.dart' show RoomDoor;
import 'kid_keeper_screen.dart';
import '../services/start_times.dart';
import 'wardrobe_screen.dart';

/// The journal's back page: a short index of six parts, each opening a page
/// of its own, so none of them crowds the others.
/// Which phone test build this is (the build's number), empty otherwise.
const testBuild = String.fromEnvironment('TEST_BUILD');

/// The build's number and its opening times, at the foot of «حسابي».
const testBuildKey = ValueKey('testBuild');

class SettingsScreen extends ConsumerWidget {
  /// The part this page shows; the index when null.
  final String? group;
  /// A grown-up came through their door in a child's home.
  final bool grown;
  const SettingsScreen({super.key, this.group, this.grown = false});

  static const groups = ['me', 'prayer', 'habits', 'look', 'coach', 'account'];
  static const _emoji = {'me': '✍️', 'prayer': '🕌', 'habits': '✅', 'look': '🎨', 'coach': '💬', 'account': '👤'};

  /// Which part a card of the long page belongs to.
  static String? _groupOf(Widget w, AppLocalizations l10n) {
    if (w is SectionCard) {
      if (w.title == simpleTitle.of(l10n.locale.languageCode)) return 'look';
      for (final (key, g) in const [
        ('profileType', 'me'),
        ('language', 'me'),
        ('coachDialect', 'me'),
        ('textSizeTitle', 'me'),
        ('myCity', 'prayer'),
        ('reminders', 'prayer'),
        ('rukhsahTitle', 'prayer'),
        ('myHabits', 'habits'),
        ('woopTitle', 'habits'),
        ('appearance', 'look'),
        ('roomLook', 'look'),
        ('seasonTitle', 'look'),
        ('paperSounds', 'look'),
        ('aiLinkTitle', 'coach'),
        ('account', 'account'),
      ]) {
        if (w.title == l10n.get(key)) return g;
      }
      return null;
    }
    return switch (w) {
      WorshipToolsCard() || HalaqaFlagCard() => 'prayer',
      FunRemindersCard() => 'habits',
      CompanionSettingsCard() || AiSettingsCard() || ApiSettingsCard() || LocalModelsSettingsCard() || CoachVoiceCard() => 'coach',
      BackupCard() || VaultExportCard() || LicencesCard() => 'account',
      Padding(key: testBuildKey) => 'account',
      _ => null,
    };
  }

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
      if (role != UserRole.child)
        Padding(padding: const EdgeInsets.only(top: 10), child: Center(child: InkWord(wearMine.of(lang), onTap: () => WardrobeScreen.open(context)))),
      // the child of this phone: their age, and how their room goes with it
      if (role == UserRole.child || ref.watch(kidRoomProvider.select((r) => r.girl != null || r.born != null)))
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Center(child: InkWord(keeperLink.of(lang), onTap: () => KeeperScreen.open(context, ref))),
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
      if (role != UserRole.child) ...[const SizedBox(height: 26), const HalaqaFlagCard(index: 11)],
      if (role != UserRole.child) ...[
        const SizedBox(height: 26),
        SectionCard(
          index: 12,
          title: simpleTitle.of(lang),
          emoji: '👵',
          color: CategoryColors.family,
          child: CheckRow(
            label: simpleSub.of(lang),
            color: CategoryColors.family,
            checked: ref.watch(simpleLookProvider),
            onTap: () => ref.read(simpleLookProvider.notifier).set(!ref.read(simpleLookProvider)),
          ),
        ),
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
            const AdhanSettings(),
            CheckRow(
              emoji: '⏰',
              label: l10n.get('prayerTimeNotice', her: role == UserRole.adultFemale),
              subtitle: l10n.get('prayerTimeNoticeSub'),
              color: CategoryColors.prayer,
              checked: ref.watch(remindersProvider).prayerTime,
              onTap: () => _toggleReminder(context, ref, prayerTime: !ref.read(remindersProvider).prayerTime),
            ),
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
      if (user != null && role != UserRole.child) ...[
        const SizedBox(height: 26),
        SectionCard(
          index: 14,
          title: l10n.get('aiLinkTitle'),
          subtitle: l10n.get('aiLinkCardSub', her: ref.watch(speaksToHerProvider)),
          emoji: '🔗',
          color: p.pen,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: PaperButton(
              label: l10n.get('aiLinkOpenPage', her: ref.watch(speaksToHerProvider)),
              onTap: () => AssistantsScreen.open(context),
            ),
          ),
        ),
      ],
      if (user != null) ...[
        const SizedBox(height: 26),
        BackupCard(uid: user.id, index: 8),
      ],
      const SizedBox(height: 26),
      const VaultExportCard(index: 9),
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
                  if (!ref.read(authServiceProvider).googleOnly)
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
      const SizedBox(height: 26),
      const LicencesCard(index: 12),
      if (testBuild.isNotEmpty)
        Padding(
          key: testBuildKey,
          padding: const EdgeInsets.only(top: 18),
          child: Column(children: [
            Text(l10n.fmt('testBuild', {'n': testBuild}), style: context.text.labelSmall?.copyWith(color: p.muted)),
            // how long the last opening took, step by step (StartTimes)
            Text(StartTimes.line, textDirection: TextDirection.ltr, textAlign: TextAlign.center, style: context.text.labelSmall?.copyWith(color: p.muted)),
          ]),
        ),
    ];

    // in a child's hands: what is theirs, and the grown-ups' door
    if (!grown && ref.watch(kidAgeProvider) != null) {
      final mine = {l10n.get('textSizeTitle'), l10n.get('appearance'), l10n.get('paperSounds')};
      return SingleChildScrollView(
        child: PaperBackground(
          spacing: 30,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            sections.first,
            for (final s in sections) if (s is SectionCard && mine.contains(s.title)) ...[const SizedBox(height: 26), s],
            const SizedBox(height: 30),
            Center(child: RoomDoor(label: grownDoor.of(lang), onTap: () => KeeperScreen.open(context, ref))),
            const SizedBox(height: 140),
          ]),
        ),
      );
    }

    final group = this.group;
    if (group != null) {
      final mine = [
        for (final w in sections)
          if (w is! SizedBox && _groupOf(w, l10n) == group) w
      ];
      return Scaffold(
        backgroundColor: p.paper,
        body: SingleChildScrollView(
          child: PaperBackground(
            spacing: 30,
            child: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page, 8, AppSpace.page, 6),
                    child: Row(children: [
                      IconButton(
                        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                        icon: Doodle(Icons.arrow_back_rounded, color: p.ink),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      Expanded(child: Text(l10n.get('setG_$group'), style: context.text.headlineSmall?.copyWith(color: p.ink))),
                    ]),
                  ),
                  for (var i = 0; i < mine.length; i++) ...[if (i > 0) const SizedBox(height: 26), PaperIn(index: i, child: mine[i])],
                  const SizedBox(height: 120),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // The index: six lines, as in the table of contents of a notebook.
    return SingleChildScrollView(
      child: PaperBackground(
        spacing: 30,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sections.first,
            const SizedBox(height: 8),
            for (final (i, g) in groups.indexed)
              PaperIn(
                index: i,
                child: _IndexLine(
                  number: i + 1,
                  emoji: _emoji[g]!,
                  title: l10n.get('setG_$g'),
                  what: l10n.get('setG_${g}Sub'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SettingsScreen(group: g, grown: grown))),
                ),
              ),
            const SizedBox(height: 30),
            Center(child: InkStamp(center: '☾', ring: l10n.get('appTitle'), color: p.accent, size: 96, angle: 0.12)),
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

/// One line of the settings' index: its number, what it holds, and a way in.
class _IndexLine extends StatelessWidget {
  final int number;
  final String emoji, title, what;
  final VoidCallback onTap;
  const _IndexLine({required this.number, required this.emoji, required this.title, required this.what, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: title,
      child: TapScale(
        onTap: onTap,
        scale: 0.98,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 8, 10, AppSpace.page, 10),
          child: Row(children: [
            SizedBox(width: 26, child: Text('$number', style: context.text.titleMedium?.copyWith(color: p.muted))),
            EmojiGlyph(emoji, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: context.text.titleLarge?.copyWith(color: p.ink, height: 1.2)),
                Text(what, style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.35)),
              ]),
            ),
            Doodle(Directionality.of(context) == TextDirection.rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, size: 26, color: p.muted),
          ]),
        ),
      ),
    );
  }
}
