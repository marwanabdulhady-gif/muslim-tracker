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
import '../../logic/coach_persona.dart';
import '../../logic/coach_quick_actions.dart';
import '../../logic/day_score.dart';
import '../../logic/day_log.dart';
import '../../data/docs/expenses.dart';
import '../../logic/dialect_profile.dart';
import '../../logic/insights.dart';
import '../../logic/offline_coach.dart';
import '../../providers/woop_provider.dart';
import '../../logic/period_summary.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/coach_persona_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/weekly_engine_provider.dart';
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
import '../onboarding/persona_picker.dart';
import '../recovery/recovery_sheet.dart';
import '../weekly/weekly_review_sheet.dart';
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
    final role = ref.watch(userRoleProvider);
    // The figure follows the relationship she chose, not just her own role.
    // A woman who asked for «أخ كبير» gets a man; one who asked for «جدّتك»
    // gets a grandmother. This is the whole point of asking — if the answer
    // did not change the drawing, the question would have been a survey.
    final coachFemale = ref.watch(coachIsFemaleProvider);
    final look = ref.watch(coachLookProvider);
    final style = role == UserRole.child
        ? FigureStyle.kid
        : (coachFemale ? FigureStyle.woman : FigureStyle.man);
    final dress = coachDressFor(look.id);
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
        // Keyed on the look too, so changing her choice cross-fades rather than
        // silently swapping the drawing under her.
        key: ValueKey('$mood-${look.id}'),
        painter: coachPainter(style, mood, dress),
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
  final city = ref.read(cityProvider);
  final persona = ref.read(coachPersonaProvider);
  final dialect = DialectProfile.fromCity(city);
  final coachFemale = persona.person.isFemaleFor(role);
  return CoachData(
    history: HistoryRepo.forRole(role),
    role: role,
    now: DateTime.now(),
    l10n: l10n,
    habits: role == UserRole.child ? null : ref.read(habitsProvider),
    heart: ref.read(heartProvider),
    relatives: ref.read(relativesProvider),
    dialect: dialect,
    coachIsFemale: coachFemale,
    personaAr: persona.asked
        ? coachPersonaPromptAr(
            person: persona.person,
            userIsFemale: role == UserRole.adultFemale,
            dialect: dialect.dialect,
            cityLabelAr: dialect.cityLabelAr,
            kunya: persona.kunya,
          )
        : null,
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
        borderRadius: BorderRadius.circular(AppRadius.md),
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
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 16, AppSpace.page, 4),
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
                padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 8, 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(all[n].emoji, style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(text(all[n]), style: context.text.bodyLarge?.copyWith(color: NoteInk.onPaper, height: 1.4)),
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
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 14, AppSpace.page, 0),
      child: Builder(builder: (context) {
        // The coach's daily note. Its paper is always cream, in both themes, so
        // its words must always be dark. They used to be `p.ink`, which is dark
        // by day and cream at night — 1.02:1 on this very paper, i.e. the note
        // was blank after sunset. The ink now comes off the paper.
        const paper = Color(0xFFF4EBDD);
        const ink = NoteInk.onPaper;
        const muted = NoteInk.mutedOnPaper;
        return StickyNote(
        color: paper,
        angle: -0.01,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CoachAvatar(size: 44, mood: mood),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nudge.title, style: context.text.titleMedium?.copyWith(color: ink, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(nudge.body, style: context.text.bodyMedium?.copyWith(color: ink, height: 1.4)),
              if (ref.watch(woopProvider).isReady) ...[
                const SizedBox(height: 6),
                Text(
                  ref.watch(woopProvider).ifThen(lang),
                  style: context.text.labelMedium?.copyWith(color: muted, fontWeight: FontWeight.w700, height: 1.35),
                ),
              ],
              if (nudge.action != null) ...[
                const SizedBox(height: 8),
                _actionChip(context, ref, nudge.action!),
              ],
            ]),
          ),
        ]),
        );
      }).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1),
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
    final start = ref.watch(weekStartDayProvider);
    final logged = daysOf(Period.week, weekStart, start: start).where((day) => HistoryRepo.onDay(d.history, day) != null).length;
    final review = logged < 2 ? null : offlineReview(d, weekStart, start: start);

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
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 18, AppSpace.page, 0),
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
                      : moodForScore(PeriodSummary.of(daysOf(Period.week, weekStart, start: start), d.history, d.role, habits: d.habits).avgPercent)),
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
              const SizedBox(height: 12),
              SizedBox(
                height: AppSpace.touch,
                child: TextButton(
                  onPressed: () => showWeeklyReviewSheet(context, weekStart),
                  style: TextButton.styleFrom(foregroundColor: coachColor),
                  child: Text(l10n.get('weeklyReviewOpen'), style: context.text.labelLarge),
                ),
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
///
/// It is the app's floating action button, and it had five real problems that
/// are fixed here:
///  1. it bobbed up and down **forever** (WCAG 2.2.2, wasted battery, and the
///     reason `pumpAndSettle` could never settle);
///  2. the only route to the quick actions was a **long press**, hinted at by
///     a Tooltip that needs a mouse — invisible on a phone, and hard for an
///     older hand; there is now a visible 48dp ⋮ button;
///  3. the washi tape painted **outside** the touch target, so the top edge of
///     the button looked tappable and was not;
///  4. a screen reader announced it **twice** (Tooltip + Semantics) and the
///     hint was hardcoded Arabic whatever the language;
///  5. in dark mode it was a bright cream patch on a dark page.
/// The word written on the coach note.
///
/// Once she has chosen a relationship, the button says that word — «صاحبتك»,
/// «أختك الكبيرة», «جدّتك» — rather than the product's own generic «المرشد».
/// It is the most visible possible proof that her answer was actually used, and
/// it costs nothing. Before she has chosen, the generic word stays.
String coachLabelFor(AppLocalizations l10n, CoachPersona persona, {required bool coachIsFemale}) {
  // Until she has actually picked, the button keeps the plain word it has
  // always had, so a fresh install is unchanged. Once she has, it carries the
  // relationship she chose — «صاحبتك», «أختك الكبيرة», «جدّتك».
  if (!persona.asked) return l10n.get('coachTitle');
  final name = l10n.get(coachNameKey(persona.person, coachIsFemale: coachIsFemale));
  return name == coachNameKey(persona.person, coachIsFemale: coachIsFemale) ? l10n.get('coachTitle') : name;
}

/// The coach's opening words to her: her dialect, her gender, her register,
/// and her kunya if she has given one.
String coachFirstWords(AppLocalizations l10n, WidgetRef ref) {
  final lang = l10n.locale.languageCode;
  if (lang != 'ar') return l10n.get('coachHello');
  final role = ref.read(userRoleProvider);
  final dialect = DialectProfile.fromCity(ref.read(cityProvider));
  final persona = ref.read(coachPersonaProvider);
  final female = role == UserRole.adultFemale;
  final kunya = persona.kunya;
  final call = (kunya != null && kunya.trim().isNotEmpty)
      ? 'يا ${kunya.trim()}'
      : addressTerm(
          person: persona.person,
          user: role,
          userIsFemale: female,
          dialect: dialect.dialect,
        );
  return '$call — ${dialect.firstGreetingAr(female: female)}';
}

class CoachButton extends ConsumerWidget {
  const CoachButton({super.key});

  /// Long-press opens quick actions (Roamies-style nudge surface):
  /// chat, log mode, +1 water, open salawat — one thumb, no menu dive.
  /// Surf the urge (Bowen & Marlatt): 90s countdown, no lecture.
  void _showUrgeTimer(BuildContext context) {
    final p = context.palette;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.card,
      // Scroll-controlled + scrollable, because a bottom sheet is otherwise
      // capped at 9/16 of the screen and a Column inside it overflows. This
      // app lets text scale to 2.0 for older eyes, so "it fits on my phone"
      // is not good enough. See _quickActions below — same reason.
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(child: _UrgeTimerSheet(palette: p)),
      ),
    );
  }

  Future<void> _quickActions(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    HapticFeedback.mediumImpact();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.card,
      // Without this the sheet is capped at 9/16 of the screen, and the four
      // quick actions plus the title overflowed it on a small phone — a
      // RenderFlex overflow, caught by test/coach_fab_test.dart. With text
      // scaled to 2.0, which this app explicitly supports for older eyes, it
      // overflowed on an ordinary phone too. Scrollable now, so it cannot
      // happen at any size or any text scale.
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: SingleChildScrollView(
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
              for (final action in coachActionsForHour(DateTime.now().hour))
                switch (action) {
                  CoachQuickAction.chat => _QuickAction(
                      emoji: '💬',
                      label: l10n.get('coachTitle'),
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CoachScreen()));
                      },
                    ),
                  CoachQuickAction.log => _QuickAction(
                      emoji: '✍️',
                      label: l10n.get('logMode'),
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const CoachScreen(initialLogMode: true),
                        ));
                      },
                    ),
                  CoachQuickAction.recovery => _QuickAction(
                      emoji: '🤲',
                      label: l10n.get('recoveryOpen'),
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        showRecoverySheet(context);
                      },
                    ),
                  CoachQuickAction.water => _QuickAction(
                      emoji: '💧',
                      label: '+1 ${l10n.get('water')}',
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        final e = ref.read(dailyEntryProvider);
                        ref.read(dailyEntryProvider.notifier).updateWaterIntake(e.waterIntake + 1 > 30 ? 30 : e.waterIntake + 1);
                        HapticFeedback.selectionClick();
                      },
                    ),
                  CoachQuickAction.urge => _QuickAction(
                      emoji: '🌊',
                      label: l10n.get('urgeTitle'),
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        _showUrgeTimer(context);
                      },
                    ),
                },
            ],
          ),
          ),
        ),
      ),
    );
  }

  /// Paper colours for the note. In the dark theme the old cream (#F4EBDD) was a
  /// bright patch glaring on a dark page — and this note sits at the bottom of
  /// the screen where it is looked at most at night. The dark pair is 11.9:1,
  /// the light one 10.5:1, both far above WCAG AA.
  static const _noteLight = Color(0xFFF4EBDD);
  static const _inkLight = NoteInk.onPaper;
  static const _noteDark = Color(0xFF2A2622);
  static const _inkDark = Color(0xFFEFE3D2);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final dark = context.isDark;
    final paper = dark ? _noteDark : _noteLight;
    final ink = dark ? _inkDark : _inkLight;
    // WCAG 2.2.2: nothing may move by itself for more than five seconds with
    // no way to stop it. The note used to bob up and down forever — which
    // cost a repaint every frame, never let `pumpAndSettle` settle in the
    // tests, and is genuinely unpleasant for anyone with a vestibular
    // disorder. Now it arrives once and then keeps still, and even the
    // arrival is skipped when the system asks for reduced motion.
    final reduceMotion = AppMotion.reduced(context);

    final note = ConstrainedBox(
      // Grandmother test: the coach note is a ≥48dp tap target with a word on
      // it — but capped, so a long persona word at 2.0 text scale on a narrow
      // phone ellipsises instead of covering the whole bottom of the page.
      constraints: BoxConstraints(
        minHeight: 48,
        minWidth: 48,
        maxWidth: (MediaQuery.sizeOf(context).width - 32).clamp(120, 300),
      ),
      child: Transform.rotate(
        angle: -0.05,
        child: Stack(
          // The tape used to be at `top: -2`, i.e. painted *outside* this
          // box: visible, but not part of the touch target, so the top edge of
          // the button looked tappable and was not. It is inside the box now.
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: StickyNote(
                color: paper,
                angle: 0,
                curl: true,
                padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 8, 10),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  // Avatar + word are decoration for a screen reader: the
                  // note's own label already says what tapping does. Only
                  // these are excluded — excluding the whole note (as before)
                  // also excluded the ⋮ button, so quick actions were
                  // unreachable with TalkBack/VoiceOver.
                  Flexible(
                    child: ExcludeSemantics(
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        CoachAvatar(size: 38, mood: moodForToday(ref)),
                        const SizedBox(width: 6),
                  // The word on the note is the relationship she picked —
                  // «صاحبتك», «أختك الكبيرة», «جدّتك» — not the product's own
                  // word "Coach". Seeing her answer on the button is what makes
                  // the question worth having asked.
                  Flexible(
                    child: Text(coachLabelFor(l10n, ref.watch(coachPersonaProvider),
                          coachIsFemale: ref.watch(coachIsFemaleProvider)),
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleLarge?.copyWith(color: ink, fontWeight: FontWeight.w700, height: 1.1)),
                  ),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 2),
                  // The quick actions used to be reachable *only* by a long
                  // press, hinted at by a Tooltip — which needs a mouse and so
                  // does not exist on a phone. For an older user a long press
                  // is both undiscoverable and physically hard, so the sheet
                  // now has a real, visible, 48dp button of its own. The long
                  // press still works, as a shortcut for whoever knows it.
                  Semantics(
                    button: true,
                    label: l10n.get('coachQuickActions'),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      onTap: () => _quickActions(context, ref),
                      child: SizedBox(
                        key: const Key('coachQuickActionsButton'),
                        width: 48,
                        height: 48,
                        child: Doodle(Icons.more_vert_rounded, size: 22, color: ink),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            const PositionedDirectional(
              top: 0,
              start: 22,
              child: WashiTape(color: Color(0xFF9FB096), width: 46, height: 14, angle: 0.06, pattern: 0),
            ),
          ],
        ),
      ),
    );

    // One semantics node for the whole note. There used to be both a Tooltip
    // and a Semantics label with the same words, so a screen reader announced
    // the coach twice — and the hint was hardcoded Arabic in every language.
    void openChat() =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CoachScreen()));
    // The semantics node carries the actions itself: before, it was a label
    // wrapped around ExcludeSemantics, so a screen reader announced a button
    // whose double-tap activate did nothing at all. explicitChildNodes keeps
    // the ⋮ quick-actions button as its own reachable node beside it.
    final tappable = Semantics(
      key: const Key('coachSemantics'),
      button: true,
      explicitChildNodes: true,
      label: '${l10n.get('coachOpenChat')} — ${l10n.get('coachLongPressHint')}',
      onTap: openChat,
      onLongPress: () => _quickActions(context, ref),
      child: TapScale(
        onTap: openChat,
        onLongPress: () => _quickActions(context, ref),
        child: note,
      ),
    );

    // First-time discovery: the ⋮ quick actions are invisible until known.
    // One small dismissible hint, shown once, never again after a tap or ✕.
    final withHint = ValueListenableBuilder<Box>(
      valueListenable: Hive.box('settings').listenable(keys: const ['coachHintSeen']),
      builder: (context, box, _) {
        if (box.get('coachHintSeen') == true) return tappable;
        void seen() => box.put('coachHintSeen', true);
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Semantics(
            button: true,
            label: l10n.get('coachLongPressHint'),
            child: InkWell(
              key: const Key('coachHintChip'),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              onTap: () {
                seen();
                _quickActions(context, ref);
              },
              child: Container(
                constraints: BoxConstraints(
                    minHeight: 48, maxWidth: (MediaQuery.sizeOf(context).width - 32).clamp(120, 320)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(AppRadius.pill)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: Text('⋮ ${l10n.get('coachLongPressHint')}',
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(color: ink, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    key: const Key('coachHintDismiss'),
                    onTap: seen,
                    child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(child: Text('✕', style: TextStyle(color: ink, fontSize: 16))),
                      ),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 6),
          tappable,
        ]);
      },
    );
    if (reduceMotion) return withHint;
    // Arrives once, then stays put for good. TweenAnimationBuilder is used
    // rather than a looping effect precisely because it animates from begin to
    // end a single time and is then completely inert — the flutter_animate
    // chain it replaced was still shifting the note seconds later, which is
    // exactly the "moving forever" problem this button was reported for.
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      child: withHint,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * 14), child: child),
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
    // A plain InkWell rather than a ListTile: the sheet paints its own opaque
    // background, and a ListTile drawn over one throws "background color or
    // ink splashes may be invisible". This also makes the row an explicit
    // ≥48dp target, which is what the grandmother test asks for.
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label, style: context.text.titleSmall?.copyWith(color: p.ink)),
              ),
            ],
          ),
        ),
      ),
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
          Text(
            coachLabelFor(l10n, ref.watch(coachPersonaProvider), coachIsFemale: ref.watch(coachIsFemaleProvider)),
            style: context.text.titleLarge,
          ),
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
          // Always visible, not buried in settings: the coach encourages
          // and organises, it does not issue fatwas. Roadmap item 8.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Text(
              l10n.get('coachDisclaimer'),
              textAlign: TextAlign.center,
              style: context.text.labelMedium?.copyWith(color: p.muted, height: 1.4),
            ),
          ),
          if (localModelsSupported && local.stage != LocalStage.ready && local.stage != LocalStage.idle) const LocalModelCard(),
          Expanded(
            child: chat.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const Center(child: CoachAvatar(size: 120, mood: CoachMood.wave, react: true)),
                      const SizedBox(height: 10),
                      // The first words the coach ever says to her, in her own
                      // dialect and in the register she picked — «نوّرتي، عاملة
                      // إيه؟» in Cairo, «يا هلا والله، شلونِش؟» in Jeddah,
                      // «مرحبا بيك، لاباس عليكِ؟» in Casablanca. It used to be
                      // one fixed sentence for everybody.
                      Text(
                        coachFirstWords(l10n, ref),
                        textAlign: TextAlign.center,
                        style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(l10n.get('coachHello'),
                          textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5)),
                      const SizedBox(height: 16),
                      for (final id in coachPresets) Padding(padding: const EdgeInsets.only(bottom: 8), child: presetChip(id)),
                      // Asked here rather than pushed at her on the dashboard:
                      // the research is unanimous that a question lands when the
                      // person has come to it themselves. Shown once, and gone
                      // for good the moment she answers or waves it past.
                      if (!ref.watch(coachPersonaProvider).asked) ...[
                        const SizedBox(height: 22),
                        const CoachPersonaPicker(),
                        const CoachPersonaSkip(),
                      ],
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
                                borderRadius: BorderRadius.circular(AppRadius.md),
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
                          ).animate(onPlay: (c) {
                            if (!AppMotion.reduced(context)) c.repeat(reverse: true);
                          }).fade(begin: 0.4, end: 1, duration: 700.ms),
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
                              borderRadius: BorderRadius.circular(AppRadius.md),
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
                    child: Semantics(
                      label: l10n.get(logMode ? 'logMode' : 'coachTitle'),
                      child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 600,
                      // Sentence capitalisation for English; Arabic is
                      // unaffected. Hint-only fields announce nothing to a
                      // screen reader once text exists, so label it too.
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: l10n.get(logMode ? 'logHint' : 'coachHint'),
                        counterText: '',
                        filled: true,
                        fillColor: p.card,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.pill)),
                      ),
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
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 0, AppSpace.page, 26),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: coachColor.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(AppRadius.md),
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
