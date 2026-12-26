import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

import 'calm_screen.dart';
import 'ideas_screen.dart';
import '../factories/section_factory.dart';
import '../l10n/app_localizations.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/dashboard/coach_room.dart';
import '../widgets/dashboard/day_line_view.dart';
import '../widgets/dashboard/hero_header.dart';
import '../widgets/dashboard/light_day_view.dart';
import '../widgets/dashboard/overview.dart';
import '../widgets/dashboard/prayer_widgets.dart';
import '../widgets/dashboard/saved_days_note.dart';
import '../widgets/dashboard/week_strip.dart';
import '../widgets/dashboard/worship_extras.dart';
import '../logic/light_day.dart';
import '../logic/prayer_schedule.dart' show currentTime;
import '../logic/period_summary.dart';
import '../widgets/periods/period_views.dart';
import '../widgets/ai/ai_widgets.dart';
import '../widgets/ai/next_step_card.dart';
import '../widgets/companion/companion_card.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/paper_motion.dart';
import '../widgets/journal/doodle_icons.dart';

/// "line" = the day on one line (default), "cards" = one-page overview,
/// "full" = every section expanded, "room" = the coach's room.
final overviewModeProvider = StateProvider<String>(
  (ref) => Hive.box('settings').get('overviewMode', defaultValue: 'line') as String,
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
    final adult = role != UserRole.child;
    final chosen = ref.watch(overviewModeProvider);
    final mode = !adult && (chosen == 'line' || chosen == 'room') ? 'cards' : chosen; // children keep their cards
    final own = mode == 'line' || mode == 'room'; // the view comes first, and the notes after it
    final defs = SectionFactoryProvider.getFactory(role).sections(context, ref, data);
    final dayKey = '${DateFormat('yyyy-MM-dd').format(date)}_${role.name}';
    final period = ref.watch(periodProvider);
    final today = DateUtils.isSameDay(date, currentTime(ref));
    final light = today && ref.watch(lightLeftProvider) > 0;

    final top = <Widget>[
      if (adult && !own) const NextPrayerCard(),
      if (adult && date.weekday == DateTime.friday) ...[const SizedBox(height: 22), const FridayCard()],
    ];

    return SingleChildScrollView(
      child: PaperBackground(
        kind: PaperKind.ruled,
        margin: true,
        spacing: 30,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const HeroHeader(),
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
                      const SizedBox(height: 10),
                      if (light) const LightDayView() else Column(
                        key: ValueKey('$dayKey$mode'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (adult && today)
                            const Padding(
                              padding: EdgeInsetsDirectional.fromSTEB(AppSpace.page + 30, 8, AppSpace.page, 0),
                              child: Wrap(spacing: 10, runSpacing: 8, children: [LightDayDoor(), CalmDoor()]),
                            ),
                          for (var i = 0; i < top.length; i++)
                            PaperIn(index: i, child: top[i]),
                          if (DateUtils.isSameDay(date, DateTime.now())) ...[
                            if (!own) const CompanionCard(),
                            if (!own) PaperIn(index: top.length, child: const NextStepCard()),
                            if (date.weekday == DateTime.friday) WeeklyReviewCard(weekStart: weekStart(date)),
                          ],
                          _ViewHeader(title: l10n.get(switch (mode) { 'line' => 'lineTitle', 'room' => 'roomTitle', _ => 'dayAtGlance' }), mode: mode, line: adult),
                          if (mode == 'line') ...[
                            const DayLineView(),
                            if (DateUtils.isSameDay(date, DateTime.now())) const CompanionCard(),
                            if (DateUtils.isSameDay(date, DateTime.now())) const IdeaDoor(),
                            SectionDoors(sections: defs),
                          ] else if (mode == 'room') ...[
                            CoachRoom(sections: defs),
                            if (DateUtils.isSameDay(date, DateTime.now())) ...[
                              const SizedBox(height: 24),
                              const NextPrayerCard(),
                              const CompanionCard(),
                              const NextStepCard(),
                            ],
                          ] else if (mode == 'cards')
                            OverviewGrid(sections: defs)
                          else
                            for (var i = 0; i < defs.length; i++) ...[
                              if (i > 0) const SizedBox(height: 26),
                              PaperIn(index: i, child: Builder(builder: defs[i].build)),
                            ],
                        ],
                      ),
                    ],
                  ),
              },
            ),
            const SizedBox(height: 120),
          ],
        ),
      ),
    );
  }
}

/// Group heading with a small cards / full-page switch.
class _ViewHeader extends ConsumerWidget {
  final String title, mode;
  final bool line; // offers the day's line and the room
  const _ViewHeader({required this.title, required this.mode, required this.line});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    Widget opt(String m, IconData icon, String label) {
      final sel = mode == m;
      return Semantics(
        button: true,
        selected: sel,
        label: label,
        excludeSemantics: true,
        child: TapScale(
        onTap: () {
          ref.read(overviewModeProvider.notifier).state = m;
          Hive.box('settings').put('overviewMode', m);
        },
        child: AnimatedContainer(
          duration: AppMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: sel ? p.highlighter : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Doodle(icon, size: 16, color: sel ? p.pen : p.muted),
            if (sel) ...[
              const SizedBox(width: 3),
              Text(label, style: context.text.labelMedium?.copyWith(color: p.pen)),
            ],
          ]),
        ),
      ));
    }

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 30, 22, AppSpace.page, 16),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Highlight(
                color: p.highlighter,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(title, style: context.text.headlineSmall?.copyWith(color: p.ink)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (line) opt('line', Icons.timeline_rounded, l10n.get('viewLine')),
          if (line) opt('room', Icons.chair_rounded, l10n.get('viewRoom')),
          opt('cards', Icons.grid_view_rounded, l10n.get('viewCards')),
          opt('full', Icons.view_agenda_outlined, l10n.get('viewFull')),
        ],
      ),
    );
  }
}
