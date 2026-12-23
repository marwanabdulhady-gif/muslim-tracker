import '../data/docs/library.dart' show newId;
import '../data/docs/plans.dart';
import '../l10n/app_localizations.dart';

/// What the user told the coach before it drafts a plan.
class PlanRequest {
  final PlanKind kind;
  final String idea;
  final String now; // where they are today, may be empty
  final int? weeks; // null = no deadline
  final int hours; // a week

  const PlanRequest({required this.kind, required this.idea, this.now = '', this.weeks, this.hours = 3});

  DateTime? dueFrom(DateTime day) => weeks == null ? null : DateTime(day.year, day.month, day.day + weeks! * 7);
}

/// Asks the model one question, answered as JSON locked to a schema.
/// Null when it couldn't answer.
typedef JsonModel = Future<Map<String, dynamic>?> Function({
  required String system,
  required String user,
  required Map<String, dynamic> schema,
  required int maxTokens,
});

typedef PlanDraft = ({String title, List<PlanStage> stages});

const maxStages = 5, maxSteps = 4;

const planOutlineSchema = <String, dynamic>{
  'type': 'object',
  'properties': {
    'title': {'type': 'string'},
    'stages': {
      'type': 'array',
      'items': {'type': 'string'},
      'minItems': 3,
      'maxItems': maxStages,
    },
  },
  'required': ['title', 'stages'],
  'additionalProperties': false,
};

const planStepsSchema = <String, dynamic>{
  'type': 'object',
  'properties': {
    'steps': {
      'type': 'array',
      'items': {'type': 'string'},
      'minItems': 2,
      'maxItems': maxSteps,
    },
  },
  'required': ['steps'],
  'additionalProperties': false,
};

String _about(PlanRequest r, bool ar) => ar
    ? '${r.kind == PlanKind.goal ? 'الهدف' : 'المشروع'}: ${r.idea}\n'
        '${r.now.isEmpty ? '' : 'وضعي دلوقتي: ${r.now}\n'}'
        '${r.weeks == null ? 'مفيش ميعاد محدد' : 'المدة: ${r.weeks} أسبوع'}، وفاضي ${r.hours} ساعات في الأسبوع.'
    : '${r.kind == PlanKind.goal ? 'Goal' : 'Project'}: ${r.idea}\n'
        '${r.now.isEmpty ? '' : 'Where I am now: ${r.now}\n'}'
        '${r.weeks == null ? 'No deadline' : 'Time: ${r.weeks} weeks'}, ${r.hours} free hours a week.';

String _outlinePrompt(PlanRequest r, bool ar) => ar
    ? 'إنت بتساعد المستخدم يخطط ${r.kind == PlanKind.goal ? 'طريق يوصله لهدفه' : 'مشروعه'}.\n'
        'قسّمه لمراحل من 3 لـ 5، مرتبة من أول ما يبدأ لحد ما ${r.kind == PlanKind.goal ? 'يوصل' : 'يخلص'}.\n'
        'stages: اسم كل مرحلة من 2 لـ 6 كلمات، خاص بالموضوع ده بالذات، من غير أرقام أو تواريخ، وما تكررش.\n'
        'title: اسم قصير للخطة. اكتب بالعامية المصرية البسيطة. رد بـ JSON بس.'
    : 'You help the user plan ${r.kind == PlanKind.goal ? 'a road to their goal' : 'their project'}.\n'
        'Split it into 3 to 5 stages, in order from the start to the end.\n'
        'stages: each a name of 2 to 6 words, specific to this topic, no numbers or dates, no repeats.\n'
        'title: a short name for the plan. Plain English. Answer with JSON only.';

String _stepsPrompt(bool ar) => ar
    ? 'إنت بتقسّم مرحلة واحدة من خطة المستخدم لخطوات صغيرة، من 2 لـ 4.\n'
        'كل خطوة تبدأ بفعل، وتتعمل في قعدة واحدة، ومن 3 لـ 10 كلمات، وواضح إمتى تبقى خلصت.\n'
        'اكتب خطوات المرحلة المطلوبة بس، وما تكررش اللي اتكتب قبل كده. من غير أرقام أو تواريخ.\n'
        'العامية المصرية البسيطة. رد بـ JSON بس.'
    : 'You split one stage of the user\'s plan into 2 to 4 small steps.\n'
        'Each step starts with a verb, fits one sitting, is 3 to 10 words, and it is clear when it is done.\n'
        'Only this stage, and don\'t repeat earlier steps. No numbering or dates.\n'
        'Plain English. Answer with JSON only.';

final _bullet = RegExp(r'^\s*(?:[-•*–]+|[\d٠-٩]+\s*[.)\-:])\s*');
final _tail = RegExp(r'[\s.,،؛;:]+$');
String _key(String s) => s.replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ').trim().toLowerCase();

/// One line of the model's text: no numbering, one line, not too long.
String cleanLine(Object? v, [int max = 90]) {
  if (v is! String) return '';
  final s = v.replaceAll(RegExp(r'\s+'), ' ').replaceFirst(_bullet, '').replaceFirst(_tail, '').trim();
  if (s.length <= max) return s;
  final cut = s.lastIndexOf(' ', max);
  return '${s.substring(0, cut > 0 ? cut : max)}…';
}

/// The lines of [raw] worth keeping: cleaned, none already in [seen].
List<String> cleanLines(Object? raw, Set<String> seen, int max) => [
      if (raw is List)
        for (final x in raw)
          if (cleanLine(x) case final s when _key(s).length > 1 && seen.add(_key(s))) s,
    ].take(max).toList();

String shortTitle(String idea) => cleanLine(idea, 50);

/// The steps of one stage, or none if the model couldn't.
Future<List<PlanStep>> draftSteps(PlanRequest r, JsonModel ask,
    {required List<PlanStage> stages, required int at, required bool ar}) async {
  final names = stages.map((s) => s.title).join(ar ? '، ' : ', ');
  final others = [for (final (i, s) in stages.indexed) if (i != at) ...s.steps.map((x) => x.text)];
  final j = await ask(
    system: _stepsPrompt(ar),
    user: '${_about(r, ar)}\n'
        '${ar ? 'مراحل الخطة' : 'Stages'}: $names\n'
        '${others.isEmpty ? '' : '${ar ? 'خطوات اتكتبت' : 'Earlier steps'}: ${others.join(ar ? '، ' : ', ')}\n'}'
        '${ar ? 'قسّم المرحلة دي بس' : 'Split only this stage'}: ${stages[at].title}',
    schema: planStepsSchema,
    maxTokens: 260,
  );
  final lines = cleanLines(j?['steps'], {for (final s in others) _key(s), for (final s in stages) _key(s.title)}, maxSteps);
  return [for (final (i, t) in lines.indexed) PlanStep(id: '${newId()}_$i', text: t)];
}

/// Drafts a plan in small questions, which suits a small model: first the
/// stages, then the steps of each. Yields after every answer, so the plan
/// fills in while the user watches. Yields nothing if the model couldn't.
Stream<PlanDraft> draftPlan(PlanRequest r, JsonModel ask, {required bool ar}) async* {
  final j = await ask(system: _outlinePrompt(r, ar), user: _about(r, ar), schema: planOutlineSchema, maxTokens: 260);
  final names = cleanLines(j?['stages'], {}, maxStages);
  if (names.length < 2) return;
  final title = cleanLine(j?['title'], 50);
  var draft = (
    title: title.isEmpty ? shortTitle(r.idea) : title,
    stages: [for (final (i, n) in names.indexed) PlanStage(id: '${newId()}_g$i', title: n)],
  );
  yield draft;
  for (var i = 0; i < names.length; i++) {
    final steps = await draftSteps(r, ask, stages: draft.stages, at: i, ar: ar);
    draft = (
      title: draft.title,
      stages: [for (final (k, s) in draft.stages.indexed) k == i ? s.copyWith(steps: steps) : s],
    );
    yield draft;
  }
}

/// A general plan to fill in, when there is no model on the phone.
PlanDraft templatePlan(PlanRequest r, AppLocalizations l10n) {
  final k = r.kind.name;
  return (
    title: shortTitle(r.idea),
    stages: [
      for (var g = 1; g <= 4; g++)
        PlanStage(id: '${newId()}_g$g', title: l10n.get('plT_${k}_$g'), steps: [
          for (var s = 1; s <= 2; s++) PlanStep(id: '${newId()}_$g$s', text: l10n.get('plT_${k}_${g}_$s')),
        ]),
    ],
  );
}

/// Whether [modelId] writes good plans in Arabic. Tried on the same four
/// ideas (2026-12-22): Gemma 4 E2B gave specific, ordered steps; Nile-Chat 4B
/// and NileChat 3B repeated themselves and stayed vague.
bool plansWell(String modelId) => modelId.startsWith('gemma4');

/// True when a question to the coach is really a project or a goal.
bool soundsLikePlan(String q) {
  final t = q.toLowerCase();
  return const ['مشروع', 'هدف', 'خطة', 'خطه', 'رود ماب', 'road map', 'roadmap', 'project', 'goal', 'breakdown', 'a plan'].any(t.contains);
}
