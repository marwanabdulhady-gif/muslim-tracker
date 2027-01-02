import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/habit_reminders.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../services/notification_service.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/animated_emoji.dart';
import '../journal/decor.dart';
import '../journal/paper.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';
import '../ui/motion.dart';
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';

class _Kind {
  final Nudge nudge;
  final String emoji;
  final EmojiMotion motion;
  final Color color;
  final Color note;
  final String titleKey, subKey;
  const _Kind(this.nudge, this.emoji, this.motion, this.color, this.note, this.titleKey, this.subKey);
}

const _kinds = [
  _Kind(Nudge.water, '💧', EmojiMotion.bounce, CategoryColors.water, Color(0xFFDDF1FB), 'waterNudge', 'waterNudgeSub'),
  _Kind(Nudge.exercise, '🏃', EmojiMotion.wiggle, CategoryColors.fitness, Color(0xFFDFF5E4), 'exerciseNudge', 'exerciseNudgeSub'),
  _Kind(Nudge.silat, '📞', EmojiMotion.ring, CategoryColors.family, Color(0xFFEDE4FF), 'silatNudge', 'silatNudgeSub'),
];

/// Settings card: water, exercise and family nudges, with a light touch.
class FunRemindersCard extends ConsumerWidget {
  final int index;
  const FunRemindersCard({super.key, this.index = 0});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return SectionCard(
      index: index,
      title: l10n.get('funReminders'),
      subtitle: l10n.get('funRemindersSub'),
      illustration: const AnimatedEmoji('🔔', motion: EmojiMotion.ring, size: 40, active: true),
      color: CategoryColors.streak,
      paper: PaperKind.dots,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < _kinds.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _NudgeTile(kind: _kinds[i], index: i)
                  .animate(delay: (90 * i).ms)
                  .fadeIn(duration: 350.ms)
                  .slideX(begin: i.isEven ? -0.08 : 0.08, curve: Curves.easeOutBack),
            ),
          InkText(l10n.get('funRemindersNote'), textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: p.muted)),
        ],
      ),
    );
  }
}

class _NudgeTile extends ConsumerWidget {
  final _Kind kind;
  final int index;
  const _NudgeTile({required this.kind, required this.index});

  bool _on(ReminderPrefs r) => switch (kind.nudge) {
        Nudge.water => r.water,
        Nudge.exercise => r.exercise,
        Nudge.silat => r.silat,
      };

  ReminderPrefs _with(ReminderPrefs r, bool v) => switch (kind.nudge) {
        Nudge.water => r.copyWith(water: v),
        Nudge.exercise => r.copyWith(exercise: v),
        Nudge.silat => r.copyWith(silat: v),
      };

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    final r = ref.read(remindersProvider);
    final turningOn = !_on(r);
    HapticFeedback.mediumImpact();
    if (turningOn && !await NotificationService.requestPermission()) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).get('notifDenied'))));
      }
      return;
    }
    ref.read(remindersProvider.notifier).set(_with(ref.read(remindersProvider), turningOn));
    if (turningOn && context.mounted) {
      Celebration.burst(context, count: 30, colors: [kind.color, CategoryColors.gold, Colors.white]);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final r = ref.watch(remindersProvider);
    final on = _on(r);
    final lang = ref.watch(localeProvider).languageCode;
    final her = ref.watch(speaksToHerProvider);
    final sample = pickNudge(kind.nudge, DateTime.now(), salt: index);

    return AnimatedContainer(
      duration: AppMotion.medium,
      curve: AppMotion.emphasized,
      transform: Matrix4.rotationZ(on ? (index.isEven ? -0.006 : 0.006) : 0),
      child: StickyNote(
        color: on ? kind.note : kind.note.withValues(alpha: 0.55),
        angle: 0,
        curl: true,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AnimatedScale(
                  scale: on ? 1.15 : 0.95,
                  duration: AppMotion.slow,
                  curve: Curves.elasticOut,
                  child: AnimatedEmoji(kind.emoji, motion: kind.motion, size: 34, active: on),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.get(kind.titleKey),
                          style: context.text.titleLarge?.copyWith(color: const Color(0xFF2B2B2B), fontWeight: FontWeight.w800)),
                      Text(l10n.get(kind.subKey),
                          style: context.text.bodySmall?.copyWith(color: const Color(0xFF5A5A5A), height: 1.3)),
                    ],
                  ),
                ),
                _MoodToggle(on: on, color: kind.color, onTap: () => _toggle(context, ref)),
              ],
            ),
            AnimatedSize(
              duration: AppMotion.medium,
              curve: AppMotion.emphasized,
              child: !on
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _options(context, ref, r),
                          const SizedBox(height: 8),
                          // a peek at the kind of message you'll get
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: kind.color.withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(sample.title(lang, her: her),
                                          style: context.text.titleSmall?.copyWith(color: const Color(0xFF2B2B2B), fontWeight: FontWeight.w800)),
                                      Text(sample.body(lang, her: her), style: context.text.bodySmall?.copyWith(color: const Color(0xFF4A4A4A))),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TapScale(
                                  onTap: () {
                                    final t = pickNudge(kind.nudge, DateTime.now(), salt: DateTime.now().second);
                                    showNudgeBubble(context, kind.emoji, t.title(lang), t.body(lang), kind.color);
                                    NotificationService.showNow(kind.nudge, t, lang, her: ref.read(speaksToHerProvider));
                                  },
                                  child: SketchBorder(
                                    color: kind.color,
                                    seed: index + 70,
                                    fill: kind.color.withValues(alpha: 0.12),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    child: InkText('👀 ${l10n.get('tryIt')}',
                                        style: context.text.labelLarge?.copyWith(color: kind.color, fontWeight: FontWeight.w800)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _options(BuildContext context, WidgetRef ref, ReminderPrefs r) {
    final l10n = AppLocalizations.of(context);
    void set(ReminderPrefs n) {
      HapticFeedback.selectionClick();
      ref.read(remindersProvider.notifier).set(n);
    }

    switch (kind.nudge) {
      case Nudge.water:
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(l10n.get('every'), style: context.text.labelLarge),
            for (final h in const [1, 2, 3])
              _Pill(
                label: l10n.get('every${h}h'),
                selected: r.waterEvery == h,
                color: kind.color,
                onTap: () => set(r.copyWith(waterEvery: h)),
              ),
            Text(l10n.get('fromHour'), style: context.text.labelLarge),
            _TimePill(minutes: r.waterFrom * 60, color: kind.color, hourOnly: true, onPick: (m) => set(r.copyWith(waterFrom: m ~/ 60))),
            Text(l10n.get('toHour'), style: context.text.labelLarge),
            _TimePill(minutes: r.waterTo * 60, color: kind.color, hourOnly: true, onPick: (m) => set(r.copyWith(waterTo: m ~/ 60))),
          ],
        );
      case Nudge.exercise:
        return Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(l10n.get('dailyAt'), style: context.text.labelLarge),
          _TimePill(minutes: r.exerciseAt, color: kind.color, onPick: (m) => set(r.copyWith(exerciseAt: m))),
          Text(l10n.get('skipIfDone'), style: context.text.labelSmall?.copyWith(color: const Color(0xFF6B6B6B))),
        ]);
      case Nudge.silat:
        const order = [DateTime.saturday, DateTime.sunday, DateTime.monday, DateTime.tuesday, DateTime.wednesday, DateTime.thursday, DateTime.friday];
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 5, runSpacing: 5, children: [
            for (final d in order)
              _Pill(label: l10n.get('wd$d'), selected: r.silatDay == d, color: kind.color, onTap: () => set(r.copyWith(silatDay: d))),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(l10n.get('weeklyAt'), style: context.text.labelLarge),
            _TimePill(minutes: r.silatAt, color: kind.color, onPick: (m) => set(r.copyWith(silatAt: m))),
          ]),
        ]);
    }
  }
}

/// On/off switch with a face: sleepy when off, beaming when on.
class _MoodToggle extends StatelessWidget {
  final bool on;
  final Color color;
  final VoidCallback onTap;
  const _MoodToggle({required this.on, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      toggled: on,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.medium,
          curve: AppMotion.emphasized,
          width: 62,
          height: 34,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: on ? color : p.border.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(20),
            boxShadow: on ? [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 10)] : null,
          ),
          child: AnimatedAlign(
            duration: AppMotion.medium,
            curve: Curves.easeOutBack,
            alignment: on ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
            child: AnimatedRotation(
              turns: on ? 0 : -0.1,
              duration: AppMotion.medium,
              child: Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: AnimatedSwitcher(
                  duration: AppMotion.fast,
                  transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                  child: InkText(on ? '😄' : '😴', key: ValueKey(on), style: const TextStyle(fontSize: 17)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  const _Pill({required this.label, required this.selected, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return TapScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? color : Colors.white.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: selected ? 1 : 0.4)),
        ),
        child: InkText(label,
            style: context.text.labelLarge?.copyWith(color: selected ? Colors.white : const Color(0xFF2B2B2B), fontWeight: FontWeight.w700)),
      ),
    );
  }
}

String formatMinutes(BuildContext context, int minutes) {
  return MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60));
}

class _TimePill extends StatelessWidget {
  final int minutes;
  final Color color;
  final bool hourOnly;
  final ValueChanged<int> onPick;
  const _TimePill({required this.minutes, required this.color, required this.onPick, this.hourOnly = false});

  @override
  Widget build(BuildContext context) {
    return TapScale(
      onTap: () async {
        final t = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
        );
        if (t != null) onPick(t.hour * 60 + (hourOnly ? 0 : t.minute));
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color, width: 1.4),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Doodle(Icons.schedule_rounded, size: 15, color: color),
          const SizedBox(width: 4),
          Text(formatMinutes(context, minutes),
              style: context.text.labelLarge?.copyWith(color: const Color(0xFF2B2B2B), fontWeight: FontWeight.w800)),
        ]),
      ),
    );
  }
}

OverlayEntry? _activeNudgeBubble;

/// A pretend notification that drops in from the top of the screen.
///
/// Only one bubble exists at a time: tapping “try it” repeatedly used to
/// stack identical bubbles, so dismissing the top one revealed another —
/// the popup felt stuck until every copy was tapped.
void showNudgeBubble(BuildContext context, String emoji, String title, String body, Color color) {
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;
  HapticFeedback.lightImpact();

  final previous = _activeNudgeBubble;
  if (previous != null && previous.mounted) previous.remove();
  _activeNudgeBubble = null;

  late OverlayEntry entry;
  var removed = false;
  void removeOnce() {
    if (removed) return;
    removed = true;
    if (identical(_activeNudgeBubble, entry)) _activeNudgeBubble = null;
    if (entry.mounted) entry.remove();
  }

  entry = OverlayEntry(
    builder: (ctx) => _Bubble(emoji: emoji, title: title, body: body, color: color, onDone: removeOnce),
  );
  _activeNudgeBubble = entry;
  overlay.insert(entry);
}

class _Bubble extends StatefulWidget {
  final String emoji, title, body;
  final Color color;
  final VoidCallback onDone;
  const _Bubble({required this.emoji, required this.title, required this.body, required this.color, required this.onDone});

  @override
  State<_Bubble> createState() => _BubbleState();
}

class _BubbleState extends State<_Bubble> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
  Timer? _autoDismiss;
  Timer? _forceDismiss;
  bool _dismissing = false;

  /// Single-flight dismissal. The hard fallback guarantees removal even if
  /// the reverse animation's future never completes (muted ticker), and
  /// [dispose] cancels both timers so nothing fires after the entry is gone.
  Future<void> _dismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _autoDismiss?.cancel();
    _forceDismiss = Timer(const Duration(milliseconds: 650), () {
      if (mounted) widget.onDone();
    });
    try {
      await _c.reverse();
    } catch (_) {
      // Disposed by the fallback above; removal already happened.
    } finally {
      _forceDismiss?.cancel();
    }
    if (mounted) widget.onDone();
  }

  @override
  void initState() {
    super.initState();
    _c.forward();
    _autoDismiss = Timer(const Duration(milliseconds: 3600), _dismiss);
  }

  @override
  void dispose() {
    _autoDismiss?.cancel();
    _forceDismiss?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final top = MediaQuery.paddingOf(context).top + 10;
    return Positioned(
      top: top,
      left: 12,
      right: 12,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, -1.6), end: Offset.zero).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutBack)),
        child: Material(
          color: Colors.transparent,
          child: GestureDetector(
            onTap: _dismiss,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: widget.color.withValues(alpha: 0.5), width: 1.5),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 6))],
              ),
              child: Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: widget.color.withValues(alpha: 0.15), shape: BoxShape.circle),
                  child: AnimatedEmoji(widget.emoji, motion: EmojiMotion.bounce, size: 24, active: true),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(AppLocalizations.of(context).get('appTitle'), style: context.text.labelSmall?.copyWith(color: p.muted)),
                    Text(widget.title, style: context.text.titleMedium?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
                    Text(widget.body, style: context.text.bodySmall?.copyWith(color: p.ink)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
