import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../data/docs/fitness.dart';
import '../../data/docs/heart.dart';
import '../../data/docs/relatives.dart';
import '../../data/docs/synced_doc.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/day_score.dart';
import '../../logic/day_log.dart';
import '../../data/docs/expenses.dart';
import '../../logic/dialect_profile.dart';
import '../../logic/insights.dart';
import '../../logic/offline_coach.dart';
import '../../providers/woop_provider.dart';
import '../../logic/period_summary.dart';
import '../../logic/screen_time.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/screen_time_provider.dart';
import '../../screens/section_screen.dart';
import '../../services/ai_coach.dart';
import '../../services/local_coach.dart';
import '../../services/notification_service.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/animated_emoji.dart';
import '../illustrations/base.dart';
import '../illustrations/figures.dart';
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';
import '../journal/doodle_icons.dart';
import 'local_model_widgets.dart';

/// The coach's ink: a muted sage, like the washi tape on its note.
const coachColor = Color(0xFF5E7D6A);

/// The coach for this profile: a girl in a hijab for the woman's profile,
/// a bearded man for the man's (faceless, like the journal's figures).
/// It shows how it feels with its body ([mood]); with [react] a tap makes it
/// jump for joy for a moment.
class CoachAvatar extends ConsumerStatefulWidget {
  final double size;
  final CoachMood mood;
  final bool react;
  const CoachAvatar({super.key, this.size = 40, this.mood = CoachMood.calm, this.react = false});

  @override
  ConsumerState<CoachAvatar> createState() => _CoachAvatarState();
}

class _CoachAvatarState extends ConsumerState<CoachAvatar> {
  CoachMood? _reaction;
  int _taps = 0;

  void _poke() {
    HapticFeedback.lightImpact();
    final tap = ++_taps;
    setState(() => _reaction = tap.isOdd ? CoachMood.cheer : CoachMood.happy);
    Future.delayed(const Duration(milliseconds: 2400), () {
      if (mounted && tap == _taps) setState(() => _reaction = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final style = switch (ref.watch(userRoleProvider)) {
      UserRole.adultFemale => FigureStyle.woman,
      UserRole.child => FigureStyle.kid,
      _ => FigureStyle.man,
    };
    final mood = _reaction ?? widget.mood;
    final period = switch (mood) {
      CoachMood.calm || CoachMood.care => const Duration(seconds: 3),
      CoachMood.think => const Duration(milliseconds: 2400),
      _ => const Duration(milliseconds: 1600),
    };
    final avatar = AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (child, a) =>
          ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(a), child: FadeTransition(opacity: a, child: child)),
      child: Illustration(
        key: ValueKey(mood),
        painter: coachPainter(style, mood),
        color: coachColor,
        size: widget.size,
        period: period,
      ),
    );
    if (!widget.react) return avatar;
    return GestureDetector(onTap: _poke, child: avatar);
  }
}

/// How the coach feels about a week's average.
CoachMood moodForScore(int percent) => percent >= 70 ? CoachMood.cheer : (percent >= 40 ? CoachMood.happy : CoachMood.care);

/// How the coach feels answering a ready question.
CoachMood moodForPreset(String id, CoachData d, CoachReply r) => switch (id) {
      'week' => d.last7.loggedDays < 2 ? CoachMood.wave : moodForScore(d.last7.avgPercent),
      'busy' || 'down' => CoachMood.care,
      'fajr' => CoachMood.think,
      'today' => r.actions.isEmpty ? CoachMood.cheer : CoachMood.think,
      _ => CoachMood.happy,
    };

/// The coach's everyday mood on the journal page, from today's page.
CoachMood moodForToday(WidgetRef ref) {
  final e = ref.watch(dailyEntryProvider);
  final fard = fardPrayers.where((k) => e.prayerStatus[k]?.fard == true).length;
  final h = DateTime.now().hour;
  if (fard == 5 && e.quranRead) return CoachMood.cheer;
  if (fard >= 3) return CoachMood.happy;
  if (h < 11 && fard <= 1) return CoachMood.wave;
  return CoachMood.calm;
}

// ---------------------------------------------------------------- shared

/// The on-device insights for today.
List<Insight> currentInsights(WidgetRef ref) {
  final role = ref.watch(userRoleProvider);
  final prefs = ref.watch(remindersProvider);
  final screenPrefs = ref.watch(screenTimePrefsProvider);
  final screenSnap = screenPrefs.enabled ? ref.watch(usageStatsProvider) : null;
  final arabic = ref.watch(localeProvider).languageCode == 'ar';
  ref.watch(dailyEntryProvider);
  String screenText(Duration d) => formatScreenDuration(d, arabic: arabic);
  return findInsights(
    history: HistoryRepo.forRole(role),
    now: DateTime.now(),
    heart: ref.watch(heartProvider),
    relatives: ref.watch(relativesProvider),
    waterRemindersOn: prefs.water,
    prayerRemindersOn: prefs.prayers,
    screenTime: screenSnap,
    screenTimeLimitMinutes: screenPrefs.limitMinutes,
    screenTimeText: screenSnap == null ? null : screenText(screenSnap.total),
    screenLimitText: screenText(Duration(minutes: screenPrefs.limitMinutes)),
    screenTopText: screenSnap?.topApp == null ? null : screenText(screenSnap!.topApp!.foreground),
  );
}

/// What the coach sees right now (numbers only).
Map<String, dynamic> currentCoachContext(WidgetRef ref) {
  final role = ref.read(userRoleProvider);
  return buildCoachContext(
    history: HistoryRepo.forRole(role),
    role: role,
    now: DateTime.now(),
    habits: role == UserRole.child ? null : ref.read(habitsProvider),
    heart: ref.read(heartProvider),
    insights: currentInsights(ref),
    screenTime: ref.read(screenTimePrefsProvider).enabled ? ref.read(usageStatsProvider) : null,
    screenTimeLimitMinutes: ref.read(screenTimePrefsProvider).limitMinutes,
  );
}

/// Everything the offline coach reads, right now.
CoachData currentCoachData(WidgetRef ref, AppLocalizations l10n) {
  final role = ref.read(userRoleProvider);
  final city = ref.read(cityProvider);
  return CoachData(
    history: HistoryRepo.forRole(role),
    role: role,
    now: DateTime.now(),
    l10n: l10n,
    habits: role == UserRole.child ? null : ref.read(habitsProvider),
    heart: ref.read(heartProvider),
    relatives: ref.read(relativesProvider),
    screenTime: ref.read(screenTimePrefsProvider).enabled ? ref.read(usageStatsProvider) : null,
    screenTimeLimitMinutes: ref.read(screenTimePrefsProvider).limitMinutes,
    dialect: DialectProfile.fromCity(city),
  );
}

String aiErrorText(AppLocalizations l10n, Object e) => l10n.get(switch (e) {
      AiError(code: 'daily_limit') => 'aiErrLimit',
      AiError(code: 'no_access') => 'aiErrAccess',
      AiError(code: 'offline') => 'aiErrOffline',
      AiError(code: 'refusal') => 'aiErrRefusal',
      _ => 'aiErrServer',
    });

/// Runs an action the user tapped (insight, coach or nudge). Returns a
/// confirmation line, or null if nothing happened.
Future<String?> applyCoachAction(BuildContext context, WidgetRef ref, CoachAction a) async {
  final l10n = AppLocalizations.of(context);
  final today = dayKey(DateTime.now());
  HapticFeedback.mediumImpact();
  switch (a.type) {
    case 'set_main_task':
      ref.read(currentDateProvider.notifier).state = DateTime.now();
      ref.read(dailyEntryProvider.notifier).updateMainTask(a.value);
      return l10n.get('aiDoneTask');
    case 'add_todo':
      ref.read(currentDateProvider.notifier).state = DateTime.now();
      ref.read(dailyEntryProvider.notifier).updateRoleTask(a.value.trim(), false);
      return l10n.get('aiDoneTodo');
    case 'enable_reminder':
      if (!await NotificationService.requestPermission()) return l10n.get('notifDenied');
      final r = ref.read(remindersProvider);
      final next = switch (a.value) {
        'water' => r.copyWith(water: true),
        'exercise' => r.copyWith(exercise: true),
        'silat' => r.copyWith(silat: true),
        'azkar' => r.copyWith(azkar: true),
        _ => r.copyWith(prayers: true),
      };
      ref.read(remindersProvider.notifier).set(next);
      return l10n.get('aiDoneReminder');
    case 'start_plan':
      ref.read(fitnessProvider.notifier).startPlan(a.value);
      return l10n.get('aiDonePlan');
    case 'plan_relative':
      if (!ref.read(relativesProvider).planOn(today).contains(a.value)) {
        ref.read(relativesProvider.notifier).togglePlan(today, a.value);
      }
      return l10n.get('aiDoneRelative');
    case 'open_usage_settings':
      await ref.read(usageStatsProvider.notifier).openSettings();
      return null;
    case 'open_section':
      if (context.mounted) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => SectionScreen(initialId: a.value)));
      }
      return null;
    default:
      return null;
  }
}

Widget _actionChip(BuildContext context, WidgetRef ref, CoachAction a, {String? label, Color color = coachColor}) {
  return TapScale(
    onTap: () async {
      final msg = await applyCoachAction(context, ref, a);
      if (msg != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    },
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Text('✓ ${label ?? a.label}', style: context.text.labelLarge?.copyWith(color: color, fontWeight: FontWeight.w800)),
    ),
  );
}

// ---------------------------------------------------------------- phase 1: insights

/// "Noticed today": up to two observations from your own numbers.
class InsightsCard extends ConsumerStatefulWidget {
  const InsightsCard({super.key});

  @override
  ConsumerState<InsightsCard> createState() => _InsightsCardState();
}

class _InsightsCardState extends ConsumerState<InsightsCard> {
  String get _key => 'insDismissed_${dayKey(DateTime.now())}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(usageStatsProvider.notifier).refresh());
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final box = Hive.box('settings');
    final dismissed = List<String>.from(box.get(_key, defaultValue: const <String>[]) as List);
    final all = currentInsights(ref).where((i) => !dismissed.contains(i.id)).take(2).toList();
    if (all.isEmpty) return const SizedBox.shrink();

    String text(Insight i) {
      final args = {...i.args};
      if (args['p'] is String) args['p'] = l10n.get(args['p'] as String);
      return l10n.fmt(i.key, args);
    }

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 26, 16, AppSpace.page, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const AnimatedEmoji('👀', motion: EmojiMotion.wiggle, size: 20, active: true),
            const SizedBox(width: 6),
            Highlight(color: p.highlighter, child: Text(l10n.get('insTitle'), style: context.text.titleLarge?.copyWith(color: p.ink))),
          ]),
          const SizedBox(height: 8),
          for (var n = 0; n < all.length; n++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: StickyNote(
                color: n.isEven ? const Color(0xFFFFF1B8) : const Color(0xFFE5F3FF),
                angle: n.isEven ? -0.01 : 0.01,
                edge: n.isEven ? NoteEdge.torn : NoteEdge.spiral,
                curl: n.isOdd,
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(all[n].emoji, style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(text(all[n]), style: context.text.bodyLarge?.copyWith(color: const Color(0xFF2B2B2B), height: 1.4)),
                      if (all[n].action != null) ...[
                        const SizedBox(height: 6),
                        _actionChip(context, ref, all[n].action!, label: l10n.get(all[n].action!.label), color: CategoryColors.tasks),
                      ],
                    ]),
                  ),
                  IconButton(
                    tooltip: l10n.get('insDismiss'),
                    visualDensity: VisualDensity.compact,
                    icon: const Doodle(Icons.close_rounded, size: 18, color: Color(0xFF8A8478)),
                    onPressed: () => setState(() => box.put(_key, [...dismissed, all[n].id])),
                  ),
                ]),
              ).animate(delay: (100 * n).ms).fadeIn(duration: 300.ms).slideX(begin: 0.06),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- phase 4: daily message

/// Today's message from the coach, written on the phone (no AI): the most
/// useful thing for this time of day. Also scheduled once a day as a
/// notification for later.
class DailyNudgeCard extends ConsumerStatefulWidget {
  const DailyNudgeCard({super.key});

  @override
  ConsumerState<DailyNudgeCard> createState() => _DailyNudgeCardState();
}

class _DailyNudgeCardState extends ConsumerState<DailyNudgeCard> {
  static final _scheduledFor = <String>{}; // one notification per day per app run

  void _schedule(String day, DailyNudge n) {
    if (_scheduledFor.contains(day)) return;
    _scheduledFor.add(day);
    final at = n.when(DateTime.now());
    if (at != null) NotificationService.setAiNudge(at, n.title, n.body);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    ref.watch(dailyEntryProvider);
    ref.watch(relativesProvider);
    final day = dayKey(DateTime.now());
    final lang = ref.watch(localeProvider).languageCode;
    final data = currentCoachData(ref, l10n);
    // The card shows the time-of-day note (the insights have their own card);
    // the notification for later leads with the most useful insight.
    final nudge = offlineNudge(data, useInsights: false);
    final h = data.now.hour;
    final mood = h < 12 ? CoachMood.wave : (h < 18 ? CoachMood.happy : CoachMood.calm);
    WidgetsBinding.instance.addPostFrameCallback((_) => _schedule(day, offlineNudge(data)));

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 26, 14, AppSpace.page, 0),
      child: StickyNote(
        color: const Color(0xFFF4EBDD),
        angle: -0.01,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CoachAvatar(size: 44, mood: mood),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nudge.title, style: context.text.titleMedium?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(nudge.body, style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.4)),
              if (ref.watch(woopProvider).isReady) ...[
                const SizedBox(height: 6),
                Text(
                  ref.watch(woopProvider).ifThen(lang),
                  style: context.text.labelMedium?.copyWith(color: p.pen, fontWeight: FontWeight.w700, height: 1.35),
                ),
              ],
              if (nudge.action != null) ...[
                const SizedBox(height: 8),
                _actionChip(context, ref, nudge.action!),
              ],
            ]),
          ),
        ]),
      ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1),
    );
  }
}

// ---------------------------------------------------------------- phase 2: weekly review

/// The week's review, written on the phone from the week's own numbers.
class WeeklyReviewCard extends ConsumerWidget {
  final DateTime weekStart;
  const WeeklyReviewCard({super.key, required this.weekStart});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    ref.watch(dailyEntryProvider);
    final d = currentCoachData(ref, l10n);
    final logged = daysOf(Period.week, weekStart).where((day) => HistoryRepo.onDay(d.history, day) != null).length;
    final review = logged < 2 ? null : offlineReview(d, weekStart);

    Widget list(String emoji, List<String> items) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final t in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsets.only(top: 2), child: EmojiGlyph(emoji, size: 18)),
                  const SizedBox(width: 6),
                  Expanded(child: Text(t, style: context.text.bodyLarge?.copyWith(color: p.ink, height: 1.4))),
                ]),
              ),
          ],
        );

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 20, 18, AppSpace.page, 0),
      child: SketchBorder(
        color: coachColor,
        seed: 88,
        fill: p.card,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              CoachAvatar(
                  size: 40,
                  mood: review == null
                      ? CoachMood.wave
                      : moodForScore(PeriodSummary.of(daysOf(Period.week, weekStart), d.history, d.role, habits: d.habits).avgPercent)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(review?.title ?? l10n.get('aiReviewTitle'),
                    style: context.text.titleLarge?.copyWith(color: coachColor, fontWeight: FontWeight.w800)),
              ),
            ]),
            const SizedBox(height: 8),
            if (review == null) Text(l10n.get('ocWeekEmpty'), style: context.text.bodyMedium?.copyWith(color: p.muted)),
            if (review != null) ...[
              list('🌟', review.wins),
              const SizedBox(height: 4),
              list('🌱', review.focus),
              if (review.goals.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(l10n.get('aiGoals'), style: context.text.titleSmall?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                for (final g in review.goals)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(children: [
                      const EmojiGlyph('🎯', size: 18),
                      const SizedBox(width: 6),
                      Expanded(child: Text(g.text, style: context.text.bodyLarge?.copyWith(color: p.ink))),
                      _actionChip(context, ref, CoachAction('add_todo', l10n.get('aiAddGoal'), g.text)),
                    ]),
                  ),
              ],
              if (review.closing.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(review.closing,
                      style: context.text.titleMedium?.copyWith(color: CategoryColors.prayer, fontStyle: FontStyle.italic, height: 1.5)),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- phase 3: coach chat

/// The coach, as a small paper note taped to the page: same paper, tape,
/// handwriting and pencil outline as the rest of the journal.
class CoachButton extends ConsumerStatefulWidget {
  const CoachButton({super.key});

  @override
  ConsumerState<CoachButton> createState() => _CoachButtonState();
}

class _CoachButtonState extends ConsumerState<CoachButton> with SingleTickerProviderStateMixin {
  /// Entrance only. The old button chained a flutter_animate effect in
  /// build() that repeated forever (`repeat(reverse: true)`), repainting the
  /// whole curled note every frame and restarting on provider rebuilds —
  /// the floating glitch. One owned controller, played once, stays put.
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  late final Animation<double> _fadeIn = CurvedAnimation(
    parent: _entrance,
    curve: const Interval(0, 0.7, curve: Curves.easeOut),
  );
  late final Animation<Offset> _slideUp = Tween<Offset>(
    begin: const Offset(0, 0.35),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _entrance, curve: Curves.easeOutBack));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  /// Long-press opens quick actions (Roamies-style nudge surface):
  /// chat, log mode, +1 water, open salawat — one thumb, no menu dive.
  /// Surf the urge (Bowen & Marlatt): 90s countdown, no lecture.
  void _showUrgeTimer(BuildContext context) {
    final p = context.palette;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheet) => _UrgeTimerSheet(palette: p),
    );
  }

  Future<void> _quickActions(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    HapticFeedback.mediumImpact();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: p.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                l10n.get('coachTitle'),
                style: context.text.titleMedium?.copyWith(color: p.ink, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              _QuickAction(
                emoji: '💬',
                label: l10n.get('coachTitle'),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CoachScreen()));
                },
              ),
              _QuickAction(
                emoji: '✍️',
                label: l10n.get('logMode'),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const CoachScreen(initialLogMode: true),
                  ));
                },
              ),
              _QuickAction(
                emoji: '💧',
                label: '+1 ${l10n.get('water')}',
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  final e = ref.read(dailyEntryProvider);
                  ref.read(dailyEntryProvider.notifier).updateWaterIntake(e.waterIntake + 1 > 30 ? 30 : e.waterIntake + 1);
                  HapticFeedback.selectionClick();
                },
              ),
              _QuickAction(
                emoji: '🌊',
                label: l10n.get('urgeTitle'),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _showUrgeTimer(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FadeTransition(
      opacity: _fadeIn,
      child: SlideTransition(
        position: _slideUp,
        child: Semantics(
      button: true,
      label: '${l10n.get('coachTitle')} — اضغط مطولاً للخيارات السريعة',
      child: Tooltip(
        message: l10n.get('coachTitle'),
        child: ConstrainedBox(
          // Grandmother test: coach note is a ≥48dp tap target, with a word label.
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: TapScale(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CoachScreen())),
          onLongPress: () => _quickActions(context, ref),
          child: Transform.rotate(
            angle: -0.05,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: StickyNote(
                    color: const Color(0xFFF4EBDD),
                    angle: 0,
                    curl: true,
                    padding: const EdgeInsets.fromLTRB(10, 10, 16, 10),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      CoachAvatar(size: 38, mood: moodForToday(ref)),
                      const SizedBox(width: 6),
                      Text(l10n.get('coachTitle'),
                          style: context.text.titleLarge?.copyWith(color: const Color(0xFF2E3446), fontWeight: FontWeight.w700, height: 1.1)),
                    ]),
                  ),
                ),
                const PositionedDirectional(
                  top: -2,
                  start: 22,
                  child: WashiTape(color: Color(0xFF9FB096), width: 46, height: 14, angle: 0.06, pattern: 0),
                ),
              ],
            ),
          ),
          ),
        ),
      ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final String emoji;
  final String label;
  final VoidCallback onTap;
  const _QuickAction({required this.emoji, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListTile(
      leading: Text(emoji, style: const TextStyle(fontSize: 22)),
      title: Text(label, style: context.text.titleSmall?.copyWith(color: p.ink)),
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    );
  }
}

/// 90-second urge timer — breathing cue, then done. No guilt (Bowen & Marlatt).
class _UrgeTimerSheet extends StatefulWidget {
  final AppPalette palette;
  const _UrgeTimerSheet({required this.palette});

  @override
  State<_UrgeTimerSheet> createState() => _UrgeTimerSheetState();
}

class _UrgeTimerSheetState extends State<_UrgeTimerSheet> {
  int _left = 90;

  @override
  void initState() {
    super.initState();
    _tick();
  }

  Future<void> _tick() async {
    while (_left > 0 && mounted) {
      await Future<void>.delayed(const Duration(seconds: 1));
      if (!mounted) return;
      setState(() => _left--);
      if (_left == 0) HapticFeedback.mediumImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final ar = Localizations.localeOf(context).languageCode != 'en';
    final m = _left ~/ 60;
    final s = (_left % 60).toString().padLeft(2, '0');
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(ar ? 'مهلة الرغبة' : 'Ride the urge',
                style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              ar ? 'تنفّس ببطء — الموجة بتعدّي بعد كم ثانية' : 'Breathe slowly — the wave passes in a minute',
              textAlign: TextAlign.center,
              style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.4),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 140,
              height: 140,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: _left / 90,
                    strokeWidth: 8,
                    color: p.pen,
                    backgroundColor: p.border,
                  ),
                  Text(
                    '$m:$s',
                    style: context.text.displaySmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(backgroundColor: p.pen, foregroundColor: p.card),
                child: Text(ar ? 'تمام، عدّيت' : 'I’m okay now'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CoachScreen extends ConsumerStatefulWidget {
  /// Opens straight into "log what I did" (quick-action sheet).
  final bool initialLogMode;
  const CoachScreen({super.key, this.initialLogMode = false});

  @override
  ConsumerState<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends ConsumerState<CoachScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;
  String? _streaming; // the on-device coach's answer while it writes it
  LocalCoachNotifier? _local;
  bool _logMode = false; // "log what I did" instead of "ask"
  DayLog? _pendingLog; // understood, waiting for the user's OK

  /// Log mode: the model turns what the user did into a [DayLog]; the user
  /// confirms before it's written into today's page.
  Future<void> _logLocal(String text) async {
    final l10n = AppLocalizations.of(context);
    final doc = ref.read(aiDocProvider.notifier);
    setState(() {
      _sending = true;
      _pendingLog = null;
    });
    _toEnd();
    final log = await _local!.extractLog(text);
    if (!mounted) return;
    if (log == null || log.isEmpty) {
      doc.addChat({'role': 'assistant', 'local': true, 'content': l10n.get('logNothing'), 'mood': CoachMood.think.name});
    } else {
      doc.addChat({
        'role': 'assistant',
        'local': true,
        'content': '${l10n.get('logIntro')}\n${log.describe(l10n).map((x) => '• $x').join('\n')}',
        'mood': CoachMood.happy.name,
      });
      _pendingLog = log;
    }
    setState(() => _sending = false);
    _toEnd();
  }

  void _saveLog() {
    final log = _pendingLog;
    if (log == null) return;
    final l10n = AppLocalizations.of(context);
    ref.read(currentDateProvider.notifier).state = DateTime.now();
    log.applyTo(ref.read(dailyEntryProvider.notifier), ref.read(dailyEntryProvider), l10n,
        money: ref.read(expensesProvider.notifier), day: dayKey(DateTime.now()));
    ref.read(aiDocProvider.notifier).addChat({'role': 'assistant', 'local': true, 'content': l10n.get('logSaved'), 'mood': CoachMood.cheer.name});
    HapticFeedback.mediumImpact();
    setState(() => _pendingLog = null);
    _toEnd();
  }

  @override
  void initState() {
    super.initState();
    _logMode = widget.initialLogMode;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(usageStatsProvider.notifier).refresh());
    });
    if (localModelsSupported) {
      _local = ref.read(localCoachProvider.notifier);
      WidgetsBinding.instance.addPostFrameCallback((_) => _local?.open());
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    final local = _local;
    if (local != null) unawaited(local.release()); // free the model's memory
    super.dispose();
  }

  /// A typed question, answered by the model on the phone.
  Future<void> _sendLocal(String text) async {
    final l10n = AppLocalizations.of(context);
    final doc = ref.read(aiDocProvider.notifier);
    final local = _local!;
    setState(() {
      _sending = true;
      _streaming = '';
    });
    _toEnd();
    final recent = localChatHistory(ref.read(aiDocProvider).chat);
    final buf = StringBuffer();
    Timer? flush;
    try {
      await for (final piece in local.ask(system: localSystemPrompt(currentCoachData(ref, l10n)), chat: recent)) {
        buf.write(piece);
        flush ??= Timer(const Duration(milliseconds: 90), () {
          flush = null;
          if (mounted) setState(() => _streaming = buf.toString());
          _toEnd();
        });
      }
      final reply = cleanLocalReply(buf.toString());
      final picked = await local.pickAction(text, reply, l10n); // the model chooses a button
      doc.addChat({
        'role': 'assistant',
        'local': true,
        'content': reply.isEmpty ? l10n.get('ocUnknown') : reply,
        'mood': (soundsDown(text) ? CoachMood.care : CoachMood.happy).name,
        'actions': [for (final a in mergeActions(picked, localActionsFor(text, l10n))) a.toJson()],
      });
      HapticFeedback.selectionClick();
    } catch (e) {
      debugPrint('local coach: $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('lcFailed'))));
    } finally {
      flush?.cancel();
      if (mounted) {
        setState(() {
          _sending = false;
          _streaming = null;
        });
      }
      _toEnd();
    }
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients)
          _scroll.animateTo(_scroll.position.maxScrollExtent, duration: AppMotion.medium, curve: AppMotion.emphasized);
      });

  /// A ready question: answered on the phone, no AI.
  Future<void> _ask(String id) async {
    if (_sending) return;
    final l10n = AppLocalizations.of(context);
    final doc = ref.read(aiDocProvider.notifier);
    doc.addChat({'role': 'user', 'content': l10n.get('ocQ_$id')});
    setState(() => _sending = true); // a short "thinking" beat before it answers
    _toEnd();
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    final data = currentCoachData(ref, l10n);
    final r = answerPreset(id, data);
    doc.addChat({
      'role': 'assistant',
      'content': r.reply,
      'mood': moodForPreset(id, data, r).name,
      'actions': [for (final a in r.actions) a.toJson()],
    });
    HapticFeedback.selectionClick();
    setState(() => _sending = false);
    _toEnd();
  }

  /// A typed question: answered by the model on the phone or the smart coach.
  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    _input.clear();
    final doc = ref.read(aiDocProvider.notifier);
    // The model on the phone answers when there is one; the cloud coach otherwise.
    final stage = ref.read(localCoachProvider).stage;
    final onPhone = localModelsSupported && (stage == LocalStage.ready || stage == LocalStage.loading);
    doc.addChat({'role': 'user', 'content': text, if (onPhone) 'local': true});
    if (stage == LocalStage.ready && onPhone) return _logMode ? _logLocal(text) : _sendLocal(text);
    if (onPhone) {
      doc.addChat({'role': 'assistant', 'local': true, 'content': AppLocalizations.of(context).get('lcLoading'), 'mood': CoachMood.think.name});
      _toEnd();
      return;
    }
    if (!ref.read(aiReadyProvider)) {
      doc.addChat({'role': 'assistant', 'content': AppLocalizations.of(context).get('ocNeedAi'), 'mood': CoachMood.think.name});
      _toEnd();
      return;
    }
    setState(() => _sending = true);
    _toEnd();
    try {
      final history = [
        // what was said to the model on the phone never goes to the cloud coach
        for (final m in ref.read(aiDocProvider).chat)
          if (m['local'] != true) {'role': m['role'], 'content': m['content']},
      ];
      final city = ref.read(cityProvider);
      final data = await ref.read(aiClientProvider).call('chat', {
        'lang': ref.read(localeProvider).languageCode,
        'dialect': DialectProfile.fromCity(city).code,
        'context': currentCoachContext(ref),
        'messages': history.length > 6 ? history.sublist(history.length - 6) : history,
      });
      final r = CoachReply.fromJson(data);
      doc.addChat({
        'role': 'assistant',
        'content': r.reply,
        'mood': CoachMood.happy.name,
        'actions': [for (final a in r.actions) a.toJson()]
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(aiErrorText(AppLocalizations.of(context), e))));
    } finally {
      if (mounted) setState(() => _sending = false);
      _toEnd();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final chat = ref.watch(aiDocProvider).chat;
    final lastCoach = chat.lastIndexWhere((m) => m['role'] == 'assistant');
    CoachMood moodOf(Map m) => CoachMood.values.asNameMap()[m['mood']] ?? CoachMood.calm;
    final headMood = _sending ? CoachMood.think : (lastCoach < 0 ? CoachMood.wave : moodOf(chat[lastCoach]));
    final smart = ref.watch(aiReadyProvider);
    final local = ref.watch(localCoachProvider);
    final onPhone = localModelsSupported && (local.stage == LocalStage.ready || local.stage == LocalStage.loading);
    final logMode = onPhone && _logMode;
    Widget presetChip(String id) => TapScale(
          onTap: () => _ask(id),
          child: SketchBorder(
            color: coachColor,
            seed: id.hashCode & 0xff,
            fill: p.card,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(l10n.get('ocQ_$id'), style: context.text.bodyLarge?.copyWith(color: p.ink)),
          ),
        );

    return Scaffold(
      backgroundColor: p.paper,
      appBar: AppBar(
        backgroundColor: p.paper,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          CoachAvatar(size: 36, mood: headMood, react: true),
          const SizedBox(width: 6),
          Text(l10n.get('coachTitle'), style: context.text.titleLarge),
        ]),
        actions: [
          if (localModelsSupported)
            IconButton(
              tooltip: l10n.get('lcManage'),
              icon: const Doodle(Icons.tune),
              onPressed: () => showLocalModels(context),
            ),
          if (chat.isNotEmpty)
            IconButton(
              tooltip: l10n.get('coachClear'),
              icon: const Doodle(Icons.delete_sweep_outlined),
              onPressed: () => ref.read(aiDocProvider.notifier).clearChat(),
            ),
        ],
      ),
      body: Column(
        children: [
          if (localModelsSupported && local.stage != LocalStage.ready && local.stage != LocalStage.idle) const LocalModelCard(),
          Expanded(
            child: chat.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const Center(child: CoachAvatar(size: 120, mood: CoachMood.wave, react: true)),
                      const SizedBox(height: 10),
                      Text(l10n.get('coachHello'),
                          textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.5)),
                      const SizedBox(height: 16),
                      for (final id in coachPresets) Padding(padding: const EdgeInsets.only(bottom: 8), child: presetChip(id)),
                      const SizedBox(height: 8),
                      if (onPhone)
                        Text(l10n.get('lcPrivacy'), textAlign: TextAlign.center, style: context.text.labelSmall?.copyWith(color: p.muted)),
                      if (smart && !onPhone)
                        Text(l10n.get('coachPrivacy'),
                            textAlign: TextAlign.center, style: context.text.labelSmall?.copyWith(color: p.muted)),
                    ],
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    itemCount: chat.length + (_sending ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (i == chat.length && (_streaming ?? '').isNotEmpty) {
                        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Padding(
                            padding: EdgeInsetsDirectional.only(end: 6, top: 2),
                            child: CoachAvatar(size: 40, mood: CoachMood.think),
                          ),
                          Expanded(
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                              decoration: BoxDecoration(
                                color: p.card,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: p.border),
                              ),
                              child: Text('${_streaming!}▍', style: context.text.bodyLarge?.copyWith(color: p.ink, height: 1.45)),
                            ),
                          ),
                        ]);
                      }
                      if (i == chat.length) {
                        return Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text('✨ ${l10n.get('aiThinking')}', style: context.text.bodyMedium?.copyWith(color: p.muted)),
                          ).animate(onPlay: (c) => c.repeat(reverse: true)).fade(begin: 0.4, end: 1, duration: 700.ms),
                        );
                      }
                      final m = chat[i];
                      final mine = m['role'] == 'user';
                      final actions = [
                        for (final a in (m['actions'] as List? ?? const [])) CoachAction.fromJson(Map<String, dynamic>.from(a as Map)),
                      ];
                      final bubble = Align(
                        alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                            decoration: BoxDecoration(
                              color: mine ? coachColor.withValues(alpha: 0.14) : p.card,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: mine ? coachColor.withValues(alpha: 0.4) : p.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SelectableText('${m['content']}', style: context.text.bodyLarge?.copyWith(color: p.ink, height: 1.45)),
                                if (actions.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Wrap(spacing: 6, runSpacing: 6, children: [for (final a in actions) _actionChip(context, ref, a)]),
                                ],
                              ],
                            ),
                          ),
                        ).animate().fadeIn(duration: 250.ms).slideY(begin: 0.1),
                      );
                      if (mine) return bubble;
                      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6, top: 2),
                          child: CoachAvatar(size: i == lastCoach ? 40 : 30, mood: i == lastCoach ? moodOf(m) : CoachMood.calm),
                        ),
                        Expanded(child: bubble),
                      ]);
                    },
                  ),
          ),
          if (chat.isNotEmpty)
            SizedBox(
              height: 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                itemCount: coachPresets.length,
                separatorBuilder: (_, i) => const SizedBox(width: 8),
                itemBuilder: (_, i) => presetChip(coachPresets[i]),
              ),
            ),
          if (_pendingLog != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              child: Row(children: [
                Expanded(
                  child: TapScale(
                    onTap: _saveLog,
                    child: SketchBorder(
                      color: CategoryColors.prayer,
                      seed: 77,
                      fill: CategoryColors.prayer.withValues(alpha: 0.12),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(l10n.get('logConfirm'),
                          textAlign: TextAlign.center,
                          style: context.text.titleSmall?.copyWith(color: CategoryColors.prayer, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(onPressed: () => setState(() => _pendingLog = null), child: Text(l10n.get('cancel'))),
              ]),
            ),
          if (onPhone)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: Row(children: [
                for (final log in [false, true])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text(l10n.get(log ? 'logMode' : 'askMode')),
                      selected: _logMode == log,
                      selectedColor: coachColor.withValues(alpha: 0.18),
                      onSelected: (_) => setState(() => _logMode = log),
                    ),
                  ),
              ]),
            ),
          if (!smart && !onPhone) SafeArea(top: false, child: const SizedBox(height: 8)),
          if (smart || onPhone)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 600,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: l10n.get(logMode ? 'logHint' : 'coachHint'),
                        counterText: '',
                        filled: true,
                        fillColor: p.card,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: coachColor),
                    tooltip: l10n.get('cheerSend'),
                    onPressed: _sending ? null : _send,
                    icon: const Doodle(Icons.send_rounded, color: Colors.white),
                  ),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- settings

/// Turn the coach on/off and see what it reads. Shown only to allowed accounts.
class AiSettingsCard extends ConsumerWidget {
  const AiSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(aiAccessProvider)) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final on = ref.watch(aiEnabledProvider);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 20, 0, AppSpace.page, 26),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: coachColor.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: coachColor.withValues(alpha: 0.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const CoachAvatar(size: 48),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(l10n.get('coachTitle'),
                      style: context.text.titleLarge?.copyWith(color: coachColor, fontWeight: FontWeight.w800))),
              Switch(
                value: on,
                activeThumbColor: coachColor,
                onChanged: (v) {
                  HapticFeedback.selectionClick();
                  setAiEnabled(ref, v);
                },
              ),
            ]),
            const SizedBox(height: 6),
            Text(l10n.get('coachSettingsSub'), style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.45)),
            const SizedBox(height: 8),
            Text('🔒 ${l10n.get('coachPrivacy')}', style: context.text.labelMedium?.copyWith(color: p.muted, height: 1.4)),
          ],
        ),
      ),
    );
  }
}
