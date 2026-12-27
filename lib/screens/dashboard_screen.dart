import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

import 'ideas_screen.dart';
import '../factories/section_factory.dart';
import '../l10n/app_localizations.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/dashboard/day_line_view.dart';
import '../widgets/dashboard/hero_header.dart';
import '../widgets/dashboard/overview.dart';
import '../widgets/dashboard/prayer_widgets.dart';
import '../widgets/dashboard/saved_days_note.dart';
import '../widgets/dashboard/week_strip.dart';
import '../widgets/dashboard/worship_extras.dart';
import '../logic/period_summary.dart';
import '../widgets/periods/period_views.dart';
import '../widgets/ai/ai_widgets.dart';
import '../widgets/ai/next_step_card.dart';
import '../widgets/companion/companion_card.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/room/view_switch.dart';
import '../widgets/ui/paper_motion.dart';

/// "line" = the day on one line (default), "cards" = one-page overview,
/// "full" = every section expanded.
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
    final mode = !adult && chosen == 'line' ? 'cards' : chosen; // children keep their cards
    final defs = SectionFactoryProvider.getFactory(role).sections(context, ref, data);
    final dayKey = '${DateFormat('yyyy-MM-dd').format(date)}_${role.name}';
    final period = ref.watch(periodProvider);

    final top = <Widget>[
      if (adult && mode != 'line') const NextPrayerCard(),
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
            if (period == Period.day)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 26, 8, AppSpace.page, 0),
                child: DayLooks(now: DayLook.values.asNameMap()[mode] ?? DayLook.line),
              ),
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
                      Column(
                        key: ValueKey('$dayKey$mode'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < top.length; i++)
                            PaperIn(index: i, child: top[i]),
                          if (DateUtils.isSameDay(date, DateTime.now())) ...[
                            if (mode != 'line') const CompanionCard(),
                            if (mode != 'line') PaperIn(index: top.length, child: const NextStepCard()),
                            if (date.weekday == DateTime.friday) WeeklyReviewCard(weekStart: weekStart(date)),
                          ],
                          _ViewHeader(l10n.get(mode == 'line' ? 'lineTitle' : 'dayAtGlance')),
                          if (mode == 'line') ...[
                            const DayLineView(),
                            if (DateUtils.isSameDay(date, DateTime.now())) const CompanionCard(),
                            if (DateUtils.isSameDay(date, DateTime.now())) const IdeaDoor(),
                            SectionDoors(sections: defs),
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

/// Group heading.
class _ViewHeader extends StatelessWidget {
  final String title;
  const _ViewHeader(this.title);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 30, 22, AppSpace.page, 16),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Highlight(
          color: p.highlighter,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(title, style: context.text.headlineSmall?.copyWith(color: p.ink)),
          ),
        ),
      ),
    );
  }
}
