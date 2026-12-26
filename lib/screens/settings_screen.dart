import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import 'login_screen.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/theme_mode_provider.dart';
import '../providers/preferences_provider.dart';
import '../widgets/habit_meta.dart';
import '../services/notification_service.dart';
import 'onboarding_screen.dart' show HabitGrid, CityPicker, PrayerTimesPreview;
import '../widgets/ui/city_map.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/journal/decor.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/cards.dart';
import '../widgets/ui/motion.dart';
import '../widgets/backup_gate.dart';
import '../widgets/change_password_sheet.dart';
import '../widgets/delete_account_sheet.dart';
import '../widgets/settings/data_export_card.dart';
import '../widgets/settings/qibla_card.dart';
import '../widgets/settings/white_days_card.dart';
import '../widgets/settings/sunnah_fasting_card.dart';
import '../widgets/settings/zakat_card.dart';
import '../widgets/settings/fun_reminders.dart';
import '../widgets/settings/madhab_card.dart';
import '../widgets/settings/calculation_method_card.dart';
import '../widgets/settings/wellbeing_card.dart';
import '../widgets/settings/settings_search.dart';
import '../widgets/settings/hide_numbers_card.dart';
import '../widgets/settings/connected_card.dart';
import '../widgets/settings/settings_bodies.dart';
import '../logic/settings_search.dart';
import '../widgets/settings/quiet_hours_card.dart';
import '../widgets/settings/rukhsah_card.dart';
import '../widgets/settings/woop_card.dart';
import '../widgets/ai/ai_widgets.dart';
import '../widgets/ai/local_model_widgets.dart';

/// The journal's back page: who's writing, language, paper color, account.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final role = ref.watch(userRoleProvider);
    final lang = ref.watch(localeProvider).languageCode;
    final mode = ref.watch(themeModeProvider);
    final user = ref.watch(authServiceProvider).currentUser;

    final sections = <Widget>[
      SettingsTitle(l10n.get('settings')),
      SectionCard(
        index: 0,
        title: l10n.get('profileType'),
        emoji: '✍️',
        color: p.pen,
        child: Row(
          children: [
            for (final r in UserRole.values) ...[
              Expanded(
                child: SettingsChoice(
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
            QiblaCard(),
            SizedBox(height: 16),
            WhiteDaysCard(),
            SizedBox(height: 16),
            SunnahFastingCard(),
          ],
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
      const _Tagged('ai coach assistant نموذج ذكاء مدرب', AiSettingsCard()),
      const _Tagged('local model offline نموذج محلي بدون نت', LocalModelsSettingsCard()),
      const _Tagged('fun reminders تذكيرات مرحة', FunRemindersCard(index: 7)),      const SizedBox(height: 26),
      SectionCard(
        index: 1,
        title: l10n.get('language'),
        emoji: '🌐',
        color: CategoryColors.knowledge,
        child: Row(
          children: [
            Expanded(
              child: SettingsChoice(
                emoji: 'ع',
                label: l10n.get('arabic'),
                selected: lang == 'ar',
                seed: 5,
                onTap: () => ref.read(localeProvider.notifier).setLocale('ar'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SettingsChoice(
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
        subtitle: role == UserRole.child ? '🧒 ☀️' : null,
        child: Row(
          children: [
            for (final m in [ThemeMode.light, ThemeMode.dark, ThemeMode.system]) ...[
              Expanded(
                child: SettingsChoice(
                  emoji: switch (m) {
                    ThemeMode.light => '☀️',
                    ThemeMode.dark => '🌙',
                    ThemeMode.system => '🌓',
                  },
                  label: l10n.get(m.name),
                  selected: mode == m,
                  seed: 10 + m.index,
                  onTap: () => ref.read(themeModeProvider.notifier).set(m),
                ),
              ),
              if (m != ThemeMode.system) const SizedBox(width: 10),
            ],
          ],
        ),
      ),
      // Who the coach is to her. Offered here as well as in onboarding,
      // because the research is clear that a personalisation choice must be
      // changeable later or it stops feeling like a choice. Open to children
      // too — they get a shorter list.
      const SizedBox(height: 26),
      SectionCard(
        index: 8,
        title: l10n.get('coachPersonaSettings'),
        subtitle: l10n.get('coachPersonaSettingsSub'),
        emoji: '🤍',
        color: p.accent,
        child: const CoachPersonaSettingsBody(),
      ),
      if (role != UserRole.child) ...[
        const SizedBox(height: 26),
        SectionCard(
          index: 9,
          title: l10n.get('seasonTitle'),
          subtitle: l10n.get('seasonSub'),
          emoji: '🌙',
          color: p.accent,
          child: const SeasonalSettingsBody(),
        ),
        const SizedBox(height: 26),
        SectionCard(
          index: 10,
          title: l10n.get('rewardTermTitle'),
          subtitle: l10n.get('rewardTermSub'),
          emoji: '✨',
          color: p.pen,
          child: const RewardTermSettingsBody(),
        ),
        const SizedBox(height: 26),
        // Phase 11 of the brief asks for a proactive companion with quiet
        // hours, prioritisation and easy opt-out. Opt-out was already right —
        // everything defaults to off — but there was no way to say *when* the
        // app may speak, and nothing stopped four reminders landing together.
        SectionCard(
          index: 14,
          title: l10n.get('quietTitle'),
          subtitle: l10n.get('quietSub'),
          emoji: '🌙',
          color: CategoryColors.evening,
          child: const QuietHoursCard(),
        ),
        const SizedBox(height: 26),
        // The most consequential setting in the app, and until now it did
        // exist: Asr was hard-coded to the Shafi'i/Maliki/Hanbali time, so
        // Hanafi users were being told Asr had begun when it had not.
        SectionCard(
          index: 13,
          title: l10n.get('madhabTitle'),
          subtitle: l10n.get('madhabSub'),
          emoji: '🕌',
          color: CategoryColors.prayer,
          child: const MadhabCard(),
        ),
        const SizedBox(height: 26),
        SectionCard(
          index: 17,
          title: l10n.get('calcMethodTitle'),
          subtitle: l10n.get('calcMethodSub'),
          emoji: '🧭',
          color: CategoryColors.prayer,
          child: const CalculationMethodCard(),
        ),
        const SizedBox(height: 26),
        // Roadmap 10: opt-in, local-only, adult-only (the summary voice is
        // an adult's, and a child's notebook carries no usage accounting).
        SectionCard(
          index: 18,
          title: l10n.get('wellbeingTitle'),
          subtitle: l10n.get('wellbeingSub'),
          emoji: '🌿',
          color: p.accent,
          child: const WellbeingCard(),
        ),
        const SizedBox(height: 26),
        SectionCard(
          index: 19,
          title: l10n.get('hideNumbersTitle'),
          subtitle: l10n.get('hideNumbersSub'),
          emoji: '🌿',
          color: p.accent,
          child: const HideNumbersCard(),
        ),
        if (role == UserRole.adultFemale) ...[
          const SizedBox(height: 26),
          SectionCard(
            index: 11,
            title: l10n.get('rukhsahTitle'),
            subtitle: l10n.get('rukhsahSub'),
            emoji: '🌙',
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
        child: const TextSizeSettingsBody(),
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
        _Tagged('backup cloud نسخة احتياطية سحابة', BackupCard(uid: user.id, index: 8)),
      ],
      if (role != UserRole.child) ...[
        const SizedBox(height: 26),
        SectionCard(
          index: 16,
          title: l10n.get('zakatTitle'),
          emoji: '🤲',
          color: p.pen,
          child: const ZakatCard(),
        ),
        const SizedBox(height: 26),
        SectionCard(
          index: 15,
          title: l10n.get('exportTitle'),
          emoji: '⬇',
          color: p.pen,
          child: const DataExportCard(),
        ),
      ],
      const SizedBox(height: 26),
      SectionCard(
        index: 20,
        title: l10n.get('connectedTitle'),
        subtitle: l10n.get('connectedSub'),
        emoji: '🔗',
        color: p.accent,
        child: const ConnectedCard(),
      ),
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
            // With no account there used to be nothing here at all — just the
            // word «زائر» and no way forward. The account was being asked for
            // at the worst possible moment (first launch, before she had seen
            // anything) and then never mentioned again when it would actually
            // have been useful.
            if (user == null) ...[
              const SizedBox(height: 8),
              Text(l10n.get('guestYouAre'), style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5)),
              const SizedBox(height: 14),
              TapScale(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
                ),
                child: SketchBorder(
                  color: p.pen,
                  width: 2,
                  seed: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Text('☁ ${l10n.get('guestMakeAccount')}', style: context.text.titleMedium?.copyWith(color: p.pen)),
                ),
              ),
            ],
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
                      child: Text('🔑 ${l10n.get('changePassword')}', style: context.text.titleMedium?.copyWith(color: p.pen)),
                    ),
                  ),
                  TapScale(
                    onTap: () => ref.read(authServiceProvider).signOut(),
                    child: SketchBorder(
                      color: p.margin,
                      width: 2,
                      seed: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Text('↩ ${l10n.get('signOut')}', style: context.text.titleMedium?.copyWith(color: p.margin)),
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

    // UX: eighteen-plus sections is a scroll, not a choice. While searching,
    // only matching sections stay (spacers/title/stamp step aside); clearing
    // the search restores the page exactly as it was — nothing is hidden by
    // default, the filter is entirely hers.
    final searching = _query.trim().isNotEmpty;
    bool matches(Widget w) => switch (w) {
          SectionCard(:final title, :final subtitle) => matchesSettingsQuery(_query, [title, subtitle]),
          _Tagged(:final keywords) => matchesSettingsQuery(_query, [keywords]),
          _ => false,
        };
    final visible = searching ? sections.where(matches).toList() : sections;

    return SingleChildScrollView(
      // UX: dragging the list puts the search keyboard away instead of
      // leaving it covering the sections she just filtered to.
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: PaperBackground(
        kind: PaperKind.dots,
        margin: true,
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (searching) SettingsTitle(l10n.get('settings')),
              if (!searching && visible.isNotEmpty) visible.first,
              SettingsSearchField(
                controller: _searchController,
                onChanged: (q) => setState(() => _query = q),
              ),
              if (searching && visible.isEmpty)
                SettingsSearchEmpty(onClear: () {
                  _searchController.clear();
                  setState(() => _query = '');
                }),
              for (var i = searching ? 0 : 1; i < visible.length; i++) ...[
                if (searching && i > 0) const SizedBox(height: 26),
                // While searching, results appear instantly — replaying a
                // stagger on every keystroke made filtering feel laggy.
                (searching || AppMotion.reduced(context))
                    ? visible[i]
                    : visible[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 350.ms).slideY(begin: 0.05),
              ],
              const SizedBox(height: 120),
            ],
          ),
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

class _Tagged extends StatelessWidget {
  final String keywords;
  final Widget child;
  const _Tagged(this.keywords, this.child);

  @override
  Widget build(BuildContext context) => child;
}
