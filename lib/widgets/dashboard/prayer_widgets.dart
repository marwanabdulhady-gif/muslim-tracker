import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/day_score.dart';
import '../../models/daily_entry.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';

/// Static info for each prayer row.
class PrayerSpec {
  final String key;
  final String doodle; // small emoji doodle in the margin
  final int? before;
  final int fard;
  final int? after;
  final bool isFard;
  const PrayerSpec(this.key, this.doodle, {this.before, required this.fard, this.after, this.isFard = true});
}

const adultPrayers = [
  PrayerSpec('fajr', '🌄', before: 2, fard: 2),
  PrayerSpec('duha', '🌤', fard: 8, isFard: false),
  PrayerSpec('dhuhr', '☀️', before: 4, fard: 4, after: 2),
  PrayerSpec('asr', '⛅', before: 4, fard: 4),
  PrayerSpec('maghrib', '🌇', fard: 3, after: 2),
  PrayerSpec('isha', '🌙', fard: 4, after: 2),
  PrayerSpec('witr', '✨', fard: 11, isFard: false),
];

String prayerDoodle(String key) =>
    adultPrayers.firstWhere((p) => p.key == key, orElse: () => adultPrayers.first).doodle;

/// Marks a prayer and celebrates when it completes the five.
void setFard(BuildContext context, WidgetRef ref, String key, bool value, {bool? onTime}) {
  final data = ref.read(dailyEntryProvider);
  final status = data.prayerStatus[key] ?? PrayerDetails();
  final before = fardPrayers.where((k) => data.prayerStatus[k]?.fard == true).length;
  // "On time" is its own star now (as in the printed journal); unticking clears it.
  ref.read(dailyEntryProvider.notifier).updatePrayer(
        key,
        status.copyWith(fard: value, onTime: value ? (onTime ?? status.onTime) : false),
      );
  if (value && fardPrayers.contains(key) && before == fardPrayers.length - 1) {
    Celebration.burst(context);
  }
}

/// A sticky note: "Next prayer: Asr" with a one-tap stamp button.
/// Once all five are logged it becomes a gold "accepted" stamp.
class NextPrayerCard extends ConsumerWidget {
  const NextPrayerCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final data = ref.watch(dailyEntryProvider);
    final p = context.palette;

    String? next;
    for (final k in fardPrayers) {
      if (data.prayerStatus[k]?.fard != true) {
        next = k;
        break;
      }
    }
    final left = fardPrayers.where((k) => data.prayerStatus[k]?.fard != true).length;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 30, 0, AppSpace.page + 10, 0),
      child: AnimatedSwitcher(
        duration: AppMotion.slow,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: RotationTransition(turns: Tween(begin: 0.02, end: 0.0).animate(a), child: child),
        ),
        child: next == null
            ? _AllDone(key: const ValueKey('done'), gold: p.accent)
            : StickyNote(
                key: ValueKey(next),
                angle: -0.015,
                child: Row(
                  children: [
                    Text(prayerDoodle(next), style: const TextStyle(fontSize: 36))
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .moveY(begin: 0, end: -3, duration: 1300.ms, curve: Curves.easeInOut),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.get('nextPrayer'),
                            style: context.text.labelLarge?.copyWith(color: const Color(0xFF7A6A3A)),
                          ),
                          Text(
                            l10n.get(next),
                            style: context.text.headlineMedium?.copyWith(color: const Color(0xFF2E2614), height: 1.1),
                          ),
                          Text(
                            '$left ${l10n.get('prayersLeft')}',
                            style: context.text.labelMedium?.copyWith(color: const Color(0xFF7A6A3A)),
                          ),
                        ],
                      ),
                    ),
                    TapScale(
                      onTap: () => setFard(context, ref, next!, true),
                      child: Transform.rotate(
                        angle: -0.06,
                        child: SketchBorder(
                          color: p.pen,
                          width: 2.2,
                          seed: 70,
                          fill: p.pen.withValues(alpha: 0.12),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Text(
                            '✓ ${l10n.get('prayedIt')}',
                            style: context.text.titleMedium?.copyWith(color: p.pen),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _AllDone extends StatelessWidget {
  final Color gold;
  const _AllDone({super.key, required this.gold});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Row(
      children: [
        InkStamp(center: '✓', ring: l10n.get('done'), color: gold, size: 78)
            .animate()
            .scale(begin: const Offset(2.2, 2.2), duration: 500.ms, curve: Curves.easeOutBack)
            .fadeIn(duration: 200.ms),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.get('allPrayersDone'), style: context.text.headlineSmall?.copyWith(color: p.ink)),
              Text(l10n.get('allPrayersDoneSub'), style: context.text.titleMedium?.copyWith(color: p.pen)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Bullet-journal prayer table: one ruled row per prayer, pen boxes for
/// sunnah before / fard / sunnah after with the rak'ah count written above.
class PrayerTimeline extends ConsumerWidget {
  final Color color;
  const PrayerTimeline({super.key, required this.color});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final data = ref.watch(dailyEntryProvider);
    final head = context.text.labelMedium?.copyWith(color: p.muted);

    return Column(
      children: [
        // column headings
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              const Expanded(child: SizedBox()),
              SizedBox(width: 40, child: Text('⏰\n${l10n.get('onTime')}', style: head?.copyWith(fontSize: 10, height: 1.1), textAlign: TextAlign.center)),
              _col(Text(l10n.get('sunnahBefore'), style: head, textAlign: TextAlign.center)),
              _col(Text(l10n.get('fard'), style: head?.copyWith(color: color, fontWeight: FontWeight.w800), textAlign: TextAlign.center)),
              _col(Text(l10n.get('sunnahAfter'), style: head, textAlign: TextAlign.center)),
            ],
          ),
        ),
        for (var i = 0; i < adultPrayers.length; i++)
          _PrayerRow(
            spec: adultPrayers[i],
            status: data.prayerStatus[adultPrayers[i].key] ?? PrayerDetails(),
            color: adultPrayers[i].isFard ? color : p.accent,
            seed: i,
          ),
      ],
    );
  }

  static Widget _col(Widget child) => SizedBox(width: 62, child: child);
}

class _PrayerRow extends ConsumerWidget {
  final PrayerSpec spec;
  final PrayerDetails status;
  final Color color;
  final int seed;

  const _PrayerRow({required this.spec, required this.status, required this.color, required this.seed});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final notifier = ref.read(dailyEntryProvider.notifier);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.ruled))),
      child: Row(
        children: [
          Text(spec.doodle, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Highlight(
                color: color.withValues(alpha: 0.22),
                on: status.fard,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l10n.get(spec.key), style: context.text.titleLarge?.copyWith(color: p.ink, height: 1.1)),
                    if (!spec.isFard)
                      Text(l10n.get('sunnah'), style: context.text.labelSmall?.copyWith(color: p.accent)),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            width: 40,
            child: spec.isFard
                ? OnTimeStar(
                    on: status.onTime && status.fard,
                    onTap: () => setFard(context, ref, spec.key, true, onTime: !(status.onTime && status.fard)),
                  )
                : const SizedBox(),
          ),
          _Box(
            count: spec.before,
            checked: status.sunnahBefore,
            color: color,
            seed: seed * 3,
            onTap: () => notifier.updatePrayer(spec.key, status.copyWith(sunnahBefore: !status.sunnahBefore)),
          ),
          _Box(
            count: spec.fard,
            checked: status.fard,
            color: color,
            seed: seed * 3 + 1,
            main: true,
            onTap: () => setFard(context, ref, spec.key, !status.fard),
          ),
          _Box(
            count: spec.after,
            checked: status.sunnahAfter,
            color: color,
            seed: seed * 3 + 2,
            onTap: () => notifier.updatePrayer(spec.key, status.copyWith(sunnahAfter: !status.sunnahAfter)),
          ),
        ],
      ),
    );
  }
}

class _Box extends StatelessWidget {
  final int? count;
  final bool checked;
  final Color color;
  final int seed;
  final bool main;
  final VoidCallback onTap;

  const _Box({
    required this.count,
    required this.checked,
    required this.color,
    required this.seed,
    required this.onTap,
    this.main = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (count == null) {
      // Not applicable: a light pencil dash, like an unused cell.
      return SizedBox(
        width: 62,
        child: Center(child: Text('—', style: TextStyle(color: p.border, fontSize: 16))),
      );
    }
    return SizedBox(
      width: 62,
      child: Semantics(
        button: true,
        checked: checked,
        child: TapScale(
          haptic: false,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$count',
                style: context.text.labelSmall?.copyWith(color: p.muted, height: 1),
              ),
              SketchCheckbox(
                checked: checked,
                color: color,
                boxColor: main ? p.ink.withValues(alpha: 0.85) : p.ink.withValues(alpha: 0.5),
                size: main ? 34 : 28,
                seed: seed,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fraction of the five fard prayers done.
double fardProgress(DailyEntry d) =>
    fardPrayers.where((k) => d.prayerStatus[k]?.fard == true).length / fardPrayers.length;


/// The red "prayed on time" star from the printed journal: pops and spins in.
class OnTimeStar extends StatelessWidget {
  final bool on;
  final VoidCallback onTap;
  const OnTimeStar({super.key, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      checked: on,
      child: TapScale(
        onTap: onTap,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: on ? 1 : 0),
          duration: const Duration(milliseconds: 650),
          curve: Curves.elasticOut,
          builder: (context, v, _) => Transform.rotate(
            angle: (1 - v.clamp(0.0, 1.0)) * (on ? -2.4 : 0),
            child: Transform.scale(
              scale: 0.85 + 0.35 * v.clamp(0.0, 1.2),
              child: Icon(
                on ? Icons.star_rounded : Icons.star_outline_rounded,
                size: 28,
                color: on ? const Color(0xFFE5484D) : p.ink.withValues(alpha: 0.55),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
