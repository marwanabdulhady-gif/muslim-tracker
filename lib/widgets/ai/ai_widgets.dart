import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/docs/fitness.dart';
import '../../data/docs/heart.dart';
import '../../data/docs/library.dart';
import '../../data/docs/plans.dart';
import '../../data/docs/relatives.dart';
import '../../data/docs/synced_doc.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/coach_agent.dart';
import '../../logic/coach_tools.dart';
import '../../logic/coach_tone.dart';
import '../../logic/day_score.dart';
import '../../logic/day_log.dart';
import '../../data/docs/expenses.dart';
import '../../logic/ambience.dart';
import '../../logic/season_life.dart';
import '../../logic/day_light.dart';
import '../../logic/dialect_profile.dart';
import '../../logic/insights.dart';
import '../../logic/offline_coach.dart';
import '../../logic/period_summary.dart';
import '../../logic/prayer_schedule.dart';
import '../../models/user_role.dart';
import '../../logic/companion.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/theme_mode_provider.dart';
import '../../providers/voice_provider.dart';
import '../../screens/plan_screens.dart';
import '../../screens/section_screen.dart';
import '../../screens/coach_look_screen.dart';
import '../../services/ai_coach.dart';
import '../../services/coach_api.dart';
import '../../services/local_coach.dart';
import '../../services/voice/voice_device.dart' show VoiceStart;
import '../../services/notification_service.dart';
import '../../services/paper_sounds.dart';
import '../../services/voice/speech_model.dart';
import '../../services/web_search.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../family/relatives_widgets.dart' show syncSilatFromRelatives;
import '../sky/page_air.dart';
import '../sky/page_scene.dart';
import '../illustrations/base.dart';
import '../illustrations/coach_pose.dart';
import '../illustrations/figures.dart';
import '../journal/page_header.dart';
import '../journal/paper.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';
import '../ui/paper_button.dart';
import '../ui/paper_motion.dart';
import '../ui/motion.dart';
import '../journal/doodle_icons.dart';
import '../voice/speech_widgets.dart';
import '../../logic/kid_age.dart';
import '../family/grown_door.dart';
import 'coach_api_widgets.dart';
import 'local_model_widgets.dart';
import '../journal/ink_text.dart';

/// The coach's ink: a muted sage, like the washi tape on its note.
const coachColor = Color(0xFF5E7D6A);

/// The colour behind the coach: the sky at this hour, while the paper follows
/// the day.
final coachSkyProvider = Provider<Color?>((ref) {
  if (ref.watch(paperLookProvider) != PaperLook.day) return null;
  final light = ref.watch(dayLightProvider);
  return Color.lerp(Color.lerp(light.skyTop, light.skyLow, 0.6), Colors.white, 0.35 * (1 - light.stars) + 0.1);
});

/// The coach for this profile: a girl in a hijab for the woman's profile,
/// a bearded man for the man's (faceless, like the journal's figures).
/// It shows how it feels with its body ([mood]); with [react] it answers each
/// tap with something else.
class CoachAvatar extends ConsumerStatefulWidget {
  final double size;
  final CoachMood mood;
  final bool react;
  const CoachAvatar({super.key, this.size = 40, this.mood = CoachMood.calm, this.react = false});

  @override
  ConsumerState<CoachAvatar> createState() => _CoachAvatarState();
}

class _CoachAvatarState extends ConsumerState<CoachAvatar> {
  static const _reactions = [
    CoachMood.hug, CoachMood.flower, CoachMood.clap, CoachMood.laugh, CoachMood.dates, CoachMood.jump, //
    CoachMood.highFive, CoachMood.cat, CoachMood.gift, CoachMood.strong, CoachMood.pour, CoachMood.thumb, CoachMood.sweep, CoachMood.money, CoachMood.come, CoachMood.shrug,
  ];
  CoachMood? _reaction;
  int _taps = 0;

  void _poke() {
    HapticFeedback.lightImpact();
    final tap = ++_taps;
    final can = [for (final m in _reactions) if (m != CoachMood.dates || !ref.read(ambienceProvider).fasting) m];
    setState(() => _reaction = can[(tap - 1) % can.length]);
    Future.delayed(coachLoop * 0.9, () {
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
    final avatar = AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (child, a) =>
          ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(a), child: FadeTransition(opacity: a, child: child)),
      child: Illustration(
        key: ValueKey(mood),
        painter: coachPainter(style,
            mood: mood, sky: ref.watch(coachSkyProvider), look: ref.watch(coachLookProvider), close: widget.size < 60),
        color: coachColor,
        size: widget.size,
        period: coachLoop,
        smooth: true,
        still: coachStill,
      ),
    );
    if (!widget.react) return avatar;
    return GestureDetector(onTap: _poke, child: avatar);
  }
}

/// How the coach feels about a week's average.
CoachMood moodForScore(int percent) => percent >= 60 ? CoachMood.cheer : (percent >= 40 ? CoachMood.happy : CoachMood.care);

/// How the coach feels answering a ready question.
CoachMood moodForPreset(String id, CoachData d, CoachReply r) => switch (id) {
      'week' => d.last7.loggedDays < 2 ? CoachMood.wave : moodForScore(d.last7.avgPercent),
      'busy' || 'down' => CoachMood.care,
      'fajr' => CoachMood.think,
      'today' => r.actions.isEmpty ? CoachMood.cheer : CoachMood.think,
      _ => CoachMood.happy,
    };

/// What the coach is doing at this time of day.
CoachMood moodForHour(DayLight light, {bool resting = false, bool fasting = false}) => switch (light.part) {
      DayPart.fajr || DayPart.maghrib when resting => CoachMood.tea,
      DayPart.isha when (light.moon ?? 1) < 0.3 => CoachMood.read, // the evening
      DayPart.night || DayPart.isha => CoachMood.sleepy,
      DayPart.fajr || DayPart.maghrib => CoachMood.dua,
      DayPart.duha => (light.sun ?? 0) < 0.25 ? CoachMood.wave : CoachMood.calm,
      DayPart.dhuhr => CoachMood.read,
      DayPart.asr => fasting ? CoachMood.calm : CoachMood.tea,
    };

/// The coach's everyday mood on the journal page: living the same hour as the
/// user, and celebrating a full day.
CoachMood moodForToday(WidgetRef ref) {
  final e = ref.watch(dailyEntryProvider);
  final fard = fardPrayers.where((k) => e.prayerStatus[k]?.fard == true).length;
  if (fard == 5 && e.quranRead) return CoachMood.cheer;
  final around = ref.watch(ambienceProvider);
  return seasonMood(around) ?? moodForHour(around.light, resting: around.resting, fasting: around.fasting);
}

/// How the coach stands beside a suggestion: by its tone, or by what it's about.
CoachMood moodForStep(String id, CoachTone tone) => switch (tone) {
      CoachTone.sympathetic => pickDaily(const [CoachMood.care, CoachMood.flower], DateTime.now(), id.length),
      CoachTone.playful => id == 'water' ? CoachMood.water : pickDaily(const [CoachMood.come, CoachMood.laugh, CoachMood.oops], DateTime.now(), id.length),
      CoachTone.firm => CoachMood.watch,
      CoachTone.tender => switch (id) {
          'water' => CoachMood.water,
          'quran' || 'hifz' => CoachMood.read,
          'task_set' || 'reflection' => CoachMood.write,
          'azkar_sleep' || 'night' => CoachMood.lantern,
          'light_offer' => CoachMood.care,
          'swap' => CoachMood.thumb,
          _ when id.startsWith('azkar') => CoachMood.dua,
          _ => CoachMood.point,
        },
    };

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
    dialect: DialectProfile.of(ref.read(coachDialectProvider)),
  );
}

/// The user's journal, for the coach's tools to search.
CoachToolbox currentToolbox(WidgetRef ref, AppLocalizations l10n) {
  final role = ref.read(userRoleProvider);
  return CoachToolbox(
    history: HistoryRepo.forRole(role),
    role: role,
    now: DateTime.now(),
    l10n: l10n,
    expenses: ref.read(expensesProvider),
    relatives: ref.read(relativesProvider),
    heart: ref.read(heartProvider),
    plans: ref.read(plansProvider),
    library: ref.read(libraryProvider),
  );
}

String aiErrorText(AppLocalizations l10n, Object e) => l10n.get(switch (e) {
      AiError(code: 'daily_limit') => 'aiErrLimit',
      AiError(code: 'no_access') => 'aiErrAccess',
      AiError(code: 'offline') => 'aiErrOffline',
      AiError(code: 'refusal') => 'aiErrRefusal',
      _ => 'aiErrServer',
    });

/// Opens today's page, unless it is open: opening it again would load it anew.
void _toToday(WidgetRef ref) {
  final now = DateTime.now();
  if (!DateUtils.isSameDay(ref.read(currentDateProvider), now)) ref.read(currentDateProvider.notifier).state = now;
}

/// Buttons that only open something, so they can be used again and again.
const _opens = {'web_search', 'open_link', 'open_section', 'make_plan', 'add_key'};

/// Whether [message], from [applyCoachAction], says it was really done.
bool _wasDone(AppLocalizations l10n, String? message) =>
    message != null && !const ['notifDenied', 'ctLate', 'ctDoneGone', 'agGone'].any((k) => l10n.get(k) == message);

/// Runs an action the user tapped (insight, coach or nudge). Returns a
/// confirmation line, or null if nothing happened.
Future<String?> applyCoachAction(BuildContext context, WidgetRef ref, CoachAction a) async {
  final l10n = AppLocalizations.of(context);
  final today = dayKey(DateTime.now());
  HapticFeedback.mediumImpact();
  switch (a.type) {
    case 'set_main_task':
      _toToday(ref);
      ref.read(dailyEntryProvider.notifier).updateMainTask(a.value);
      return l10n.get('aiDoneTask');
    case 'add_todo':
      _toToday(ref);
      ref.read(dailyEntryProvider.notifier).updateRoleTask(a.value.trim(), false);
      return l10n.get('aiDoneTodo');
    case 'add_todo_tomorrow':
      _toToday(ref);
      await ref.read(dailyEntryProvider.notifier).addTodoTomorrow(a.value.trim());
      return l10n.get('ctDoneTomorrow');
    case 'add_todo_on': // "day|text"
      final cut = a.value.indexOf('|');
      final day = DateTime.tryParse(a.value.substring(0, cut < 0 ? 0 : cut));
      if (day == null || day.isBefore(DateUtils.dateOnly(DateTime.now()))) return l10n.get('ctLate');
      _toToday(ref);
      final text = a.value.substring(cut + 1);
      if (DateUtils.isSameDay(day, DateTime.now())) {
        ref.read(dailyEntryProvider.notifier).updateRoleTask(text, false);
      } else {
        await ref.read(dailyEntryProvider.notifier).addTodoOn(day, text);
      }
      return l10n.get('aiDoneTodo');
    case 'add_expense':
      final j = jsonDecode(a.value) as Map<String, dynamic>;
      ref.read(expensesProvider.notifier).add('${j['day']}', (j['amount'] as num).toDouble(), category: '${j['category']}', note: '${j['note']}', source: 'coach');
      return l10n.get('ctDoneReached');
    case 'edit_expense':
      final e = Expense.fromJson(jsonDecode(a.value) as Map<String, dynamic>);
      if (!ref.read(expensesProvider).items.any((x) => x.id == e.id)) return l10n.get('agGone');
      ref.read(expensesProvider.notifier).update(e);
      return l10n.get('agDoneEdit');
    case 'delete_expense':
      if (!ref.read(expensesProvider).items.any((x) => x.id == a.value)) return l10n.get('agGone');
      ref.read(expensesProvider.notifier).remove(a.value);
      return l10n.get('agDoneDelete');
    case 'save_plan':
      final plan = Plan.fromJson(jsonDecode(a.value) as Map<String, dynamic>);
      if (!ref.read(plansProvider).any((x) => x.id == plan.id)) ref.read(plansProvider.notifier).add(plan);
      return l10n.get('agDonePlan');
    case 'library_units': // "id|day|units that day"
      final [id, day, units] = a.value.split('|');
      if (!ref.read(libraryProvider).any((x) => x.id == id)) return l10n.get('agGone');
      ref.read(libraryProvider.notifier).setUnits(id, day, int.parse(units));
      return l10n.get('ctDoneReached');
    case 'add_library':
      final j = jsonDecode(a.value) as Map<String, dynamic>;
      ref.read(libraryProvider.notifier).add(LibItem(
          id: newId(), type: LibType.values.byName('${j['type']}'), title: '${j['title']}', author: '${j['author']}', total: j['total'] as int, createdAt: DateTime.now()));
      return l10n.get('agDoneLibrary');
    case 'add_key':
      if (context.mounted) await showCoachApi(context);
      return null;
    case 'finish_todo':
      _toToday(ref);
      final page = ref.read(dailyEntryProvider);
      final n = ref.read(dailyEntryProvider.notifier);
      if (page.roleSpecificTasks.containsKey(a.value)) {
        n.updateRoleTask(a.value, true);
      } else if (page.mainTask == a.value) {
        n.updateMainTaskCompleted(true);
      } else {
        return l10n.get('ctDoneGone');
      }
      return l10n.get('ctDoneFinish');
    case 'remind_at': // "time|text"
      final cut = a.value.indexOf('|');
      final at = cut < 0 ? null : DateTime.tryParse(a.value.substring(0, cut));
      if (at == null || !at.isAfter(DateTime.now())) return l10n.get('ctLate');
      if (!await NotificationService.requestPermission()) return l10n.get('notifDenied');
      await NotificationService.remindOnce(at, a.value.substring(cut + 1));
      return l10n.get('ctDoneRemind');
    case 'reached_relative': // "day|id|way"
      final [day, id, way] = a.value.split('|');
      if (ref.read(relativesProvider).doneOn(day)[id] != way) {
        ref.read(relativesProvider.notifier).mark(day, id, TieWay.values.byName(way));
      }
      if (day == today) {
        _toToday(ref);
        syncSilatFromRelatives(ref, day);
      }
      return l10n.get('ctDoneReached');
    case 'set_budget':
      ref.read(expensesProvider.notifier).setBudget(double.tryParse(a.value) ?? 0);
      return l10n.get('ctDoneBudget');
    case 'open_link':
      final link = Uri.tryParse(a.value);
      if (link != null && link.scheme == 'https') await launchUrl(link, mode: LaunchMode.externalApplication);
      return null;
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
    case 'plan_today': // "planId/stepId"
      final [planId, stepId] = a.value.split('/');
      return sendStepToToday(ref, planId, stepId) ? l10n.get('plSentToday') : null;
    case 'make_plan':
      if (context.mounted) openPlanMaker(context, idea: a.value);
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

Widget _actionChip(BuildContext context, WidgetRef ref, CoachAction a, {String? label, Color color = coachColor, VoidCallback? onTap}) {
  return TapScale(
    onTap: onTap ?? () async {
      final msg = await applyCoachAction(context, ref, a);
      if (msg != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: InkText(msg)));
      }
    },
    child: SketchBorder(
      color: color,
      seed: a.label.length + 60,
      fill: color.withValues(alpha: 0.1),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: InkText('✓ ${label ?? a.label}', style: context.text.labelLarge?.copyWith(color: color, fontWeight: FontWeight.w800)),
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
            if (review == null) InkText(l10n.get('ocWeekEmpty'), style: context.text.bodyMedium?.copyWith(color: p.muted)),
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

/// One thing the coach understood; [heard] is what wasn't clear in it.
class LogLine {
  final DayLog log;
  final String heard;
  final bool keep;
  const LogLine(this.log, this.heard, {bool? keep}) : keep = keep ?? heard == '';
}

/// What was understood, a line for each thing: tick it, change it or leave it.
class _LogReview extends StatelessWidget {
  final List<LogLine> lines;
  final ValueChanged<List<LogLine>> onChanged;
  final VoidCallback onSave, onCancel;
  const _LogReview({required this.lines, required this.onChanged, required this.onSave, required this.onCancel});

  void _put(int i, List<LogLine> now) => onChanged([...lines.take(i), ...now, ...lines.skip(i + 1)]);

  Future<void> _edit(BuildContext context, int i) async {
    final text = await showDialog<String>(context: context, builder: (_) => _LineEditor(lines[i].log.say(AppLocalizations.of(context))));
    if (text == null || !context.mounted) return;
    // the user's own correction needs no second question
    _put(i, [for (final l in lines[i].log.reread(text)) LogLine(l.log, l.heard, keep: true)]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final any = lines.any((l) => l.keep);
    final talk = lines.length == 1 && lines.first.log.isTalk;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (!talk)
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.36),
            child: SingleChildScrollView(
              child: Column(children: [
                for (final (i, l) in lines.indexed)
                  Row(children: [
                    Checkbox(
                      value: l.keep,
                      activeColor: CategoryColors.prayer,
                      onChanged: (v) => _put(i, [LogLine(l.log, l.heard, keep: v)]),
                    ),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        InkText(l.log.describe(l10n).join().replaceFirst(RegExp('^[☐✓✎] '), ''), style: context.text.bodyLarge?.copyWith(color: l.keep ? p.ink : p.muted)),
                        if (l.heard.isNotEmpty)
                          InkText(l10n.fmt('logHeard', {'t': l.heard}), style: context.text.bodyMedium?.copyWith(color: coachColor)),
                      ]),
                    ),
                    IconButton(
                      tooltip: l10n.get('logEdit'),
                      icon: const InkText('✎'),
                      onPressed: () => _edit(context, i),
                    ),
                  ]),
              ]),
            ),
          ),
        Row(children: [
          Expanded(
            child: Opacity(
              opacity: any ? 1 : 0.45,
              child: TapScale(
                onTap: any ? onSave : null,
                child: SketchBorder(
                  color: CategoryColors.prayer,
                  seed: 77,
                  fill: CategoryColors.prayer.withValues(alpha: 0.12),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: InkText(l10n.get(talk ? 'logKeepNote' : 'logConfirm'),
                      textAlign: TextAlign.center,
                      style: context.text.titleSmall?.copyWith(color: CategoryColors.prayer, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: onCancel, child: Text(l10n.get('cancel'))),
        ]),
      ]),
    );
  }
}

class _LineEditor extends StatefulWidget {
  final String text;
  const _LineEditor(this.text);

  @override
  State<_LineEditor> createState() => _LineEditorState();
}

class _LineEditorState extends State<_LineEditor> {
  late final _text = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.get('logEdit')),
      content: TextField(controller: _text, autofocus: true, minLines: 1, maxLines: 3, onSubmitted: (x) => Navigator.pop(context, x)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.get('cancel'))),
        TextButton(onPressed: () => Navigator.pop(context, _text.text), child: Text(l10n.get('save'))),
      ],
    );
  }
}

class CoachScreen extends ConsumerStatefulWidget {
  /// Something the user did (a voice note), to log as soon as it opens.
  final String? log;

  /// Opens straight into "log what I did" (the coach's quick actions).
  final bool initialLogMode;

  /// A question the user wrote elsewhere, ready to send.
  final String? ask;
  const CoachScreen({super.key, this.log, this.initialLogMode = false, this.ask});

  @override
  ConsumerState<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends ConsumerState<CoachScreen> {
  late final _input = TextEditingController(text: widget.ask);
  final _scroll = ScrollController();
  bool _sending = false;
  bool _grown = false; // let in through the grown-ups' door
  String? _streaming; // the on-device coach's answer while it writes it
  String? _step; // what the coach with the user's key is doing now
  LocalCoachNotifier? _local;
  bool _logMode = false; // "log what I did" instead of "ask"
  List<LogLine>? _pendingLog; // understood, waiting for the user's OK
  String? _toLog; // [CoachScreen.log], until the model is awake
  bool _aloud = false; // the question was spoken, so the answer is too
  late final VoiceNotifier _voice = ref.read(voiceProvider.notifier);

  /// Adds the coach's answer, and reads it out if the question was spoken.
  Future<void> _answer(Map<String, dynamic> message, {String? speak}) async {
    ref.read(aiDocProvider.notifier).addChat(message);
    if (!_aloud || !mounted) return;
    final how = await _voice.speak(speak ?? '${message['content']}', ref.read(localeProvider).languageCode);
    if (mounted) showMicProblem(context, ref, how);
  }

  /// Listens, writes out what was said and sends it like a typed message.
  Future<void> _talk() async {
    if (!await speechReady(context, ref) || !mounted) return;
    final VoiceStart how;
    final String? words;
    try {
      (how, words) = await _voice.listen();
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).get('voiceTooSlow'))));
      }
      return;
    }
    if (!mounted) return;
    showMicProblem(context, ref, how);
    if (words == null) return;
    if (words.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).get('talkNothing'))));
      return;
    }
    await _send(spoken: words);
  }

  String _hello(AppLocalizations l10n) {
    final name = ref.watch(companionPrefsProvider).name.trim();
    final hello = l10n.get('coachHello', her: ref.watch(speaksToHerProvider));
    return name.isEmpty ? hello : hello.replaceFirst('!', l10n.isRtl ? ' يا $name!' : ' $name!');
  }

  void _logWhenReady(LocalStage stage) {
    final text = _toLog;
    if (text == null || _sending) return;
    if (ref.read(activeApiProvider) != null) {
      _toLog = null;
      _logMode = true;
      _sendApi(text);
      return;
    }
    // the model answers talk and corrects misheard words
    if (stage == LocalStage.loading || (stage == LocalStage.idle && (localModelsSupported || DayLog.fromWords(text).isTalk))) return;
    _toLog = null;
    _logMode = true;
    ref.read(aiDocProvider.notifier).addChat({'role': 'user', 'content': text, 'local': true});
    _logLocal(text);
  }

  /// Shows what was understood; the user confirms before it's written into
  /// today's page. Read by rules from the user's own words; the model only
  /// corrects misheard ones. What isn't clear stays off until they say yes.
  void _offerLog(DayLog log) {
    final l10n = AppLocalizations.of(context);
    _answer({
      'role': 'assistant',
      'local': true,
      'content': l10n.get('logReview'),
      'mood': CoachMood.happy.name,
    }, speak: [l10n.get('logReview'), ...log.describe(l10n)].join('\n'));
    setState(() => _pendingLog = [for (final l in log.lines) LogLine(l.log, l.heard)]);
    _toEnd();
  }

  /// A message answered with the user's own key: the coach reads the journal
  /// in steps and prepares what was asked. If that fails, the phone answers.
  Future<void> _sendApi(String text) async {
    final setup = ref.read(activeApiProvider)!;
    final l10n = AppLocalizations.of(context);
    final doc = ref.read(aiDocProvider.notifier);
    final mark = {'local': true, 'api': setup.personal ? 'personal' : 'basic'};
    doc.addChat({'role': 'user', 'content': text, ...mark});
    setState(() {
      _pendingLog = null;
      _sending = true;
    });
    _toEnd();
    String? problem;
    try {
      final now = DateTime.now();
      final day = PrayerSchedule.of(ref.read(cityProvider), now);
      final desk = CoachDesk(currentToolbox(ref, l10n),
          personal: setup.personal, web: ref.read(webSearchProvider), userName: ref.read(companionPrefsProvider).name);
      final r = await runCoachAgent(
        api: ref.read(coachApiProvider),
        setup: setup,
        desk: desk,
        system: agentPrompt(desk, who: _who(), dialect: DialectProfile.of(ref.read(coachDialectProvider)), prayers: {for (final p in fardPrayers) p: day.timeOf(p)!}) +
            (_logMode ? '\nThe user is now in "log what I did" mode: record what they did today with log_today, and answer in one short line.' : ''),
        chat: agentHistory(ref.read(aiDocProvider).chat, personal: setup.personal),
        onStep: (k) {
          if (mounted) setState(() => _step = l10n.get(k));
        },
      );
      if (!mounted) return;
      final log = r.log;
      final said = r.text.isNotEmpty ? r.text : l10n.get(log != null ? 'logReview' : (r.actions.isEmpty ? 'agEmpty' : 'ctReady'));
      unawaited(_answer({
        'role': 'assistant',
        ...mark,
        'content': said,
        'mood': (soundsDown(text) ? CoachMood.care : CoachMood.happy).name,
        'actions': [for (final a in r.actions) a.toJson()],
      }, speak: [said, ...?log?.describe(l10n)].join('\n')));
      if (log != null) setState(() => _pendingLog = [for (final l in log.lines) LogLine(l.log, l.heard)]);
      HapticFeedback.selectionClick();
    } on ApiProblem catch (e) {
      problem = e.code;
    } catch (e) {
      debugPrint('coach agent: ${e.runtimeType}');
      problem = 'server';
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _step = null;
        });
        _toEnd();
      }
    }
    if (problem == null || !mounted) return;
    final why = l10n.get('apErr_$problem');
    if (problem == 'refusal') {
      unawaited(_answer({'role': 'assistant', 'local': true, 'content': why, 'mood': CoachMood.think.name}));
      return _toEnd();
    }
    // the phone's own ways, saying why the key wasn't used
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: InkText(why)));
    if (_logMode) return _logLocal(text);
    if (ref.read(localCoachProvider).stage == LocalStage.ready) return _sendLocal(text);
    unawaited(_local?.open()); // for the next message
    final found = _withoutModel(text);
    if (found != null) return _showFoundAndLog(found);
    final log = DayLog.fromWords(text);
    if (log.hasFacts && !wantsTalk(text)) return _offerLog(log);
    unawaited(_answer({
      'role': 'assistant',
      'local': true,
      'content': why,
      'mood': CoachMood.think.name,
      'actions': [
        if (problem != 'offline' && problem != 'busy') CoachAction('add_key', l10n.get('apManage'), '').toJson(),
        if (problem != 'offline') CoachAction('web_search', l10n.fmt('ctWebFor', {'t': text}), text).toJson(),
      ],
    }));
    _toEnd();
  }

  /// Runs buttons [which] of message [m] and marks the ones that worked.
  Future<void> _runActions(Map<String, dynamic> m, List<CoachAction> all, List<int> which) async {
    final l10n = AppLocalizations.of(context);
    final doc = ref.read(aiDocProvider.notifier);
    final said = <String>{};
    final done = <int>[];
    for (final i in which) {
      if (!_busy.add('${identityHashCode(m)}/$i')) continue; // tapped twice
      String? msg;
      try {
        if (!mounted) return;
        msg = await applyCoachAction(context, ref, all[i]);
      } catch (e) {
        debugPrint('coach action ${all[i].type}: $e');
        msg = l10n.get('agGone');
      } finally {
        _busy.remove('${identityHashCode(m)}/$i');
      }
      final ok = _wasDone(l10n, msg);
      if (ok && !_opens.contains(all[i].type)) done.add(i);
      if (msg != null && !(ok && which.length > 1)) said.add(msg);
    }
    if (done.isNotEmpty) doc.markDone(m, done);
    if (which.length > 1 && done.isNotEmpty) said.add(l10n.fmt('agDoneAll', {'n': done.length}));
    if (said.isNotEmpty && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: InkText(said.join('\n'))));
  }

  final _busy = <String>{};

  /// Log mode. Someone who wants to talk gets an answer first, then may keep
  /// their words as a note.
  Future<void> _logLocal(String text) async {
    setState(() {
      _pendingLog = null;
      _sending = true;
    });
    _toEnd();
    final DayLog log;
    try {
      log = await ref.read(localCoachProvider.notifier).readDay(text);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    if (!mounted) return;
    if (log.isTalk || wantsTalk(text)) {
      if (ref.read(localCoachProvider).stage == LocalStage.ready) {
        await _sendLocal(text, tools: false);
      } else if (log.isTalk) {
        _answer(
            {'role': 'assistant', 'local': true, 'content': AppLocalizations.of(context).get('logNothing'), 'mood': CoachMood.shrug.name});
      }
      if (!mounted) return;
    }
    if (!log.isTalk) return _offerLog(log);
    setState(() => _pendingLog = [LogLine(DayLog(note: text), '')]);
    _toEnd();
  }

  void _saveLog() {
    final kept = [for (final l in _pendingLog ?? const <LogLine>[]) if (l.keep) l.log];
    if (kept.isEmpty) return;
    final log = DayLog.join(kept);
    final l10n = AppLocalizations.of(context);
    ref.read(currentDateProvider.notifier).state = DateTime.now();
    log.applyTo(ref.read(dailyEntryProvider.notifier), ref.read(dailyEntryProvider), l10n,
        money: ref.read(expensesProvider.notifier), day: dayKey(DateTime.now()));
    ref.read(aiDocProvider.notifier).addChat({'role': 'assistant', 'local': true, 'content': [l10n.get('logSaved'), for (final x in log.describe(l10n)) '• $x'].join('\n'), 'mood': CoachMood.thumb.name});
    HapticFeedback.mediumImpact();
    setState(() => _pendingLog = null);
    _toEnd();
  }

  @override
  void initState() {
    super.initState();
    _voice; // needed in dispose, when ref no longer works
    _toLog = widget.log;
    _logMode = widget.initialLogMode;
    if (localModelsSupported) {
      _local = ref.read(localCoachProvider.notifier);
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        // the model on the phone takes a lot of memory: with a key it wakes only if needed
        await ref.read(authUserIdProvider.future);
        if (!mounted) return;
        await ref.read(apiSetupProvider.notifier).ready.timeout(const Duration(seconds: 3), onTimeout: () {});
        if (mounted && ref.read(activeApiProvider) == null) await _local?.open();
      });
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    Future.microtask(_voice.leave);
    final local = _local;
    if (local != null) unawaited(local.release()); // free the model's memory
    super.dispose();
  }

  /// The harness: when the message may need the journal or an action, the
  /// model picks tools and the app runs them. True when that answered it;
  /// anything that changes something is a button, done only when tapped.
  Future<bool> _useTools(String text) async {
    if (!maySuitTool(text) && _whole(currentToolbox(ref, AppLocalizations.of(context)), text) == text) return false;
    final l10n = AppLocalizations.of(context);
    final local = _local!;
    setState(() => _sending = true);
    _toEnd();
    try {
      final box = currentToolbox(ref, l10n);
      text = _whole(box, text);
      final ready = box.plain(text);
      final log = DayLog.fromWords(text);
      if (ready == null && log.hasFacts && !wantsTalk(text)) {
        final read = await local.readDay(text);
        if (mounted) _offerLog(read);
        return true;
      }
      final ToolResult found;
      if (ready != null) {
        found = ready;
      } else {
        final calls = await local.pickTools(text);
        if (!mounted) return true;
        if (calls.isEmpty) return false;
        found = box.run(calls, text);
      }
      if (found.isEmpty) return false;
      _showFound(found);
      if (found.logDay) {
        if (log.isTalk) return found.facts.isNotEmpty || found.actions.isNotEmpty;
        final read = await local.readDay(found.logText.isEmpty ? text : found.logText);
        if (mounted) _offerLog(read);
      }
      return true;
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _streaming = null;
        });
        _toEnd();
      }
    }
  }

  void _showFoundAndLog(ToolResult found) {
    _showFound(found);
    if (found.logText.isNotEmpty) _offerLog(DayLog.fromWords(found.logText));
  }

  void _showFound(ToolResult found) {
    if (found.facts.isEmpty && found.actions.isEmpty) return;
    // no line from the model here: a small one invents ("you pray less than
    // last year"), and the facts are the answer
    _answer({
      'role': 'assistant',
      'local': true,
      'content': [
        ...found.facts,
        if (found.actions.isNotEmpty) AppLocalizations.of(context).get('ctReady'),
      ].join('\n'),
      'mood': CoachMood.happy.name,
      'actions': [for (final a in found.actions) a.toJson()],
    });
    HapticFeedback.selectionClick();
    _toEnd();
  }

  /// The question, filled in from the one before when it only follows it up
  /// ("وامبارح؟").
  String _whole(CoachToolbox box, String text) {
    final whole = box.followUp(text, _lastAsked) ?? text;
    _lastAsked = whole;
    return whole;
  }

  String _lastAsked = '';

  /// What the app can answer or prepare with no model at all, or null.
  ToolResult? _withoutModel(String text) {
    final box = currentToolbox(ref, AppLocalizations.of(context));
    final whole = _whole(box, text);
    if (whole == text && !maySuitTool(text)) return null;
    text = whole;
    final ready = box.plain(text);
    if (ready != null && !ready.isEmpty) return ready;
    final calls = settleCalls(const [], text);
    if (calls.isEmpty) return null;
    final found = box.run(calls, text);
    return found.facts.isEmpty && found.actions.isEmpty ? null : found;
  }

  /// Shows what would be sent, and searches only after the user agrees.
  Future<void> _web(String words) async {
    if (_sending) return;
    final l10n = AppLocalizations.of(context);
    final q = await showWebSearch(context, words);
    if (q == null || !mounted) return;
    final doc = ref.read(aiDocProvider.notifier);
    doc.addChat({'role': 'user', 'local': true, 'content': l10n.fmt('ctWebAsked', {'t': q})});
    setState(() => _sending = true);
    _toEnd();
    final google = CoachAction('open_link', l10n.get('ctWebBrowser'), '${googleSearch(q)}');
    void say(String text, {List<CoachAction> actions = const []}) => _answer({
          'role': 'assistant',
          'local': true,
          'content': text,
          'mood': CoachMood.think.name,
          'actions': [for (final a in actions) a.toJson()],
        });
    try {
      final pages = await ref.read(webSearchProvider).find(q);
      if (!mounted) return;
      if (pages.isEmpty) return say(l10n.get('ctWebNone'), actions: [google]);
      final top = pages.first;
      final shown = '${l10n.get('ctWebFrom')} · ${top.title}\n${top.text}';
      setState(() => _streaming = shown);
      var answer = '';
      final local = _local;
      if (local != null && ref.read(localCoachProvider).stage == LocalStage.ready) {
        final buf = StringBuffer();
        try {
          await for (final piece in local.ask(
              system: webAnswerPrompt(top, ar: l10n.locale.languageCode != 'en'), chat: [{'role': 'user', 'content': q}], maxTokens: 160)) {
            buf.write(piece);
          }
          answer = keepTrueNumbers(cleanLocalReply(buf.toString()), [top.text, q]);
        } catch (e) {
          debugPrint('web answer: $e'); // the page's own words are shown anyway
        }
      }
      say([if (answer.isNotEmpty) '$answer\n', shown].join('\n'),
          actions: [for (final p in pages) CoachAction('open_link', p.title, '${p.link}')]);
    } catch (e) {
      debugPrint('web search: $e');
      say(l10n.get('ctWebFailed'), actions: [google]);
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _streaming = null;
        });
        _toEnd();
      }
    }
  }

  /// So the model says the user's name, and speaks to a woman as a woman.
  String _who() => whoItIs(ref.read(companionPrefsProvider).name,
      her: ref.read(speaksToHerProvider), lang: ref.read(localeProvider).languageCode);

  /// A typed question, answered by the model on the phone.
  Future<void> _sendLocal(String text, {bool tools = true}) async {
    if (tools && await _useTools(text) || !mounted) return;
    final l10n = AppLocalizations.of(context);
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
      final system =
          localSystemPrompt(currentCoachData(ref, l10n), plan: activePlan(ref.read(plansProvider)), numbers: asksAboutSelf(text)) + _who();
      await for (final piece in local.ask(system: system, chat: recent)) {
        buf.write(piece);
        flush ??= Timer(const Duration(milliseconds: 90), () {
          flush = null;
          if (mounted) setState(() => _streaming = buf.toString());
          _toEnd();
        });
      }
      final reply = cleanLocalReply(buf.toString());
      final picked = await local.pickAction(text, reply, l10n); // the model chooses a button
      _answer({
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

  /// The list only guesses its length until the last messages are laid out, so
  /// the way down is looked at again on arriving.
  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) async {
        for (var tries = 0; tries < 3 && mounted && _scroll.hasClients; tries++) {
          if (_scroll.position.maxScrollExtent - _scroll.offset < 1) return;
          await _scroll.animateTo(_scroll.position.maxScrollExtent, duration: AppMotion.medium, curve: AppMotion.emphasized);
        }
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
    PaperSounds.play(PaperSound.write);
    setState(() => _sending = false);
    _toEnd();
  }

  /// A typed question: answered by the model on the phone or the smart coach.
  Future<void> _send({String? spoken}) async {
    final text = spoken ?? _input.text.trim();
    if (text.isEmpty || _sending) return;
    if (spoken == null) _input.clear();
    _aloud = spoken != null;
    _voice.stopSpeaking();
    if (ref.read(activeApiProvider) != null) return _sendApi(text);
    final doc = ref.read(aiDocProvider.notifier);
    // The model on the phone answers when there is one; the cloud coach otherwise.
    final stage = ref.read(localCoachProvider).stage;
    final onPhone = localModelsSupported && (stage == LocalStage.ready || stage == LocalStage.loading);
    // talk in log mode goes to the smart coach when that's the only one there
    if (_logMode && !(stage != LocalStage.ready && ref.read(aiReadyProvider) && DayLog.fromWords(text).isTalk)) {
      doc.addChat({'role': 'user', 'content': text, 'local': true});
      return _logLocal(text);
    }
    final found = stage == LocalStage.ready && onPhone ? null : _withoutModel(text);
    doc.addChat({'role': 'user', 'content': text, if (onPhone || found != null) 'local': true});
    if (found != null) return _showFoundAndLog(found);
    if (!(stage == LocalStage.ready && onPhone)) {
      final log = DayLog.fromWords(text);
      if (log.hasFacts && !wantsTalk(text)) return _offerLog(log);
    }
    if (stage == LocalStage.ready && onPhone) return _sendLocal(text);
    if (onPhone) {
      _answer({'role': 'assistant', 'local': true, 'content': AppLocalizations.of(context).get('lcLoading'), 'mood': CoachMood.think.name});
      _toEnd();
      return;
    }
    if (!ref.read(aiReadyProvider)) {
      final l10n = AppLocalizations.of(context);
      _answer({
        'role': 'assistant',
        'content': l10n.get(localModelsSupported ? 'ctNeedModel' : 'ocNeedAi'),
        'mood': CoachMood.think.name,
        'actions': [
          CoachAction('web_search', l10n.fmt('ctWebFor', {'t': text}), text).toJson(),
          if (ref.read(userRoleProvider) != UserRole.child) CoachAction('add_key', l10n.get('apAdd'), '').toJson(),
        ],
      });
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
      final data = await ref.read(aiClientProvider).call('chat', {
        'lang': ref.read(localeProvider).languageCode,
        'dialect': ref.read(coachDialectProvider).name,
        'context': currentCoachContext(ref),
        'messages': history.length > 6 ? history.sublist(history.length - 6) : history,
      });
      final r = CoachReply.fromJson(data);
      _answer({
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
    // what is written here is between the coach and the grown-up it belongs to
    if (!_grown && ref.watch(kidAgeProvider) != null) return GrownDoorPage(onOpen: () => setState(() => _grown = true));
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final chat = ref.watch(aiDocProvider).chat;
    final lastCoach = chat.lastIndexWhere((m) => m['role'] == 'assistant');
    CoachMood moodOf(Map m) => CoachMood.values.asNameMap()[m['mood']] ?? CoachMood.calm;
    final headMood = _sending ? CoachMood.think : (lastCoach < 0 ? CoachMood.wave : moodOf(chat[lastCoach]));
    final smart = ref.watch(aiReadyProvider);
    final local = ref.watch(localCoachProvider);
    final api = ref.watch(activeApiProvider);
    final child = ref.watch(userRoleProvider) == UserRole.child;
    final onPhone = api == null && localModelsSupported && (local.stage == LocalStage.ready || local.stage == LocalStage.loading);
    final mic = ref.watch(voiceProvider.select((s) => s.mic));
    final speaking = ref.watch(voiceProvider.select((s) => s.speaking));
    final hearing = ref.watch(voiceProvider.select((s) => s.hearing));
    if (_toLog != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _logWhenReady(ref.read(localCoachProvider).stage);
      });
    }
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

    final planChip = PaperButton(label: '🗺️ ${l10n.get('plWithCoach')}', color: coachColor, onTap: () => openPlans(context));

    return Scaffold(
      backgroundColor: p.paper,
      body: Airy(child: PaperBackground(
        spacing: 30,
        margin: false,
        child: Column(
        children: [
          const CoverStrip(),
          PageScene(page: 'coach', mood: headMood),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Row(children: [
              Tooltip(
                message: MaterialLocalizations.of(context).backButtonTooltip,
                child: TapScale(
                  onTap: () => Navigator.of(context).maybePop(),
                  child: SketchBorder(
                    color: p.border,
                    seed: 501,
                    fill: p.card,
                    padding: const EdgeInsets.all(8),
                    child: Doodle(Icons.arrow_back_rounded, size: 20, color: p.ink),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: InkWrite(child: Text(l10n.get('coachTitle'), style: context.text.headlineSmall))),
              if (localModelsSupported || !child)
                IconButton(
                  tooltip: l10n.get('lcManage'),
                  icon: const Doodle(Icons.tune),
                  onPressed: () => localModelsSupported ? showLocalModels(context) : showCoachApi(context),
                ),
              if (chat.isNotEmpty)
                IconButton(
                  tooltip: l10n.get('coachClear'),
                  icon: const Doodle(Icons.delete_sweep_outlined),
                  onPressed: () {
                    PaperSounds.play(PaperSound.crinkle);
                    ref.read(aiDocProvider.notifier).clearChat();
                  },
                ),
            ]),
          ),
          if (api == null && localModelsSupported && local.stage != LocalStage.ready && local.stage != LocalStage.idle) const LocalModelCard(),
          if (api == null && local.stage == LocalStage.ready && ref.read(localCoachProvider.notifier).model.id.startsWith('nile'))
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
              child: PaperButton(color: coachColor, label: l10n.get('lcBetter'), onTap: () => showLocalModels(context)),
            ),
          Expanded(
            child: chat.isEmpty
                ? ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    children: [
                      Center(
                        child: TextButton(
                          onPressed: () => CoachLookScreen.open(context),
                          child: Text(l10n.get('lookTitle', her: ref.watch(speaksToHerProvider))),
                        ),
                      ),
                      Text(_hello(l10n),
                          textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.5)),
                      const SizedBox(height: 16),
                      Align(alignment: AlignmentDirectional.centerStart, child: planChip),
                      const SizedBox(height: 8),
                      for (final id in coachPresets) Padding(padding: const EdgeInsets.only(bottom: 8), child: presetChip(id)),
                      const SizedBox(height: 8),
                      if (onPhone)
                        Text(l10n.get('lcPrivacy'), textAlign: TextAlign.center, style: context.text.labelSmall?.copyWith(color: p.muted)),
                      if (api != null)
                        Text(l10n.fmt('apSentTo', {'w': apiName(api)}),
                            textAlign: TextAlign.center, style: context.text.labelSmall?.copyWith(color: p.muted)),
                      if (smart && !onPhone && api == null)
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
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                                border: Border.all(color: p.border),
                              ),
                              child: InkText('${_streaming!}▍', style: context.text.bodyLarge?.copyWith(color: p.ink, height: 1.45)),
                            ),
                          ),
                        ]);
                      }
                      if (i == chat.length) {
                        return Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: InkText('✨ ${_step ?? l10n.get('aiThinking')}', style: context.text.bodyMedium?.copyWith(color: p.muted)),
                          ).animate(onPlay: (c) => c.repeat(reverse: true)).fade(begin: 0.4, end: 1, duration: 700.ms),
                        );
                      }
                      final m = chat[i];
                      final mine = m['role'] == 'user';
                      final actions = [
                        for (final a in (m['actions'] as List? ?? const [])) CoachAction.fromJson(Map<String, dynamic>.from(a as Map)),
                      ];
                      final used = {...(m['done'] as List? ?? const []).whereType<int>()};
                      // deleting is always a tap of its own
                      final together = [
                        for (final (i, a) in actions.indexed)
                          if (!used.contains(i) && !_opens.contains(a.type) && a.type != 'delete_expense') i,
                      ];
                      final bubble = Align(
                        alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                            decoration: BoxDecoration(
                              color: mine ? Color.alphaBlend(coachColor.withValues(alpha: 0.16), p.card) : p.card,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              border: Border.all(color: mine ? coachColor.withValues(alpha: 0.4) : p.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SelectionArea(child: InkText('${m['content']}', style: context.text.bodyLarge?.copyWith(color: p.ink, height: 1.45))),
                                if (actions.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Wrap(spacing: 6, runSpacing: 6, children: [
                                    for (final (i, a) in actions.indexed)
                                      if (used.contains(i))
                                        InkText('✓ ${a.label}', style: context.text.labelLarge?.copyWith(color: p.muted, decoration: TextDecoration.lineThrough))
                                      else
                                        _actionChip(context, ref, a, onTap: a.type == 'web_search' ? () => _web(a.value) : () => _runActions(m, actions, [i])),
                                    if (together.length > 1)
                                      PaperButton(color: coachColor, label: l10n.get('agDoAll'), onTap: () => _runActions(m, actions, together)),
                                  ]),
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
          if (chat.isNotEmpty && _pendingLog == null)
            SizedBox(
              height: 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                itemCount: coachPresets.length + 1,
                separatorBuilder: (_, i) => const SizedBox(width: 8),
                itemBuilder: (_, i) => i == 0 ? planChip : presetChip(coachPresets[i - 1]),
              ),
            ),
          if (_pendingLog != null)
            _LogReview(
              lines: _pendingLog!,
              onChanged: (lines) => setState(() => _pendingLog = lines.isEmpty ? null : lines),
              onSave: _saveLog,
              onCancel: () => setState(() => _pendingLog = null),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: Wrap(spacing: 8, children: [
                for (final log in [false, true])
                  ChoiceChip(
                    label: InkText(l10n.get(log ? 'logMode' : 'askMode')),
                    selected: _logMode == log,
                    selectedColor: coachColor.withValues(alpha: 0.18),
                    onSelected: (_) => setState(() => _logMode = log),
                  ),
                ActionChip(
                  label: InkText(l10n.get('ctWeb')),
                  onPressed: _sending ? null : () => _web(_input.text.trim()),
                ),
              ]),
            ),
          ),
          if (speaking || hearing)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: speaking
                    ? PaperButton(label: '■ ${l10n.get('talkHush')}', color: coachColor, onTap: _voice.stopSpeaking)
                    : Text(l10n.get('talkHearing'), style: context.text.bodyMedium?.copyWith(color: p.muted)),
              ),
            ),
          if (mic == MicUse.talk)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                child: RecordingBar(
                  title: l10n.get('talkListening'),
                  color: coachColor,
                  doneLabel: l10n.get('voiceSave'),
                  onDone: _voice.finishTalk,
                  onCancel: _voice.cancelTalk,
                ),
              ),
            )
          else
            // always there: the journal and the web can be searched with no model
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
                        hintText: l10n.get(_logMode ? 'logHint' : (smart || onPhone || api != null ? 'coachHint' : 'ctHint')),
                        counterText: '',
                        filled: true,
                        fillColor: p.card,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
                      ),
                    ),
                  ),
                  if (speechSupported)
                    IconButton(
                      tooltip: l10n.get('talk'),
                      onPressed: _sending || hearing || mic != MicUse.none ? null : _talk,
                      icon: const Doodle(Icons.mic_rounded, size: 26, color: coachColor),
                    ),
                  const SizedBox(width: 4),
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
      )),
    );
  }
}

/// The words to look for on the web, shown and edited before anything is sent.
/// Null when the user changed their mind or went to Google instead.
Future<String?> showWebSearch(BuildContext context, String words) => showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.palette.paper,
      builder: (_) => _WebSearchSheet(words),
    );

class _WebSearchSheet extends StatefulWidget {
  final String words;
  const _WebSearchSheet(this.words);

  @override
  State<_WebSearchSheet> createState() => _WebSearchSheetState();
}

class _WebSearchSheetState extends State<_WebSearchSheet> {
  late final _q = TextEditingController(text: widget.words);

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l10n.get('ctWebTitle'), style: context.text.titleLarge?.copyWith(color: p.ink)),
        const SizedBox(height: 12),
        TextField(
          controller: _q,
          autofocus: widget.words.isEmpty,
          maxLength: 120,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: l10n.get('ctWebHint'),
            counterText: '',
            filled: true,
            fillColor: p.card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
          ),
        ),
        const SizedBox(height: 8),
        InkText('🔒 ${l10n.get('ctWebNote')}', style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.45)),
        const SizedBox(height: 14),
        Opacity(
          opacity: _q.text.trim().isEmpty ? 0.45 : 1,
          child: Wrap(spacing: 10, runSpacing: 10, children: [
            PaperButton(
              label: l10n.get('ctWebWiki'),
              color: coachColor,
              filled: true,
              onTap: () {
                if (_q.text.trim().isNotEmpty) Navigator.of(context).pop(_q.text.trim());
              },
            ),
            PaperButton(
              label: l10n.get('ctWebBrowser'),
              color: coachColor,
              onTap: () {
                final q = _q.text.trim();
                if (q.isEmpty) return;
                Navigator.of(context).pop();
                launchUrl(googleSearch(q), mode: LaunchMode.externalApplication);
              },
            ),
          ]),
        ),
      ]),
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
      padding: const EdgeInsets.only(bottom: 26),
      child: SectionCard(
        index: 2,
        title: l10n.get('coachTitle'),
        illustration: const CoachAvatar(size: 52),
        color: coachColor,
        trailing: Switch(
          value: on,
          activeThumbColor: coachColor,
          onChanged: (v) {
            HapticFeedback.selectionClick();
            PaperSounds.play(PaperSound.rustle);
            setAiEnabled(ref, v);
          },
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.get('coachSettingsSub'), style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.45)),
            const SizedBox(height: 8),
            InkText('🔒 ${l10n.get('coachPrivacy')}', style: context.text.labelMedium?.copyWith(color: p.muted, height: 1.4)),
          ],
        ),
      ),
    );
  }
}
