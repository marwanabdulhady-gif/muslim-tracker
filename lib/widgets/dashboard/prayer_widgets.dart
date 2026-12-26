import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/day_score.dart';
import '../../models/daily_entry.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../../logic/prayer_schedule.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';
import '../journal/doodle_icons.dart';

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

String fmtTime(DateTime t, String lang) => DateFormat('h:mm a', lang).format(t);

String fmtLeft(Duration d, AppLocalizations l10n) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  if (h == 0) return l10n.fmt('minutesShort', {'m': m});
  return l10n.fmt('hoursMinutesShort', {'h': h, 'm': m});
}

bool _isToday(DateTime d) => isSameDay(d, DateTime.now());

/// Marks a prayer. If it's logged today inside its time window it is
/// automatically starred "on time". Celebrates when it completes the five.
void setFard(BuildContext context, WidgetRef ref, String key, bool value, {bool? onTime}) {
  final data = ref.read(dailyEntryProvider);
  final day = ref.read(currentDateProvider);
  final schedule = ref.read(scheduleProvider);
  final status = data.prayerStatus[key] ?? PrayerDetails();
  final before = fardPrayers.where((k) => data.prayerStatus[k]?.fard == true).length;
  final auto = value && onTime == null && _isToday(day) && schedule.isOnTime(key, DateTime.now());
  ref.read(dailyEntryProvider.notifier).updatePrayer(
        key,
        status.copyWith(fard: value, onTime: value ? (onTime ?? (auto || status.onTime)) : false),
      );
  if (value && fardPrayers.contains(key) && before == fardPrayers.length - 1) {
    Celebration.burst(context);
  }
}

/// Fard prayers that should already have been prayed but aren't logged.
List<String> pendingPrayers(WidgetRef ref, DateTime now) {
  final data = ref.read(dailyEntryProvider);
  final day = ref.read(currentDateProvider);
  final schedule = ref.read(scheduleProvider);
  final today = _isToday(day);
  if (!today && day.isAfter(now)) return const [];
  return fardPrayers.where((k) {
    if (data.prayerStatus[k]?.fard == true) return false;
    if (!today) return true;
    return schedule.stateOf(k, now) == PrayerState.passed;
  }).toList();
}

/// Logs every pending prayer at once, with an undo snackbar.
void logPending(BuildContext context, WidgetRef ref) {
  final l10n = AppLocalizations.of(context);
  final now = DateTime.now();
  final notifier = ref.read(dailyEntryProvider.notifier);
  final data = ref.read(dailyEntryProvider);
  final keys = pendingPrayers(ref, now);
  if (keys.isEmpty) return;
  final previous = {for (final k in keys) k: data.prayerStatus[k] ?? PrayerDetails()};
  final before = fardPrayers.where((k) => data.prayerStatus[k]?.fard == true).length;
  for (final k in keys) {
    notifier.updatePrayer(k, previous[k]!.copyWith(fard: true));
  }
  HapticFeedback.mediumImpact();
  if (before + keys.length == fardPrayers.length) Celebration.burst(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      // Grandmother test: undo stays on screen long enough to read and tap.
      duration: const Duration(seconds: 6),
      content: Text(l10n.fmt('loggedN', {'n': keys.length})),
      action: SnackBarAction(
        label: l10n.get('undo'),
        textColor: context.palette.highlighter,
        onPressed: () => previous.forEach(notifier.updatePrayer),
      ),
    ));
}

/// The sticky note at the top of the page. It knows the real prayer times:
/// shows the prayer you're in now with a countdown and a one-tap "I prayed"
/// (auto on-time), lists prayers whose time passed without being logged with
/// a "log them all" button, and turns into a gold stamp once all five are in.
class NextPrayerCard extends ConsumerWidget {
  const NextPrayerCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prayerStatus = ref.watch(prayerStatusProvider);
    final day = ref.watch(currentDateProvider);
    final schedule = ref.watch(scheduleProvider);
    final now = currentTime(ref);
    final lang = ref.watch(localeProvider).languageCode;
    final p = context.palette;
    final today = _isToday(day);
    final allDone = fardPrayers.every((k) => prayerStatus[k]?.fard == true);
    final pending = pendingPrayers(ref, now);

    Widget content;
    String key;
    if (allDone) {
      key = 'done';
      content = _AllDone(gold: p.accent);
    } else {
      final current = today ? schedule.currentFard(now) : null;
      final currentLogged = current != null && prayerStatus[current]?.fard == true;
      final next = today ? schedule.nextFard(now) : null;
      const ink = NoteInk.onPaper;
      const soft = Color(0xFF7A6A3A);

      String doodle;
      String label;
      String title;
      String? sub;
      Widget? action;

      if (current != null && !currentLogged) {
        final end = schedule.windowOf(current)!.$2;
        doodle = prayerDoodle(current);
        label = l10n.get('timeNow');
        title = l10n.get(current);
        sub = '${l10n.get('timeLeft')} ${fmtLeft(end.difference(now), l10n)}';
        action = _StampButton(
          label: '✓ ${l10n.get('prayedIt')}',
          color: p.pen,
          onTap: () => setFard(context, ref, current, true),
        );
      } else if (next != null) {
        doodle = prayerDoodle(next);
        label = l10n.get('nextPrayer');
        title = l10n.get(next);
        final at = schedule.timeOf(next)!;
        sub = '${fmtTime(at, lang)} · ${l10n.get('startsIn')} ${fmtLeft(at.difference(now), l10n)}';
      } else {
        doodle = '📖';
        label = today ? l10n.get('nextPrayer') : DateFormat('EEEE d MMMM', lang).format(day);
        title = today ? l10n.get('fajr') : l10n.get('prayers');
        sub = today ? fmtTime(schedule.nextFajr, lang) : null;
      }
      key = '$label$title';

      content = StickyNote(
        angle: -0.015,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Builder(builder: (context) {
                  final moon = Text(doodle, style: const TextStyle(fontSize: 34));
                  if (AppMotion.reduced(context)) return moon;
                  return moon
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .moveY(begin: 0, end: -3, duration: 1300.ms, curve: Curves.easeInOut);
                }),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: context.text.labelLarge?.copyWith(color: soft)),
                      Text(title, style: context.text.headlineMedium?.copyWith(color: ink, height: 1.1)),
                      if (sub != null) Text(sub, style: context.text.labelMedium?.copyWith(color: soft)),
                    ],
                  ),
                ),
                if (action != null) action,
              ],
            ),
            if (pending.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(height: 1, color: const Color(0x333B3320)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${l10n.get('notLoggedYet')} ${pending.map(l10n.get).join('، ')}',
                      style: context.text.titleSmall?.copyWith(color: const Color(0xFF9A3B3B)),
                    ),
                  ),
                  _StampButton(
                    label: l10n.get('logPending'),
                    color: const Color(0xFF9A3B3B),
                    onTap: () => logPending(context, ref),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutter, 0, AppSpace.gutterEnd, 0),
      child: AnimatedSwitcher(
        duration: AppMotion.slow,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: RotationTransition(turns: Tween(begin: 0.02, end: 0.0).animate(a), child: child),
        ),
        child: KeyedSubtree(key: ValueKey(key), child: content),
      ),
    );
  }
}

class _StampButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _StampButton({required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return TapScale(
      onTap: onTap,
      child: Transform.rotate(
        angle: -0.05,
        child: SketchBorder(
          color: color,
          width: 2.2,
          seed: label.length + 60,
          fill: color.withValues(alpha: 0.12),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(label, style: context.text.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }
}

class _AllDone extends StatelessWidget {
  final Color gold;
  const _AllDone({required this.gold});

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
    final prayerStatus = ref.watch(prayerStatusProvider);
    final head = context.text.labelMedium?.copyWith(color: p.muted);

    return Column(
      children: [
        // column headings
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              const Expanded(child: SizedBox()),
              SizedBox(width: 40, child: Text('⏰\n${l10n.get('onTime')}', style: head?.copyWith(fontSize: 11, height: 1.1), textAlign: TextAlign.center)),
              _col(Text(l10n.get('sunnahBefore'), style: head, textAlign: TextAlign.center)),
              _col(Text(l10n.get('fard'), style: head?.copyWith(color: color, fontWeight: FontWeight.w800), textAlign: TextAlign.center)),
              _col(Text(l10n.get('sunnahAfter'), style: head, textAlign: TextAlign.center)),
            ],
          ),
        ),
        for (var i = 0; i < adultPrayers.length; i++)
          _PrayerRow(
            spec: adultPrayers[i],
            status: prayerStatus[adultPrayers[i].key] ?? PrayerDetails(),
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
    final schedule = ref.watch(scheduleProvider);
    final day = ref.watch(currentDateProvider);
    final lang = ref.watch(localeProvider).languageCode;
    final now = currentTime(ref);
    final today = _isToday(day);
    final time = schedule.timeOf(spec.key);
    final state = today ? schedule.stateOf(spec.key, now) : PrayerState.passed;
    final isNow = today && state == PrayerState.current;
    final missed = spec.isFard && !status.fard && state == PrayerState.passed && !day.isAfter(now);

    return AnimatedContainer(
      duration: AppMotion.perhaps(context, AppMotion.medium),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: isNow ? p.highlighter.withValues(alpha: 0.35) : null,
        border: Border(bottom: BorderSide(color: p.ruled)),
      ),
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
                    Wrap(
                      children: [
                        if (time != null)
                          Text(fmtTime(time, lang), style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.1)),
                        if (!spec.isFard)
                          Text(' · ${l10n.get('sunnah')}', style: context.text.labelSmall?.copyWith(color: p.accent, height: 1.1)),
                        if (isNow)
                          Text(' · ${l10n.get('now')}', style: context.text.labelSmall?.copyWith(color: p.pen, fontWeight: FontWeight.w800, height: 1.1)),
                        if (missed)
                          Text(' · ${l10n.get('missedQ')}', style: context.text.labelSmall?.copyWith(color: const Color(0xFFC0392B), fontWeight: FontWeight.w700, height: 1.1)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            width: 48,
            child: spec.isFard
                ? OnTimeStar(
                    label: '${l10n.get(spec.key)} · ${l10n.get('onTime')}',
                    on: status.onTime && status.fard,
                    onTap: () => setFard(context, ref, spec.key, true, onTime: !(status.onTime && status.fard)),
                  )
                : const SizedBox(),
          ),
          _Box(
            label: '${l10n.get(spec.key)} · ${l10n.get('sunnahBefore')}',
            count: spec.before,
            checked: status.sunnahBefore,
            color: color,
            seed: seed * 3,
            onTap: () => notifier.updatePrayer(spec.key, status.copyWith(sunnahBefore: !status.sunnahBefore)),
          ),
          _Box(
            label: '${l10n.get(spec.key)} · ${l10n.get('fard')}',
            count: spec.fard,
            checked: status.fard,
            color: color,
            seed: seed * 3 + 1,
            main: true,
            onTap: () => setFard(context, ref, spec.key, !status.fard),
          ),
          _Box(
            label: '${l10n.get(spec.key)} · ${l10n.get('sunnahAfter')}',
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
  final String label;
  final int? count;
  final bool checked;
  final Color color;
  final int seed;
  final bool main;
  final VoidCallback onTap;

  const _Box({
    required this.label,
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
        label: label,
        child: TapScale(
          haptic: false,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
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
      ),
    );
  }
}

/// Fraction of the five fard prayers done.
double fardProgress(DailyEntry d) =>
    fardPrayers.where((k) => d.prayerStatus[k]?.fard == true).length / fardPrayers.length;


/// The red "prayed on time" star from the printed journal: pops and spins in.
class OnTimeStar extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const OnTimeStar({super.key, required this.label, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      checked: on,
      label: label,
      child: TapScale(
        minTarget: 48,
        onTap: onTap,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: on ? 1 : 0),
          duration: AppMotion.slow,
          curve: Curves.elasticOut,
          builder: (context, v, _) => Transform.rotate(
            angle: (1 - v.clamp(0.0, 1.0)) * (on ? -2.4 : 0),
            child: Transform.scale(
              scale: 0.85 + 0.35 * v.clamp(0.0, 1.2),
              child: Doodle(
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
