import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:intl/intl.dart';

import '../factories/section_factory.dart';
import '../l10n/app_localizations.dart';
import '../logic/fatigue_mode.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/fatigue_provider.dart';
import '../providers/ui_chrome_provider.dart';
import '../providers/weekly_engine_provider.dart';
import '../widgets/ui/bottom_chrome.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/dashboard/fatigue_card.dart';
import '../widgets/dashboard/hero_header.dart';
import '../widgets/dashboard/day_room.dart';
import '../widgets/dashboard/overview.dart';
import '../widgets/dashboard/prayer_anchor_card.dart';
import '../widgets/dashboard/prayer_widgets.dart';
import '../widgets/dashboard/saved_days_note.dart';
import '../widgets/dashboard/return_card.dart';
import '../widgets/dashboard/vitality_card.dart';
import '../widgets/dashboard/week_strip.dart';
import '../widgets/dashboard/worship_extras.dart';
import '../widgets/selfcare/cycle_card.dart';
import '../logic/period_summary.dart';
import '../widgets/periods/period_views.dart';
import '../widgets/ai/ai_widgets.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/motion.dart';
import '../widgets/journal/doodle_icons.dart';

/// "room" = isometric day room (default), "cards" = one-page overview,
/// "full" = every section expanded.
final overviewModeProvider = StateProvider<String>(
  (ref) => Hive.box('settings').get('overviewMode', defaultValue: 'room') as String,
);

/// Today's journal page: the whole day at a glance; tap a note to zoom in.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final role = ref.watch(userRoleProvider);
    final data = ref.watch(dailyEntryProvider);
    final date = ref.watch(currentDateProvider);
    final mode = ref.watch(overviewModeProvider);
    final allDefs = SectionFactoryProvider.getFactory(role).sections(context, ref, data);
    final dayKey = '${DateFormat('yyyy-MM-dd').format(date)}_${role.name}';
    final adult = role != UserRole.child;
    final period = ref.watch(periodProvider);
    final weekStartDay = ref.watch(weekStartDayProvider);

    // «اليوم صعب؟» sits directly under the header, before anything else.
    //
    // The brief is explicit: the excuse mode "must be accessible from the home
    // screen. Do not hide it inside settings." The research reference names the
    // exact failure that instruction is written against — Habitica buried the
    // switch that stops the damage in its settings tree, and its own reviewers
    // listed that among the reasons people left. A control that exists for the
    // worst day has to be reachable on the worst day, and nobody goes looking
    // through settings on their worst day.
    final fatigue = ref.watch(fatiguePlanProvider);

    // During an excuse the optional zones are not built at all — they are not
    // dimmed, not collapsed, not marked. They are simply not there, and they
    // are still untouched when the excuse ends. `zoneVisible` shows anything it
    // does not recognise, so a section added later can never vanish during
    // somebody's worst week.
    final defs = fatigue.active
        ? [for (final d in allDefs) if (zoneVisible(d.id, fatigue)) d]
        : allDefs;

    final top = <Widget>[
      if (adult) const NextPrayerCard(),
      if (adult) ...[const SizedBox(height: 24), const PrayerAnchorCard()],
      if (adult && !fatigue.active) ...[const SizedBox(height: 24), const VitalityCard()],
      if (adult && date.weekday == DateTime.friday) ...[const SizedBox(height: 22), const FridayCard()],
      // A kind word on her days, without her having to open anything.
      if (role == UserRole.adultFemale) const CycleGentleNote(),
    ];

    // The coach note used to sit on top of this page forever, covering the
    // bottom corner of whatever you were reading. Scrolling down now sends it
    // away; stopping or scrolling up brings it back.
    return NotificationListener<UserScrollNotification>(
      onNotification: (n) {
        // Vertical only: swiping a horizontal strip (e.g. worship extras)
        // used to send the coach note away as if the page had scrolled.
        if (n.metrics.axis != Axis.vertical) return false;
        final visible = n.direction != ScrollDirection.reverse;
        if (ref.read(coachFabVisibleProvider) != visible) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            ref.read(coachFabVisibleProvider.notifier).state = visible;
          });
        }
        return false;
      },
      child: SingleChildScrollView(
        child: PaperBackground(
        kind: PaperKind.ruled,
        margin: true,
        spacing: 30,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const HeroHeader(),
            // Above the period switch, so it is within the first screenful
            // without scrolling on every phone we know about.
            if (adult) const FatigueCard(),
            const PeriodSwitch(),
            AnimatedSwitcher(
              duration: AppMotion.medium,
              switchInCurve: AppMotion.emphasized,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(a), child: child),
              ),
              child: switch (period) {
                Period.week => const WeekView(key: ValueKey('week')),
                Period.month => const MonthView(key: ValueKey('month')),
                Period.day => Column(
                    key: const ValueKey('day'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const WeekStrip(),
                      if (DateUtils.isSameDay(date, DateTime.now())) const SavedDaysNote(),
                      if (DateUtils.isSameDay(date, DateTime.now())) const ReturnCard(),
                      const SizedBox(height: 18),
                      Column(
                        key: ValueKey('$dayKey$mode'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (mode == 'room') ...[
                            _ViewHeader(title: l10n.get('dayAtGlance')),
                            DayRoom(sections: defs),
                          ] else ...[
                          for (var i = 0; i < top.length; i++)
                            AppMotion.reduced(context)
                                ? top[i]
                                : top[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 350.ms).slideY(begin: 0.06),
                          if (DateUtils.isSameDay(date, DateTime.now())) ...[
                            const DailyNudgeCard(),
                            const InsightsCard(),
                            if (date.weekday == DateTime.friday) WeeklyReviewCard(weekStart: weekStart(date, start: weekStartDay)),
                          ],
                          _ViewHeader(title: l10n.get('dayAtGlance')),
                          if (mode == 'cards')
                            OverviewGrid(sections: defs)
                          else
                            for (var i = 0; i < defs.length; i++) ...[
                              if (i > 0) const SizedBox(height: 26),
                              AppMotion.reduced(context)
                                ? Builder(builder: defs[i].build)
                                : Builder(builder: defs[i].build)
                                    .animate(delay: AppMotion.stagger * i)
                                    .fadeIn(duration: 380.ms)
                                    .slideY(begin: 0.06, end: 0, duration: 420.ms, curve: Curves.easeOutCubic),
                            ],
                          ],
                        ],
                      ),
                    ],
                  ),
              },
            ),
            // Room for the index tabs, the gesture bar and the coach note.
            // Was a bare `120`, which knew about none of them, so the last
            // card of a long page hid behind the note on some phones.
            SizedBox(height: bottomChromeHeight(context) + 96),
          ],
        ),
        ),
      ),
    );
  }
}

/// Group heading with a small cards / full-page switch.
class _ViewHeader extends ConsumerWidget {
  final String title;
  const _ViewHeader({required this.title});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final mode = ref.watch(overviewModeProvider);
    Widget opt(String m, IconData icon, String label) {
      final sel = mode == m;
      // UX/a11y: was ~24dp tall with no semantics; now a 48dp target that
      // announces itself as a selected/unselected button.
      return Semantics(
        button: true,
        selected: sel,
        label: label,
        child: TapScale(
        onTap: () {
          ref.read(overviewModeProvider.notifier).state = m;
          Hive.box('settings').put('overviewMode', m);
        },
        child: AnimatedContainer(
          duration: AppMotion.perhaps(context, AppMotion.fast),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: sel ? p.highlighter : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            Doodle(icon, size: 16, color: sel ? p.pen : p.muted),
            const SizedBox(width: 3),
            Text(label, style: context.text.labelMedium?.copyWith(color: sel ? p.pen : p.muted)),
          ]),
        ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutter, 22, AppSpace.page, 16),
      child: Row(
        children: [
          // Flexible, not Spacer: at large text scale the title plus the
          // two view options overflowed the row and clipped the switch.
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Highlight(
                color: p.highlighter,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  // No ellipsis: at 2.0 text the heading wraps instead of
                  // truncating the words that name the view.
                  child: Text(title,
                      style: context.text.headlineSmall?.copyWith(color: p.ink)),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: p.cardAlt.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.border.withValues(alpha: 0.6)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              opt('room', Icons.home_outlined, l10n.get('viewRoom')),
              opt('cards', Icons.grid_view_rounded, l10n.get('viewCards')),
              opt('full', Icons.view_agenda_outlined, l10n.get('viewFull')),
            ]),
          ),
        ],
      ),
    );
  }
}
