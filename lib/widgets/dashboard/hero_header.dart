import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../l10n/app_localizations.dart';
import '../../logic/day_score.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/gamification_provider.dart';
import '../../providers/reward_term_provider.dart';
import '../../providers/seasonal_provider.dart';
import '../../providers/hide_numbers_provider.dart';
import '../../logic/deed_metaphor.dart';
import '../../logic/dialect_profile.dart';
import '../../logic/seasonal_resolver.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../../theme/seasonal_palettes.dart';
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';
import '../ui/seasonal_ornament.dart';
import '../journal/doodle_icons.dart';

String formatGregorian(DateTime date, String lang) =>
    DateFormat(lang == 'ar' ? 'EEEE، d MMMM' : 'EEEE, d MMMM', lang).format(date);

String formatHijri(DateTime date, String lang) {
  HijriCalendar.setLocal(lang == 'ar' ? 'ar' : 'en');
  final h = HijriCalendar.fromDate(date);
  return '${h.hDay} ${h.longMonthName} ${h.hYear}';
}

String greetingKey(DateTime now) {
  final hr = now.hour;
  if (hr < 12) return 'greetingMorning';
  if (hr < 17) return 'greetingAfternoon';
  return 'greetingEvening';
}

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
    final city = ref.watch(cityProvider);
    final dialect = DialectProfile.fromCity(city);
    final stats = ref.watch(gamificationProvider);
    final gamification = ref.read(gamificationProvider.notifier);
    final streakGrace = gamification.streakGrace;
    final seasonal = ref.watch(seasonalProvider);
    final rewardTerm = ref.watch(rewardTermProvider);
    final score = DayScore.of(data, role, habits: ref.watch(habitsProvider));
    final kid = role == UserRole.child;
    // Roadmap 26: digits step aside only when she asked; a child's stars stay.
    final hideNumbers = ref.watch(hideNumbersProvider) && !kid;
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
            SeasonalOrnamentLayer(
              progress: score.progress,
              child: const _CoverStrip(),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutter, 14, AppSpace.gutter, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    kid
                        ? l10n.get('appTitleKids')
                        : dialect.greetingFor(DateTime.now(), lang,
                            female: ref.watch(userRoleProvider) == UserRole.adultFemale),
                    style: context.text.titleMedium?.copyWith(color: p.muted),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Flexible(
                        child: Text(
                          formatGregorian(date, lang),
                          style: context.text.displaySmall?.copyWith(color: p.ink, fontSize: 38, height: 1.15),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _DateButton(date: date),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: p.pen.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: p.pen.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      '☾ ${formatHijri(date, lang)}',
                      style: context.text.titleMedium?.copyWith(color: p.pen, fontWeight: FontWeight.w700),
                    ),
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
                            borderRadius: BorderRadius.circular(AppRadius.lg),
                            border: Border.all(color: p.accent.withValues(alpha: 0.7)),
                          ),
                          child: Text(
                            '✦ $seasonText',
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
            Container(
              margin: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 14, AppSpace.page, 4),
              padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 14),
              decoration: BoxDecoration(
                color: p.card.withValues(alpha: 0.82),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.pen.withValues(alpha: 0.28), width: 1.2),
                boxShadow: [BoxShadow(color: p.shadow, blurRadius: 14, offset: const Offset(0, 6))],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _ScoreRing(
                    score: score,
                    kid: kid,
                    hideNumber: hideNumbers,
                    label: kid ? l10n.get('stars') : l10n.get(rewardTerm.l10nKey),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AnimatedSwitcher(
                          duration: AppMotion.medium,
                          child: Text(
                            '“${l10n.get(encouragementKey(score.progress))}”',
                            key: ValueKey(encouragementKey(score.progress)),
                            style: context.text.titleLarge?.copyWith(color: p.ink, height: 1.3),
                          ),
                        ),
                        const SizedBox(height: 10),
                        _XpBar(progress: stats.levelProgress, remaining: stats.xpForNextLevel, hideNumber: hideNumbers),
                        // Growth metaphor under the XP bar (texts-based gamification).
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            stageCaption(stageForLevel(stats.level), lang),
                            style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.3),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Column(
                    children: [
                      InkStamp(
                        center: hideNumbers ? '✦' : '${stats.level}',
                        ring: l10n.get('level'),
                        color: p.accent,
                        size: 74,
                      ).animate().scale(
                            begin: const Offset(1.6, 1.6),
                            duration: 450.ms,
                            curve: Curves.easeOutBack,
                          ).fadeIn(duration: 200.ms),
                      if (stats.currentStreak > 0) ...[
                        const SizedBox(height: 8),
                        StickyNote(
                          angle: 0.06,
                          edge: NoteEdge.torn,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          child: Text(
                            hideNumbers ? '🔥\n${l10n.get('dayStreak')}' : '🔥 ${stats.currentStreak}\n${l10n.get('dayStreak')}',
                            textAlign: TextAlign.center,
                            style: context.text.labelMedium?.copyWith(color: NoteInk.onPaper, height: 1.1),
                          ),
                        ),
                      ],
                      // Never Miss Twice: one miss keeps the streak — soft
                      // self-compassion note instead of a broken-chain screen.
                      if (streakGrace && stats.currentStreak > 0) ...[
                        const SizedBox(height: 6),
                        Tooltip(
                          message: l10n.get('streak66Note'),
                          child: Semantics(
                            button: true,
                            label: l10n.get('streakGraceNote'),
                            hint: l10n.get('streak66Note'),
                            onTap: () => gamification.acknowledgeStreakGrace(),
                            child: ExcludeSemantics(
                              child: GestureDetector(
                                onTap: () => gamification.acknowledgeStreakGrace(),
                                child: Text(
                                  l10n.get('streakGraceNote'),
                                  textAlign: TextAlign.center,
                                  style: context.text.labelSmall?.copyWith(
                                    color: p.accent,
                                    height: 1.2,
                                    decoration: TextDecoration.underline,
                                    decorationColor: p.accent.withValues(alpha: 0.4),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        // Ribbon bookmark hanging from the cover.
        PositionedDirectional(
          top: 0,
          end: 26,
          child: RibbonBookmark(color: kid ? const Color(0xFFFF6B8B) : p.margin, height: 96)
              .animate()
              .slideY(begin: -1, end: 0, duration: 600.ms, curve: Curves.easeOutBack),
        ),
      ],
    );
  }
}

/// Kraft / leather cover band with stitching, like the top of a planner.
class _CoverStrip extends StatelessWidget {
  const _CoverStrip();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final top = MediaQuery.paddingOf(context).top;
    final isSeasonal = Theme.of(context).extension<SeasonalDecor>()?.isSeasonal ?? false;
    return Container(
      height: top + (isSeasonal ? 52 : 30),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: p.heroGradient),
        boxShadow: [BoxShadow(color: p.shadow, blurRadius: 8, offset: const Offset(0, 3))],
      ),
      child: CustomPaint(painter: _StitchPainter(Colors.white.withValues(alpha: 0.45))),
    );
  }
}

class _StitchPainter extends CustomPainter {
  final Color color;
  _StitchPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Sketch.pen(color, width: 1.3);
    final y = size.height - 8;
    for (double x = 6; x < size.width; x += 12) {
      canvas.drawLine(Offset(x, y), Offset(x + 6, y), paint);
    }
  }

  @override
  bool shouldRepaint(_StitchPainter old) => false;
}

class _ScoreRing extends StatelessWidget {
  final DayScore score;
  final bool kid;
  final String label;
  final bool hideNumber;
  const _ScoreRing({required this.score, required this.kid, required this.label, this.hideNumber = false});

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
          if (hideNumber)
            const Text('🌿', style: TextStyle(fontSize: 34, height: 1))
          else
            AnimatedCount(
              value: kid ? score.stars : score.hasanat,
              style: context.text.displaySmall?.copyWith(color: p.ink, height: 1, fontSize: 34),
            ),
          Text(label, style: context.text.labelMedium?.copyWith(color: p.muted)),
        ],
      ),
    );
    // It used to rock back and forth forever from the moment the day was
    // done. A one-off wiggle to say "you did it" is a celebration; the same
    // wiggle repeating for the rest of the afternoon is a hazard, and WCAG
    // 2.2.2 names it. So: once, and not at all if less motion was asked for.
    if (score.progress >= 1 && !AppMotion.reduced(context)) {
      ring = ring.animate().rotate(
          begin: -0.01, end: 0.01, duration: AppMotion.ring, curve: Curves.easeInOut);
    }
    return ring;
  }
}

/// Hand-drawn bar filled with marker hatching.
class _XpBar extends StatelessWidget {
  final double progress;
  final int remaining;
  final bool hideNumber;
  const _XpBar({required this.progress, required this.remaining, this.hideNumber = false});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(end: progress.clamp(0.0, 1.0)),
          duration: AppMotion.ring,
          curve: AppMotion.emphasized,
          builder: (context, v, _) => CustomPaint(
            size: const Size(double.infinity, 14),
            painter: _HatchBarPainter(v, p.accent, p.ink.withValues(alpha: 0.6),
                Directionality.of(context) == TextDirection.rtl),
          ),
        ),
        if (!hideNumber) ...[
          const SizedBox(height: 2),
          Text('$remaining ${l10n.get('xpToNext')}', style: context.text.labelSmall?.copyWith(color: p.muted)),
        ],
      ],
    );
  }
}

class _HatchBarPainter extends CustomPainter {
  final double v;
  final Color fill, outline;
  final bool rtl;
  _HatchBarPainter(this.v, this.fill, this.outline, this.rtl);

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(2);
    final w = r.width * v;
    final fillRect = rtl ? Rect.fromLTRB(r.right - w, r.top, r.right, r.bottom) : Rect.fromLTWH(r.left, r.top, w, r.height);
    canvas.save();
    canvas.clipRect(fillRect);
    final hatch = Sketch.pen(fill, width: 2.4);
    for (double x = r.left - r.height; x < r.right; x += 5) {
      canvas.drawLine(Offset(x, r.bottom), Offset(x + r.height, r.top), hatch);
    }
    canvas.restore();
    canvas.drawPath(Sketch.rect(r, 61, amp: 0.6), Sketch.pen(outline, width: 1.4));
  }

  @override
  bool shouldRepaint(_HatchBarPainter old) => old.v != v;
}

class _DateButton extends ConsumerWidget {
  final DateTime date;
  const _DateButton({required this.date});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    // UX/a11y: this was a ~28dp icon with no label — hard to hit and
    // invisible to a screen reader. The drawn chip stays small; the tap
    // target around it is 48dp and it now says what it does.
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).get('pickDate'),
      child: TapScale(
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            firstDate: DateTime(2024),
            lastDate: DateTime.now(),
            initialDate: date.isAfter(DateTime.now()) ? DateTime.now() : date,
          );
          if (picked != null) ref.read(currentDateProvider.notifier).state = picked;
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Center(
              child: SketchBorder(
                color: p.ink.withValues(alpha: 0.6),
                seed: 90,
                padding: const EdgeInsets.all(5),
                child: Doodle(Icons.edit_calendar_rounded, size: 18, color: p.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
