import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../l10n/app_localizations.dart';
import '../../logic/prayer_schedule.dart' show currentTime;
import '../../logic/light_day.dart';
import '../../logic/day_light.dart';
import '../../logic/day_score.dart';
import '../../logic/garden.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/seasonal_provider.dart';
import '../../logic/seasonal_resolver.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../garden/garden_card.dart';
import '../journal/page_header.dart';
import '../journal/sketch.dart';
import '../sky/sky_strip.dart';
import '../ui/motion.dart';
import '../ui/paper_motion.dart';
import '../ui/seasonal_ornament.dart';
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';
import '../illustrations/flipbook.dart';

String formatGregorian(DateTime date, String lang) =>
    DateFormat(lang == 'ar' ? 'EEEE، d MMMM' : 'EEEE, d MMMM', lang).format(date);

String formatHijri(DateTime date, String lang) {
  HijriCalendar.setLocal(lang == 'ar' ? 'ar' : 'en');
  final h = HijriCalendar.fromDate(date);
  return '${h.hDay} ${h.longMonthName} ${h.hYear}';
}

String greetingKey(DayPart part) => switch (part) {
      DayPart.fajr || DayPart.duha => 'greetingMorning',
      DayPart.dhuhr || DayPart.asr => 'greetingAfternoon',
      DayPart.maghrib || DayPart.isha || DayPart.night => 'greetingEvening',
    };

String encouragementKey(double p) {
  if (p >= 1) return 'encourage4';
  if (p >= 0.75) return 'encourage3';
  if (p >= 0.5) return 'encourage2';
  if (p > 0) return 'encourage1';
  return 'encourage0';
}

/// The top of today's journal page.
class HeroHeader extends ConsumerWidget {
  const HeroHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final role = ref.watch(userRoleProvider);
    final data = ref.watch(dailyEntryProvider);
    final date = ref.watch(currentDateProvider);
    final lang = ref.watch(localeProvider).languageCode;
    final seasonal = ref.watch(seasonalProvider);
    ref.watch(lightDaysProvider); // the score asks for less on a light day
    final score = DayScore.of(data, role, habits: ref.watch(habitsProvider));
    final kid = role == UserRole.child;
    final light = ref.watch(lightLeftProvider) > 0 && DateUtils.isSameDay(date, currentTime(ref));
    final words = light ? 'lightEncourage' : encouragementKey(score.progress);
    final seasonText = (!kid && !seasonal.isNone)
        ? (seasonal.phase.hasDate
            ? seasonalGreeting(seasonal, lang)
            : l10n.get(switch (seasonal.event) {
                SeasonalEvent.ramadan => 'seasonRamadan',
                SeasonalEvent.lastTenNights => 'seasonLastTen',
                SeasonalEvent.eidFitr => 'seasonEidFitr',
                SeasonalEvent.dhulHijjah => 'seasonDhulHijjah',
                SeasonalEvent.eidAdha => 'seasonEidAdha',
                SeasonalEvent.muharram => 'seasonMuharram',
                SeasonalEvent.israMiraj => 'seasonIsraMiraj',
                SeasonalEvent.none => 'seasonAuto',
              }))
        : '';

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SeasonalOrnamentLayer(progress: score.progress, child: const CoverStrip()),
            const SkyStrip(),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 30, 14, AppSpace.page + 30, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkText(
                    kid ? l10n.get('appTitleKids') : l10n.get(greetingKey(ref.watch(dayLightProvider).part)),
                    style: context.text.titleMedium?.copyWith(color: p.muted),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Flexible(
                        child: InkWrite(
                          key: ValueKey(DateUtils.dateOnly(date)),
                          child: Text(
                            formatGregorian(date, lang),
                            style: context.text.displaySmall?.copyWith(color: p.ink, fontSize: 34, height: 1.1),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _DateButton(date: date),
                    ],
                  ),
                  InkText(
                    '☾ ${formatHijri(date, lang)}',
                    style: context.text.titleMedium?.copyWith(color: p.pen),
                  ),
                  if (seasonText.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: p.cardAlt,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: p.accent.withValues(alpha: 0.7)),
                          ),
                          child: Text(
                            seasonText,
                            style: context.text.labelMedium?.copyWith(
                              color: p.pen,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (seasonal.event == SeasonalEvent.lastTenNights)
                          TenNightsStars(
                            currentNight: seasonal.phase.lastTenNight,
                            accent: p.pen,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 24, 10, AppSpace.page, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (kid) _StarRing(score: score) else DayPlant(growth: score.progress),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AnimatedSwitcher(
                          duration: AppMotion.medium,
                          child: Text(
                            '“${l10n.get(words)}”',
                            key: ValueKey(words),
                            style: context.text.titleLarge?.copyWith(color: p.ink, height: 1.3),
                          ),
                        ),
                        if (!kid) ...[
                          const SizedBox(height: 6),
                          Text(
                            l10n.get(PlantStage.of(score.progress).line, her: ref.watch(speaksToHerProvider)),
                            style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.3),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (!kid)
              const Padding(
                padding: EdgeInsetsDirectional.fromSTEB(AppSpace.page + 24, 12, AppSpace.page, 0),
                child: StepStrip(),
              ),
          ],
        ),
        // Ribbon bookmark hanging from the cover.
        PositionedDirectional(
          top: 0,
          end: 26,
          child: PageRibbon(color: kid ? const Color(0xFFFF6B8B) : null),
        ),
      ],
    );
  }
}

/// A child's stars today.
class _StarRing extends StatelessWidget {
  final DayScore score;
  const _StarRing({required this.score});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget ring = SketchRing(
      progress: score.progress,
      size: 108,
      stroke: 4,
      color: p.pen,
      track: p.border.withValues(alpha: 0.6),
      seed: 77,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedCount(
            value: score.stars,
            style: context.text.displaySmall?.copyWith(color: p.ink, height: 1, fontSize: 34),
          ),
          Text(AppLocalizations.of(context).get('stars'), style: context.text.labelMedium?.copyWith(color: p.muted)),
        ],
      ),
    );
    if (score.progress >= 1) {
      ring = Flip(
        builder: (context, page, child) => Transform.rotate(angle: 0.063 * math.sin(page / 9 * math.pi), child: child),
        child: ring,
      );
    }
    return ring;
  }
}

class _DateButton extends ConsumerWidget {
  final DateTime date;
  const _DateButton({required this.date});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return TapScale(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          firstDate: DateTime(2024),
          lastDate: DateTime.now(),
          initialDate: date.isAfter(DateTime.now()) ? DateTime.now() : date,
        );
        if (picked != null) ref.read(currentDateProvider.notifier).state = picked;
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: SketchBorder(
          color: p.ink.withValues(alpha: 0.6),
          seed: 90,
          padding: const EdgeInsets.all(5),
          child: Doodle(Icons.edit_calendar_rounded, size: 18, color: p.ink),
        ),
      ),
    );
  }
}
