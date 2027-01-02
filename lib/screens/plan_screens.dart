import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/docs/library.dart' show newId;
import '../data/docs/plans.dart';
import '../data/docs/synced_doc.dart';
import '../l10n/app_localizations.dart';
import '../logic/plan_draft.dart';
import '../providers/app_providers.dart';
import '../services/local_coach.dart';
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/ai/ai_widgets.dart' show CoachAvatar, coachColor;
import '../widgets/illustrations/figures.dart' show CoachMood;
import '../widgets/journal/doodle_icons.dart';
import '../widgets/journal/ink_text.dart';
import '../widgets/journal/page_header.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/inputs.dart';
import '../widgets/ui/motion.dart';
import '../widgets/plans/plan_pages.dart';
import '../widgets/ui/paper_button.dart';

void openPlans(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlansScreen()));

/// [hold]: the new plan is taken in hand at once, if there's a pot for it.
void openPlanMaker(BuildContext context, {String idea = '', bool hold = false}) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlanMakerScreen(idea: idea, hold: hold)));

/// Puts a step on today's to-do list, whichever day is open. False if it's gone.
bool sendStepToToday(WidgetRef ref, String planId, String stepId) {
  final plans = ref.read(plansProvider.notifier);
  final step = plans.byId(planId)?.steps.where((s) => s.id == stepId).firstOrNull;
  if (step == null) return false;
  final now = DateTime.now();
  if (!DateUtils.isSameDay(ref.read(currentDateProvider), now)) ref.read(currentDateProvider.notifier).state = now;
  plans.markSent(planId, stepId, dayKey(now));
  ref.read(dailyEntryProvider.notifier).updateRoleTask(step.text, step.done);
  return true;
}

/// Notebook page with a back button, shared by the three plan pages.
class _PlanPage extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;
  const _PlanPage({required this.title, required this.children, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.paper,
      body: PaperBackground(
        spacing: 30,
        margin: false,
        child: Column(children: [
          const CoverStrip(),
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
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.headlineSmall),
                  if (subtitle != null) Text(subtitle!, style: context.text.bodyMedium?.copyWith(color: p.muted)),
                ]),
              ),
            ]),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpace.page, 12, AppSpace.page, 32),
                children: children,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  final double value;
  const _Bar(this.value);

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: value,
          minHeight: 7,
          color: coachColor,
          backgroundColor: context.palette.border.withValues(alpha: 0.5),
        ),
      );
}

// ---------------------------------------------------------------- list

/// «خططي» as a page of its own, for where there is no notebook under it.
class PlansScreen extends ConsumerWidget {
  const PlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    void to(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    return _PlanPage(
      title: l10n.get('plTitle'),
      subtitle: l10n.get('plSub'),
      children: [PlansHome(onPlan: (id) => to(PlanScreen(id)), onDrawer: () => to(const PlanDrawerScreen()))],
    );
  }
}

class PlanDrawerScreen extends StatelessWidget {
  const PlanDrawerScreen({super.key});

  @override
  Widget build(BuildContext context) => _PlanPage(
        title: AppLocalizations.of(context).get('ppDrawer'),
        children: [DrawerPapers(onPlan: (id) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PlanScreen(id))))],
      );
}

// ---------------------------------------------------------------- one plan

class PlanScreen extends ConsumerWidget {
  final String id;
  const PlanScreen(this.id, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(plansProvider).where((x) => x.id == id).firstOrNull;
    return _PlanPage(title: plan?.title ?? '', children: [if (plan != null) PlanPapers(id, named: false)]);
  }
}

// ---------------------------------------------------------------- maker

/// A few questions, a draft the user can change, then save.
class PlanMakerScreen extends ConsumerStatefulWidget {
  final String idea;
  final bool hold;
  const PlanMakerScreen({super.key, this.idea = '', this.hold = false});

  @override
  ConsumerState<PlanMakerScreen> createState() => _PlanMakerScreenState();
}

class _PlanMakerScreenState extends ConsumerState<PlanMakerScreen> {
  late final _idea = TextEditingController(text: widget.idea);
  final _now = TextEditingController();
  late var _kind = widget.idea.contains('هدف') || widget.idea.toLowerCase().contains('goal') ? PlanKind.goal : PlanKind.project;
  int _weeks = 13, _hours = 3;

  PlanRequest? _request; // set once the coach was asked
  PlanDraft? _draft;
  String _noteKey = 'plReview';
  bool _busy = false;
  int? _busyStage;
  int _run = 0; // a newer draft drops the answers of an older one

  LocalCoachNotifier? _local;
  bool _opened = false; // this page loaded the model, so it frees it

  @override
  void initState() {
    super.initState();
    if (!localModelsSupported) return;
    final local = ref.read(localCoachProvider.notifier);
    _local = local;
    if (local.inUse) return; // the coach page is under this one
    _opened = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) local.open();
    });
  }

  @override
  void dispose() {
    _run++;
    _idea.dispose();
    _now.dispose();
    final local = _local;
    if (local != null) {
      if (_busy || _busyStage != null) local.stop();
      if (_opened) unawaited(local.release());
    }
    super.dispose();
  }

  bool get _ar => AppLocalizations.of(context).isRtl;

  /// True when a model is on the phone and ready, waiting for it to load.
  Future<bool> _modelReady() async {
    final local = _local;
    if (local == null) return false;
    for (var i = 0; i < 480; i++) {
      if (!mounted) return false;
      switch (ref.read(localCoachProvider).stage) {
        case LocalStage.ready:
          return true;
        case LocalStage.loading || LocalStage.idle:
          await Future<void>.delayed(const Duration(milliseconds: 250));
        case _:
          return false;
      }
    }
    return false;
  }

  Future<void> _go() async {
    final idea = _idea.text.trim();
    if (idea.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    final l10n = AppLocalizations.of(context);
    final ar = _ar;
    final run = ++_run;
    final r = PlanRequest(kind: _kind, idea: idea, now: _now.text.trim(), weeks: _weeks == 0 ? null : _weeks, hours: _hours);
    setState(() {
      _request = r;
      _draft = null;
      _busy = true;
      _noteKey = 'plReview';
    });
    final hasModel = await _modelReady();
    if (!mounted || run != _run) return;
    if (hasModel) {
      await for (final d in draftPlan(r, _local!.askJson, ar: ar)) {
        if (!mounted || run != _run) return;
        PaperSounds.play(PaperSound.write);
        setState(() => _draft = d);
      }
    }
    if (!mounted || run != _run) return;
    setState(() {
      if (_draft == null || _draft!.stages.every((s) => s.steps.isEmpty)) {
        _draft = templatePlan(r, l10n);
        _noteKey = hasModel ? 'plFailed' : 'plTemplate';
      }
      _busy = false;
    });
    HapticFeedback.selectionClick();
  }

  /// Back to the questions, with the answers kept.
  void _back() {
    if (_busy) _local?.stop();
    _run++;
    setState(() {
      _request = null;
      _draft = null;
      _busy = false;
      _busyStage = null;
    });
  }

  Future<void> _retry(int at) async {
    final d = _draft;
    if (d == null || _busyStage != null) return;
    final run = _run;
    setState(() => _busyStage = at);
    final id = d.stages[at].id;
    final steps = await draftSteps(_request!, _local!.askJson, stages: d.stages, at: at, ar: _ar);
    if (!mounted || run != _run) return;
    setState(() => _busyStage = null);
    if (steps.isNotEmpty) _stage(id, (s) => s.copyWith(steps: steps));
  }

  void _set({String? title, List<PlanStage>? stages}) =>
      setState(() => _draft = (title: title ?? _draft!.title, stages: stages ?? _draft!.stages));

  void _stage(String id, PlanStage? Function(PlanStage) change) => _set(stages: [
        for (final s in _draft!.stages)
          if (s.id != id) s else if (change(s) case final changed?) changed,
      ]);

  Future<String?> _edit(String text) => showDialog<String>(context: context, builder: (_) => _EditDialog(text));

  void _save() {
    final d = _draft!;
    final now = DateTime.now();
    final due = _request!.dueFrom(now);
    // A stage nobody split is one step by itself.
    final stages = [
      for (final s in d.stages) s.steps.isEmpty ? s.copyWith(steps: [PlanStep(id: '${s.id}_0', text: s.title)]) : s,
    ];
    if (stages.isEmpty) return;
    final plan = Plan(id: newId(), kind: _request!.kind, title: d.title, createdAt: now, due: due, stages: spreadDates(stages, now, due));
    final plans = ref.read(plansProvider.notifier)..add(plan);
    if (widget.hold) plans.hold(plan.id, dayKey(now));
    PaperSounds.play(PaperSound.check);
    HapticFeedback.mediumImpact();
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => PlanScreen(plan.id)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _PlanPage(
      title: l10n.get('plNew'),
      children: _request == null ? _questions(l10n) : _review(l10n),
    );
  }

  Widget _choices<T>(List<(T, String)> options, T selected, ValueChanged<T> pick) => Wrap(spacing: 8, runSpacing: 4, children: [
        for (final (v, label) in options)
          ChoiceChip(
            label: InkText(label),
            selected: v == selected,
            selectedColor: coachColor.withValues(alpha: 0.18),
            onSelected: (_) {
              PaperSounds.play(PaperSound.rustle);
              setState(() => pick(v));
            },
          ),
      ]);

  List<Widget> _questions(AppLocalizations l10n) {
    final p = context.palette;
    final goal = _kind == PlanKind.goal;
    Widget ask(String key) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 6),
          child: Text(l10n.get(key), style: context.text.titleMedium?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
        );
    Widget box(TextEditingController c, String hint, int lines) => TextField(
          controller: c,
          minLines: lines,
          maxLines: 4,
          maxLength: 300,
          decoration: InputDecoration(
            hintText: l10n.get(hint),
            counterText: '',
            filled: true,
            fillColor: p.card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
          ),
        );
    return [
      Row(children: [
        const CoachAvatar(size: 56, mood: CoachMood.happy, react: true),
        const SizedBox(width: 10),
        Expanded(
          child: _choices(
            [(PlanKind.project, '🧩 ${l10n.get('plProject')}'), (PlanKind.goal, '🎯 ${l10n.get('plGoal')}')],
            _kind,
            (v) => _kind = v,
          ),
        ),
      ]),
      ask(goal ? 'plAskGoal' : 'plAskProject'),
      box(_idea, goal ? 'plHintGoal' : 'plHintProject', 2),
      ask('plAskNow'),
      box(_now, 'plHintNow', 1),
      ask('plAskWhen'),
      _choices([for (final w in const [4, 13, 26, 52, 0]) (w, l10n.get('plWeeks$w'))], _weeks, (v) => _weeks = v),
      ask('plAskHours'),
      _choices([
        (1, l10n.get('plHour1')),
        for (final h in const [3, 5]) (h, l10n.fmt('plHours', {'n': h})),
        (10, l10n.get('plHoursMore')),
      ], _hours, (v) => _hours = v),
      const SizedBox(height: 24),
      Center(child: PaperButton(label: l10n.get('plGo'), color: coachColor, filled: true, onTap: _go)),
    ];
  }

  List<Widget> _review(AppLocalizations l10n) {
    final p = context.palette;
    final d = _draft;
    final canRetry = _noteKey == 'plReview' && !_busy;
    return [
      Row(children: [
        CoachAvatar(size: 56, mood: _busy ? CoachMood.think : CoachMood.happy),
        const SizedBox(width: 10),
        Expanded(
          child: Text(l10n.get(_busy ? 'plDrafting' : _noteKey), style: context.text.bodyLarge?.copyWith(color: p.ink, height: 1.45)),
        ),
      ]),
      if (canRetry && _ar && !plansWell(_local!.model.id))
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: InkText('💡 ${l10n.get('plBetter')}', style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.4)),
        ),
      const SizedBox(height: 14),
      if (d == null) const _Bar(0),
      if (d != null) ...[
        _EditLine(
          text: d.title,
          style: context.text.titleLarge?.copyWith(color: p.ink, fontWeight: FontWeight.w800),
          onEdit: _busy ? null : () async => _rename(await _edit(d.title), (t) => _set(title: t)),
        ),
        const SizedBox(height: 14),
        for (final (i, g) in d.stages.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: SketchBorder(
              color: coachColor,
              seed: 40 + i,
              fill: p.card,
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _EditLine(
                  text: '${i + 1}. ${g.title}',
                  style: context.text.titleMedium?.copyWith(color: coachColor, fontWeight: FontWeight.w800),
                  onEdit: _busy ? null : () async => _rename(await _edit(g.title), (t) => _stage(g.id, (s) => s.copyWith(title: t))),
                  onDelete: _busy ? null : () => _stage(g.id, (_) => null),
                ),
                if (g.steps.isEmpty && (_busy || _busyStage == i))
                  Padding(padding: const EdgeInsets.all(8), child: Text('…', style: TextStyle(color: p.muted))),
                for (final s in g.steps)
                  _EditLine(
                    text: '• ${s.text}',
                    style: context.text.bodyLarge?.copyWith(color: p.ink, height: 1.4),
                    onEdit: _busy
                        ? null
                        : () async => _rename(
                            await _edit(s.text),
                            (t) => _stage(g.id, (x) => x.copyWith(steps: [for (final y in x.steps) y.id == s.id ? y.copyWith(text: t) : y]))),
                    onDelete: _busy ? null : () => _stage(g.id, (x) => x.copyWith(steps: [for (final y in x.steps) if (y.id != s.id) y])),
                  ),
                if (!_busy) ...[
                  const SizedBox(height: 4),
                  AddItemField(
                    hint: l10n.get('plAddStep'),
                    color: coachColor,
                    onSubmitted: (t) => _stage(g.id, (x) => x.copyWith(steps: [...x.steps, PlanStep(id: newId(), text: t)])),
                  ),
                  if (canRetry)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: _busyStage != null ? null : () => _retry(i),
                        child: Text(l10n.get(_busyStage == i ? 'plDrafting' : 'plRetry')),
                      ),
                    ),
                ],
              ]),
            ),
          ),
        if (!_busy) ...[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => _set(stages: [...d.stages, PlanStage(id: newId(), title: l10n.get('plStage'))]),
              child: Text('+ ${l10n.get('plAddStage')}'),
            ),
          ),
          const SizedBox(height: 10),
          Center(child: PaperButton(label: l10n.get('plSave'), color: coachColor, filled: true, onTap: _save)),
        ],
      ],
      Center(child: TextButton(onPressed: _back, child: Text(l10n.get('plBack')))),
    ];
  }

  void _rename(String? text, void Function(String) apply) {
    final t = text?.trim() ?? '';
    if (mounted && _draft != null && t.isNotEmpty) apply(t);
  }
}

/// A line of the draft: tap to change it, × to drop it.
class _EditLine extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  const _EditLine({required this.text, this.style, this.onEdit, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(children: [
      Expanded(
        child: InkWell(
          onTap: onEdit,
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(text, style: style)),
        ),
      ),
      if (onDelete != null)
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: AppLocalizations.of(context).get('delete'),
          icon: Doodle(Icons.close_rounded, size: 18, color: p.muted),
          onPressed: onDelete,
        ),
    ]);
  }
}

class _EditDialog extends StatefulWidget {
  final String text;
  const _EditDialog(this.text);

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _c = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.get('plRename')),
      content: TextField(controller: _c, autofocus: true, minLines: 1, maxLines: 4, maxLength: 120),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.get('cancel'))),
        TextButton(onPressed: () => Navigator.pop(context, _c.text), child: Text(l10n.get('save'))),
      ],
    );
  }
}
