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
import '../../logic/insights.dart';
import '../../logic/period_summary.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/preferences_provider.dart';
import '../../screens/section_screen.dart';
import '../../services/ai_coach.dart';
import '../../services/notification_service.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/animated_emoji.dart';
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';

const coachColor = Color(0xFF7C5CFF);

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
      child: Text('✓ ${label ?? a.label}',
          style: context.text.labelLarge?.copyWith(color: color, fontWeight: FontWeight.w800)),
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
                    icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF8A8478)),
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

/// Today's message from the coach: fetched once a day, shown here and
/// scheduled as a notification at the time the coach picks.
class DailyNudgeCard extends ConsumerStatefulWidget {
  const DailyNudgeCard({super.key});

  @override
  ConsumerState<DailyNudgeCard> createState() => _DailyNudgeCardState();
}

class _DailyNudgeCardState extends ConsumerState<DailyNudgeCard> {
  static final _askedFor = <String>{}; // one try per day per app run
  bool _loading = false;

  Future<void> _fetch(String day) async {
    if (_askedFor.contains(day)) return;
    _askedFor.add(day);
    setState(() => _loading = true);
    try {
      final now = DateTime.now();
      final data = await ref.read(aiClientProvider).call('daily_nudge', {
        'lang': ref.read(localeProvider).languageCode,
        'now': '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
        'context': currentCoachContext(ref),
      });
      final n = DailyNudge.fromJson(data);
      ref.read(aiDocProvider.notifier).saveNudge(day, n);
      final at = n.when(DateTime.now());
      if (at != null) await NotificationService.setAiNudge(at, n.title, n.body);
    } catch (e) {
      debugPrint('daily nudge: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = ref.watch(aiReadyProvider);
    if (!ready) return const SizedBox.shrink();
    final p = context.palette;
    final day = dayKey(DateTime.now());
    final nudge = ref.watch(aiDocProvider).nudgeOn(day);
    if (nudge == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fetch(day);
      });
      if (!_loading) return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 26, 14, AppSpace.page, 0),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [coachColor.withValues(alpha: 0.14), p.card]),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: coachColor.withValues(alpha: 0.4)),
        ),
        child: nudge == null
            ? Row(children: [
                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: coachColor)),
                const SizedBox(width: 10),
                Text(AppLocalizations.of(context).get('aiThinking'), style: context.text.bodyMedium?.copyWith(color: p.muted)),
              ])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const AnimatedEmoji('✨', motion: EmojiMotion.pulse, size: 24, active: true),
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

/// "Write my week's review" button + the saved review for the open week.
class WeeklyReviewCard extends ConsumerStatefulWidget {
  final DateTime weekStart;
  const WeeklyReviewCard({super.key, required this.weekStart});

  @override
  ConsumerState<WeeklyReviewCard> createState() => _WeeklyReviewCardState();
}

class _WeeklyReviewCardState extends ConsumerState<WeeklyReviewCard> {
  bool _loading = false;
  String? _error;

  Future<void> _write() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ref.read(aiClientProvider).call('weekly_review', {
        'lang': ref.read(localeProvider).languageCode,
        'context': currentCoachContext(ref),
      });
      ref.read(aiDocProvider.notifier).saveReview(widget.weekStart, WeeklyReview.fromJson(data));
      if (mounted) Celebration.burst(context, count: 40, colors: const [coachColor, CategoryColors.gold, Colors.white]);
    } catch (e) {
      if (mounted) setState(() => _error = aiErrorText(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(aiReadyProvider)) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final review = ref.watch(aiDocProvider).reviewFor(widget.weekStart);
    final isCurrent = DateUtils.isSameDay(weekStart(DateTime.now()), widget.weekStart);

    Widget list(String emoji, List<String> items) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final t in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('$emoji $t', style: context.text.bodyLarge?.copyWith(color: p.ink, height: 1.4)),
              ),
          ],
        );

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 20, 18, AppSpace.page, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: coachColor.withValues(alpha: 0.35)),
          boxShadow: [BoxShadow(color: p.shadow, blurRadius: 8, offset: const Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const AnimatedEmoji('✨', motion: EmojiMotion.pulse, size: 22, active: true),
              const SizedBox(width: 6),
              Expanded(
                child: Text(review?.title ?? l10n.get('aiReviewTitle'),
                    style: context.text.titleLarge?.copyWith(color: coachColor, fontWeight: FontWeight.w800)),
              ),
            ]),
            const SizedBox(height: 8),
            if (review == null && !_loading)
              Text(l10n.get(isCurrent ? 'aiReviewPitch' : 'aiReviewPitchPast'),
                  style: context.text.bodyMedium?.copyWith(color: p.muted)),
            if (review != null) ...[
              list('🌟', review.wins),
              const SizedBox(height: 4),
              list('🌱', review.focus),
              const SizedBox(height: 8),
              Text(l10n.get('aiGoals'), style: context.text.titleSmall?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              for (final g in review.goals)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(children: [
                    Expanded(child: Text('🎯 ${g.text}', style: context.text.bodyLarge?.copyWith(color: p.ink))),
                    _actionChip(context, ref, CoachAction('add_todo', l10n.get('aiAddGoal'), g.text)),
                  ]),
                ),
              if (review.closing.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(review.closing,
                      style: context.text.titleMedium?.copyWith(color: CategoryColors.prayer, fontStyle: FontStyle.italic, height: 1.5)),
                ),
            ],
            if (_error != null)
              Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: TextStyle(color: p.margin))),
            const SizedBox(height: 10),
            if (isCurrent || review == null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TapScale(
                  onTap: _loading ? null : _write,
                  child: SketchBorder(
                    color: coachColor,
                    seed: 88,
                    fill: coachColor.withValues(alpha: 0.08),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    child: _loading
                        ? Row(mainAxisSize: MainAxisSize.min, children: [
                            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: coachColor)),
                            const SizedBox(width: 8),
                            Text(l10n.get('aiThinking'), style: context.text.labelLarge?.copyWith(color: coachColor)),
                          ])
                        : Text(review == null ? '✍️ ${l10n.get('aiWriteReview')}' : '🔄 ${l10n.get('aiRewriteReview')}',
                            style: context.text.labelLarge?.copyWith(color: coachColor, fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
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
    if (!ref.watch(aiReadyProvider)) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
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
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.fromLTRB(12, 12, 14, 10),
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: BorderRadius.circular(3),
                  boxShadow: [BoxShadow(color: p.shadow, blurRadius: 8, offset: const Offset(2, 4))],
                ),
                child: SketchBorder(
                  color: coachColor.withValues(alpha: 0.55),
                  width: 1.4,
                  seed: 17,
                  padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const AnimatedEmoji('✨', motion: EmojiMotion.pulse, size: 20, active: true),
                    const SizedBox(width: 6),
                    Text(l10n.get('coachTitle'),
                        style: context.text.titleLarge?.copyWith(color: p.ink, fontWeight: FontWeight.w700, height: 1.1)),
                  ]),
                ),
              ),
              PositionedDirectional(
                top: -2,
                start: 18,
                child: WashiTape(color: coachColor.withValues(alpha: 0.45), width: 46, height: 14, angle: 0.06, pattern: 1),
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

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: AppMotion.medium, curve: AppMotion.emphasized);
      });

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _sending) return;
    _input.clear();
    final doc = ref.read(aiDocProvider.notifier);
    doc.addChat({'role': 'user', 'content': text});
    setState(() => _sending = true);
    _toEnd();
    try {
      final history = [
        for (final m in ref.read(aiDocProvider).chat) {'role': m['role'], 'content': m['content']},
      ];
      final data = await ref.read(aiClientProvider).call('chat', {
        'lang': ref.read(localeProvider).languageCode,
        'context': currentCoachContext(ref),
        'messages': history.length > 12 ? history.sublist(history.length - 12) : history,
      });
      final r = CoachReply.fromJson(data);
      doc.addChat({'role': 'assistant', 'content': r.reply, 'actions': [for (final a in r.actions) a.toJson()]});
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
    final starters = [l10n.get('coachQ1'), l10n.get('coachQ2'), l10n.get('coachQ3')];

    return Scaffold(
      backgroundColor: p.paper,
      appBar: AppBar(
        backgroundColor: p.paper,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          const AnimatedEmoji('✨', motion: EmojiMotion.pulse, size: 22, active: true),
          const SizedBox(width: 6),
          Text(l10n.get('coachTitle'), style: context.text.titleLarge),
        ]),
        actions: [
          if (chat.isNotEmpty)
            IconButton(
              tooltip: l10n.get('coachClear'),
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () => ref.read(aiDocProvider.notifier).clearChat(),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: chat.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const Center(child: AnimatedEmoji('🤝', motion: EmojiMotion.bounce, size: 56, active: true)),
                      const SizedBox(height: 10),
                      Text(l10n.get('coachHello'), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.5)),
                      const SizedBox(height: 16),
                      for (final s in starters)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: TapScale(
                            onTap: () => _send(s),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: p.card,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: coachColor.withValues(alpha: 0.4)),
                              ),
                              child: Text('💬 $s', style: context.text.bodyLarge?.copyWith(color: p.ink)),
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Text(l10n.get('coachPrivacy'), textAlign: TextAlign.center, style: context.text.labelSmall?.copyWith(color: p.muted)),
                    ],
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    itemCount: chat.length + (_sending ? 1 : 0),
                    itemBuilder: (context, i) {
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
                      return Align(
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
                    },
                  ),
          ),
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
                      hintText: l10n.get('coachHint'),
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
                  icon: const Icon(Icons.send_rounded, color: Colors.white),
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
              const AnimatedEmoji('✨', motion: EmojiMotion.pulse, size: 28, active: true),
              const SizedBox(width: 10),
              Expanded(child: Text(l10n.get('coachTitle'), style: context.text.titleLarge?.copyWith(color: coachColor, fontWeight: FontWeight.w800))),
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
