import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/fitness.dart';
import '../../data/docs/heart.dart';
import '../../data/docs/relatives.dart';
import '../../data/docs/synced_doc.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/day_score.dart';
import '../../logic/insights.dart';
import '../../logic/offline_coach.dart';
import '../../logic/period_summary.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/preferences_provider.dart';
import '../../screens/section_screen.dart';
import '../../services/ai_coach.dart';
import '../../services/notification_service.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/base.dart';
import '../illustrations/figures.dart';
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
                      if (smart)
                        Text(l10n.get('coachPrivacy'),
                            textAlign: TextAlign.center, style: context.text.labelSmall?.copyWith(color: p.muted)),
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
          if (!smart) SafeArea(top: false, child: const SizedBox(height: 8)),
          if (smart)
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
