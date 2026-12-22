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
import '../../logic/insights.dart';
import '../../logic/offline_coach.dart';
import '../../logic/period_summary.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/preferences_provider.dart';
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
  ref.watch(dailyEntryProvider);
  return findInsights(
    history: HistoryRepo.forRole(role),
    now: DateTime.now(),
    heart: ref.watch(heartProvider),
    relatives: ref.watch(relativesProvider),
    waterRemindersOn: prefs.water,
    prayerRemindersOn: prefs.prayers,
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
  );
}

/// Everything the offline coach reads, right now.
CoachData currentCoachData(WidgetRef ref, AppLocalizations l10n) {
  final role = ref.read(userRoleProvider);
  return CoachData(
    history: HistoryRepo.forRole(role),
    role: role,
    now: DateTime.now(),
    l10n: l10n,
    habits: role == UserRole.child ? null : ref.read(habitsProvider),
    heart: ref.read(heartProvider),
    relatives: ref.read(relativesProvider),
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
class CoachButton extends ConsumerWidget {
  const CoachButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: l10n.get('coachTitle'),
      child: TapScale(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CoachScreen())),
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
                  padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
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
    )
        .animate()
        .fadeIn(delay: 500.ms, duration: 300.ms)
        .slideY(begin: 0.4, curve: Curves.easeOutBack)
        .then(delay: 1.seconds)
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .moveY(begin: 0, end: -3, duration: 1600.ms, curve: Curves.easeInOut);
  }
}

class CoachScreen extends ConsumerStatefulWidget {
  const CoachScreen({super.key});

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
    if (ref.read(localCoachProvider).stage != LocalStage.ready) {
      doc.addChat({'role': 'assistant', 'content': l10n.get('lcNotReady'), 'mood': CoachMood.think.name});
      _toEnd();
      return;
    }
    setState(() {
      _sending = true;
      _pendingLog = null;
    });
    _toEnd();
    final log = await _local!.extractLog(text);
    if (!mounted) return;
    if (log == null || log.isEmpty) {
      doc.addChat({'role': 'assistant', 'content': l10n.get('logNothing'), 'mood': CoachMood.think.name});
    } else {
      doc.addChat({
        'role': 'assistant',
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
    ref.read(aiDocProvider.notifier).addChat({'role': 'assistant', 'content': l10n.get('logSaved'), 'mood': CoachMood.cheer.name});
    HapticFeedback.mediumImpact();
    setState(() => _pendingLog = null);
    _toEnd();
  }

  @override
  void initState() {
    super.initState();
    if (kLocalCoach) {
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
    if (ref.read(localCoachProvider).stage != LocalStage.ready) {
      doc.addChat({'role': 'assistant', 'content': l10n.get('lcNotReady'), 'mood': CoachMood.think.name});
      _toEnd();
      return;
    }
    setState(() {
      _sending = true;
      _streaming = '';
    });
    _toEnd();
    final chat = ref.read(aiDocProvider).chat;
    final recent = [
      for (final m in chat.length > 5 ? chat.sublist(chat.length - 5) : chat) {'role': m['role'], 'content': m['content']},
    ];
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

  /// A typed question: only the smart coach (AI) answers these.
  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    _input.clear();
    final doc = ref.read(aiDocProvider.notifier);
    doc.addChat({'role': 'user', 'content': text});
    if (kLocalCoach) return _logMode ? _logLocal(text) : _sendLocal(text);
    if (!ref.read(aiReadyProvider)) {
      doc.addChat({'role': 'assistant', 'content': AppLocalizations.of(context).get('ocNeedAi'), 'mood': CoachMood.think.name});
      _toEnd();
      return;
    }
    setState(() => _sending = true);
    _toEnd();
    try {
      final history = [
        for (final m in ref.read(aiDocProvider).chat) {'role': m['role'], 'content': m['content']},
      ];
      final data = await ref.read(aiClientProvider).call('chat', {
        'lang': ref.read(localeProvider).languageCode,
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
          if (kLocalCoach && local.stage == LocalStage.ready)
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
          if (kLocalCoach && local.stage != LocalStage.ready && local.stage != LocalStage.idle) LocalModelCard(state: local),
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
                      if (kLocalCoach)
                        Text(l10n.get('lcPrivacy'), textAlign: TextAlign.center, style: context.text.labelSmall?.copyWith(color: p.muted)),
                      if (smart && !kLocalCoach)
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
          if (kLocalCoach && _pendingLog != null)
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
          if (kLocalCoach)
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
          if (!smart && !kLocalCoach) SafeArea(top: false, child: const SizedBox(height: 8)),
          if (smart || kLocalCoach)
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
                        hintText: l10n.get(kLocalCoach && _logMode ? 'logHint' : 'coachHint'),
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


/// Download / loading card for the on-device coach (local build only).
class LocalModelCard extends ConsumerWidget {
  final LocalCoachState state;
  const LocalModelCard({super.key, required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final n = ref.read(localCoachProvider.notifier);
    final pct = state.fraction == null ? null : (state.fraction! * 100).round();
    final model = n.model;
    Widget button(String label, VoidCallback onTap) => TapScale(
          onTap: onTap,
          child: SketchBorder(
            color: coachColor,
            seed: 41,
            fill: coachColor.withValues(alpha: 0.1),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Text(label, style: context.text.labelLarge?.copyWith(color: coachColor, fontWeight: FontWeight.w800)),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      child: StickyNote(
        color: const Color(0xFFF4EBDD),
        angle: -0.008,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.fmt('lcTitle', {'m': model.name}),
              style: context.text.titleMedium?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          switch (state.stage) {
            LocalStage.downloading => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(pct == null ? l10n.get('lcDownloading') : l10n.fmt('lcDownloadingPct', {'p': pct}),
                    style: context.text.bodyMedium?.copyWith(color: p.ink)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: state.fraction, minHeight: 8, color: coachColor, backgroundColor: coachColor.withValues(alpha: 0.15)),
                ),
                const SizedBox(height: 8),
                Align(alignment: AlignmentDirectional.centerStart, child: button(l10n.get('cancel'), n.cancelDownload)),
              ]),
            LocalStage.loading => Row(children: [
                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: coachColor)),
                const SizedBox(width: 10),
                Expanded(child: Text(l10n.get('lcLoading'), style: context.text.bodyMedium?.copyWith(color: p.ink))),
              ]),
            LocalStage.error => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(l10n.get('lcError'), style: context.text.bodyMedium?.copyWith(color: p.margin)),
                const SizedBox(height: 8),
                Align(alignment: AlignmentDirectional.centerStart, child: button(l10n.get('lcRetry'), n.download)),
              ]),
            _ => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(l10n.fmt('lcPitch', {'gb': model.gb}), style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.4)),
                const SizedBox(height: 8),
                Text(l10n.get('lcModel'), style: context.text.labelLarge?.copyWith(color: p.muted)),
                const SizedBox(height: 4),
                for (final m in allLocalModels())
                  InkWell(
                    onTap: () => n.choose(m.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Doodle(m.id == model.id ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 20, color: coachColor),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(m.custom ? '${m.name}\n${l10n.get('lcCustom')}' : '${m.name} · ${m.gb} GB\n${l10n.get(m.noteKey)}',
                              style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.35)),
                        ),
                      ]),
                    ),
                  ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  button(model.gb > 0 ? l10n.fmt('lcDownload', {'gb': model.gb}) : l10n.get('lcDownloadAny'), n.download),
                  button(l10n.get('lcManage'), () => showLocalModels(context)),
                ]),
              ]),
          },
        ]),
      ),
    );
  }
}


/// The offline coach's models: pick one, delete a model's file, or add any
/// GGUF model from a Hugging Face link.
Future<void> showLocalModels(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.palette.paper,
      builder: (_) => const _LocalModelsSheet(),
    );

class _LocalModelsSheet extends ConsumerStatefulWidget {
  const _LocalModelsSheet();

  @override
  ConsumerState<_LocalModelsSheet> createState() => _LocalModelsSheetState();
}

class _LocalModelsSheetState extends ConsumerState<_LocalModelsSheet> {
  final _link = TextEditingController();
  String? _error;
  int _rev = 0; // refreshes the "on the phone" checks

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<bool> _confirm(String text, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(text),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(AppLocalizations.of(c).get('cancel'))),
            TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
          ],
        ),
      ) ==
      true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final n = ref.read(localCoachProvider.notifier);
    ref.watch(localCoachProvider);
    final current = n.model;
    String size(int bytes) => (bytes / 1e9).toStringAsFixed(1);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(l10n.get('lcManage'), style: context.text.titleLarge?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          for (final m in allLocalModels())
            FutureBuilder<int?>(
              key: ValueKey('${m.id}$_rev'),
              future: n.downloadedBytes(m),
              builder: (context, snap) {
                final onPhone = snap.data != null;
                final status = !snap.hasData && snap.connectionState != ConnectionState.done
                    ? '…'
                    : onPhone
                        ? l10n.fmt('lcOnPhone', {'gb': size(snap.data!)})
                        : l10n.get('lcNotOnPhone');
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SketchBorder(
                    color: m.id == current.id ? coachColor : p.border,
                    seed: m.id.hashCode & 0xff,
                    fill: p.card,
                    padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                    child: Row(children: [
                      InkWell(
                        onTap: () async {
                          await n.choose(m.id);
                          if (mounted) setState(() => _rev++);
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Doodle(m.id == current.id ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 22, color: coachColor),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(m.name, style: context.text.titleSmall?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
                          Text(m.custom ? l10n.get('lcCustom') : '${m.gb} GB · ${l10n.get(m.noteKey)}',
                              style: context.text.bodySmall?.copyWith(color: p.muted)),
                          Text(status, style: context.text.labelMedium?.copyWith(color: onPhone ? CategoryColors.prayer : p.muted)),
                        ]),
                      ),
                      if (onPhone)
                        IconButton(
                          tooltip: l10n.get('lcRemove'),
                          icon: Doodle(Icons.delete_outline, color: p.margin),
                          onPressed: () async {
                            if (!await _confirm(l10n.fmt('lcRemoveOne', {'m': m.name}), l10n.get('lcRemove'))) return;
                            await n.remove(m);
                            if (mounted) setState(() => _rev++);
                          },
                        ),
                      if (m.custom)
                        IconButton(
                          tooltip: l10n.get('lcForget'),
                          icon: Doodle(Icons.close, color: p.muted),
                          onPressed: () async {
                            if (!await _confirm(l10n.fmt('lcForgetAsk', {'m': m.name}), l10n.get('lcForget'))) return;
                            await n.forget(m);
                            if (mounted) setState(() => _rev++);
                          },
                        ),
                    ]),
                  ),
                );
              },
            ),
          const SizedBox(height: 8),
          Text(l10n.get('lcAddTitle'), style: context.text.titleSmall?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(l10n.get('lcAddHint'), style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.35)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _link,
                keyboardType: TextInputType.url,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  hintText: 'https://huggingface.co/…/model.Q4_K_M.gguf',
                  errorText: _error,
                  isDense: true,
                  filled: true,
                  fillColor: p.card,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            TapScale(
              onTap: () async {
                final m = await n.addCustom(_link.text);
                if (!mounted) return;
                if (m == null) {
                  setState(() => _error = l10n.get('lcBadLink'));
                  return;
                }
                _link.clear();
                await n.choose(m.id);
                if (mounted) setState(() {
                  _error = null;
                  _rev++;
                });
              },
              child: SketchBorder(
                color: coachColor,
                seed: 52,
                fill: coachColor.withValues(alpha: 0.1),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Text(l10n.get('lcAdd'), style: context.text.labelLarge?.copyWith(color: coachColor, fontWeight: FontWeight.w800)),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          Text(l10n.get('lcAddWarn'), style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.35)),
        ]),
      ),
    );
  }
}
