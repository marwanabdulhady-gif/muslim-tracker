import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:llamadart/llamadart.dart';

import '../l10n/app_localizations.dart';
import '../logic/bank_sms.dart';
import '../logic/day_log.dart';
import '../logic/day_score.dart';
import '../logic/insights.dart';
import '../logic/offline_coach.dart';

/// This build answers typed questions with a model that runs on the phone.
/// (The main app uses the cloud coach for that instead.)
const kLocalCoach = true;

/// The models the offline coach can run (GGUF, downloaded once from
/// Hugging Face, then fully offline).
class LocalModelInfo {
  final String id, name, uri;
  final double gb; // 0 = unknown (a model the user added)
  final String noteKey; // '' for a model the user added
  const LocalModelInfo(this.id, this.name, this.uri, this.gb, this.noteKey);

  bool get custom => noteKey.isEmpty;
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'uri': uri};
  static LocalModelInfo fromJson(Map m) => LocalModelInfo('${m['id']}', '${m['name']}', '${m['uri']}', 0, '');
}

/// Turns a Hugging Face page/download link, an `hf://` path or a direct
/// `.gguf` link into a model the coach can download. Null if it isn't one.
LocalModelInfo? parseModelLink(String raw) {
  final t = raw.trim();
  if (t.isEmpty || !t.toLowerCase().contains('.gguf')) return null;
  String? uri;
  if (t.startsWith('hf://')) {
    uri = t;
  } else {
    final u = Uri.tryParse(t);
    if (u == null || (u.scheme != 'https' && u.scheme != 'http') || u.host.isEmpty) return null;
    final seg = u.pathSegments.where((x) => x.isNotEmpty).toList();
    // huggingface.co/<owner>/<repo>/(blob|resolve)/<rev>/<file...>
    if (u.host == 'huggingface.co' && seg.length >= 5 && (seg[2] == 'blob' || seg[2] == 'resolve')) {
      uri = 'hf://${seg[0]}/${seg[1]}/${seg.sublist(4).join('/')}';
    } else if (u.scheme == 'https') {
      uri = u.replace(query: u.query.isEmpty ? null : u.query).toString();
    }
  }
  if (uri == null) return null;
  final file = uri.split('/').last.split('?').first;
  if (!file.toLowerCase().endsWith('.gguf')) return null;
  final name = file.substring(0, file.length - 5);
  return LocalModelInfo('c_${uri.hashCode.toUnsigned(32).toRadixString(16)}', name, uri, 0, '');
}

const localModels = [
  // Egyptian Arabic, trained for it (MBZUAI-Paris, on Gemma 3 4B).
  LocalModelInfo('nile4b', 'Nile-Chat 4B', 'hf://mradermacher/Nile-Chat-4B-GGUF/Nile-Chat-4B.Q4_K_M.gguf', 2.5, 'lcNoteNile'),
  // Egyptian + Arabizi chat on Qwen 2.5 3B (UBC-NLP): lighter, follows formats well.
  LocalModelInfo('nile3b', 'NileChat 3B', 'hf://DevQuasar/UBC-NLP.NileChat-3B-GGUF/UBC-NLP.NileChat-3B.Q4_K_M.gguf', 2.1, 'lcNoteNile3'),
  // Google's newer Gemma 4 (2B effective): smarter in general, less Egyptian.
  LocalModelInfo('gemma4e2b', 'Gemma 4 E2B', 'hf://unsloth/gemma-4-E2B-it-GGUF/gemma-4-E2B-it-Q4_K_M.gguf', 3.1, 'lcNoteGemma'),
  LocalModelInfo('gemma4e4b', 'Gemma 4 E4B', 'hf://unsloth/gemma-4-E4B-it-GGUF/gemma-4-E4B-it-Q4_K_M.gguf', 5.0, 'lcNoteGemma4'),
];

/// Built-in models plus the ones the user added.
List<LocalModelInfo> allLocalModels() {
  try {
    final raw = Hive.box('settings').get('localCustomModels') as List?;
    return [...localModels, for (final m in raw ?? const []) LocalModelInfo.fromJson(m as Map)];
  } catch (_) {
    return localModels;
  }
}

LocalModelInfo localModelById(String? id) => allLocalModels().firstWhere((m) => m.id == id, orElse: () => localModels.first);

enum LocalStage { idle, absent, downloading, loading, ready, error }

class LocalCoachState {
  final LocalStage stage;
  final double? fraction; // download progress, null = unknown
  final String? error;
  final bool generating;

  const LocalCoachState(this.stage, {this.fraction, this.error, this.generating = false});

  bool get installed => stage == LocalStage.ready || stage == LocalStage.loading || stage == LocalStage.idle;
  LocalCoachState copy({LocalStage? stage, double? fraction, String? error, bool? generating}) =>
      LocalCoachState(stage ?? this.stage, fraction: fraction ?? this.fraction, error: error, generating: generating ?? this.generating);
}

/// Downloads, loads and runs the on-device coach. The model is loaded only
/// while the coach page is open ([release] frees its memory).
class LocalCoachNotifier extends StateNotifier<LocalCoachState> {
  LocalCoachNotifier() : super(const LocalCoachState(LocalStage.idle));

  LlamaEngine? _engine;
  ModelDownloadCancelToken? _cancel;

  /// The model picked in this build (saved on the phone).
  LocalModelInfo get model {
    try {
      return localModelById(Hive.box('settings').get('localModel') as String?);
    } catch (_) {
      return localModels.first;
    }
  }

  ModelSource get _source => ModelSource.parse(model.uri);

  /// Switches model: frees the current one and checks the new one.
  Future<void> choose(String id) async {
    if (id == model.id) return;
    await release();
    try {
      await Hive.box('settings').put('localModel', id);
    } catch (_) {}
    state = const LocalCoachState(LocalStage.idle);
    await open();
  }

  LlamaEngine get _e => _engine ??= LlamaEngine(LlamaBackend());

  /// Checks whether the model is on the phone and, if so, loads it.
  Future<void> open() async {
    if (state.stage == LocalStage.ready || state.stage == LocalStage.downloading || state.stage == LocalStage.loading) return;
    try {
      await _e.modelDownloadManager.ensureModel(_source, options: ModelLoadOptions(cachePolicy: ModelCachePolicy.cacheOnly));
    } catch (_) {
      if (mounted) state = const LocalCoachState(LocalStage.absent);
      return;
    }
    await _load();
  }

  /// Downloads the model (resumes a partial download) and loads it.
  Future<void> download() async {
    if (state.stage == LocalStage.downloading) return;
    state = const LocalCoachState(LocalStage.downloading, fraction: 0);
    await _load(downloading: true);
  }

  Future<void> _load({bool downloading = false}) async {
    if (!downloading) state = const LocalCoachState(LocalStage.loading);
    _cancel = ModelDownloadCancelToken();
    try {
      await _e.setModel(
        LlamaModel(_source),
        params: const ModelParams(contextSize: 2048),
        download: ModelLoadOptions(cancelToken: _cancel),
        onProgress: (p) {
          if (!mounted) return;
          final f = p.fraction;
          state = (f != null && f >= 0.999) ? const LocalCoachState(LocalStage.loading) : LocalCoachState(LocalStage.downloading, fraction: f);
        },
      );
      if (mounted) state = const LocalCoachState(LocalStage.ready);
    } catch (e) {
      if (!mounted) return;
      state = (_cancel?.isCancelled ?? false) ? const LocalCoachState(LocalStage.absent) : LocalCoachState(LocalStage.error, error: '$e');
    }
  }

  void cancelDownload() => _cancel?.cancel();

  /// Frees the model's memory (the file stays on the phone).
  Future<void> release() async {
    _cancel?.cancel();
    final e = _engine;
    _engine = null;
    if (e != null) {
      e.cancelGeneration();
      await e.dispose();
    }
    if (mounted && state.stage != LocalStage.absent) state = const LocalCoachState(LocalStage.idle);
  }

  ModelDownloadManager get _files => _engine?.modelDownloadManager ?? DefaultModelDownloadManager();

  /// Whether [m]'s file is on the phone, and its size in bytes.
  Future<int?> downloadedBytes(LocalModelInfo m) async {
    try {
      final e = await _files.ensureModel(ModelSource.parse(m.uri), options: ModelLoadOptions(cachePolicy: ModelCachePolicy.cacheOnly));
      return e.bytes ?? 1;
    } catch (_) {
      return null;
    }
  }

  /// Deletes a model's file from the phone (the current one by default).
  Future<void> remove([LocalModelInfo? which]) async {
    final m = which ?? model;
    final current = m.id == model.id;
    if (current) await release();
    try {
      final entry = await _files.ensureModel(ModelSource.parse(m.uri), options: ModelLoadOptions(cachePolicy: ModelCachePolicy.cacheOnly));
      await _files.remove(entry.cacheKey);
    } catch (_) {}
    if (mounted && current) state = const LocalCoachState(LocalStage.absent);
  }

  /// Adds a model from a link; returns it, or null if the link isn't a GGUF.
  Future<LocalModelInfo?> addCustom(String link) async {
    final m = parseModelLink(link);
    if (m == null) return null;
    final box = Hive.box('settings');
    final list = [for (final x in (box.get('localCustomModels') as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    if (!list.any((x) => x['id'] == m.id) && !localModels.any((x) => x.uri == m.uri)) {
      list.add(m.toJson());
      await box.put('localCustomModels', list);
    }
    return m;
  }

  /// Removes a model the user added (and its file).
  Future<void> forget(LocalModelInfo m) async {
    if (!m.custom) return;
    await remove(m);
    final box = Hive.box('settings');
    final list = [
      for (final x in (box.get('localCustomModels') as List? ?? const []))
        if ((x as Map)['id'] != m.id) Map<String, dynamic>.from(x),
    ];
    await box.put('localCustomModels', list);
    if (model.id == m.id) await choose(localModels.first.id);
  }

  /// Streams the coach's answer, word by word.
  Stream<String> ask({required String system, required List<Map<String, dynamic>> chat}) async* {
    final e = _engine;
    if (e == null || state.stage != LocalStage.ready) throw StateError('not ready');
    state = state.copy(generating: true);
    final messages = <LlamaChatMessage>[
      LlamaChatMessage.fromText(role: LlamaChatRole.system, text: system),
      for (final m in chat)
        LlamaChatMessage.fromText(role: m['role'] == 'user' ? LlamaChatRole.user : LlamaChatRole.assistant, text: '${m['content']}'),
    ];
    try {
      await for (final c in e.create(
        messages,
        params: const GenerationParams(maxTokens: 260, temp: 0.6, topP: 0.9, penalty: 1.12),
        enableThinking: false,
      )) {
        if (c.text.isNotEmpty) yield c.text;
      }
    } finally {
      if (mounted) state = state.copy(generating: false);
    }
  }

  void stop() => _engine?.cancelGeneration();

  /// The harness, log mode: turns "صليت العصر ودفعت 10 ريال…" into a
  /// [DayLog] (JSON locked to [dayLogSchema]). Nothing is saved here.
  Future<DayLog?> extractLog(String text) async {
    final e = _engine;
    if (e == null || state.stage != LocalStage.ready) return null;
    state = state.copy(generating: true);
    try {
      final raw = await e
          .create(
            [
              LlamaChatMessage.fromText(role: LlamaChatRole.system, text: dayLogPrompt),
              LlamaChatMessage.fromText(role: LlamaChatRole.user, text: text),
            ],
            params: const GenerationParams(maxTokens: 450, temp: 0),
            responseFormat: const {
              'type': 'json_schema',
              'json_schema': {'name': 'day_log', 'schema': dayLogSchema},
            },
            enableThinking: false,
          )
          .text();
      return DayLog.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    } finally {
      if (mounted) state = state.copy(generating: false);
    }
  }

  /// Bank messages the fixed rules couldn't read: the model pulls out the
  /// spending (JSON locked to [bankSmsSchema]). Loads the model if needed and
  /// frees it again afterwards. At most [max] messages, on the phone only.
  Future<List<BankTxn>> readSms(List<SmsMessage> messages, {int max = 12}) async {
    final wasReady = state.stage == LocalStage.ready;
    if (!wasReady) await open();
    final e = _engine;
    if (e == null || state.stage != LocalStage.ready) return const [];
    final out = <BankTxn>[];
    try {
      for (final m in messages.take(max)) {
        try {
          final raw = await e
              .create(
                [
                  LlamaChatMessage.fromText(role: LlamaChatRole.system, text: bankSmsPrompt),
                  LlamaChatMessage.fromText(role: LlamaChatRole.user, text: m.body),
                ],
                params: const GenerationParams(maxTokens: 120, temp: 0),
                responseFormat: const {
                  'type': 'json_schema',
                  'json_schema': {'name': 'bank_sms', 'schema': bankSmsSchema},
                },
                enableThinking: false,
              )
              .text();
          final t = bankTxnFromModel(jsonDecode(raw) as Map<String, dynamic>, m);
          if (t != null) out.add(t);
        } catch (_) {}
      }
    } finally {
      if (!wasReady) await release();
    }
    return out;
  }

  /// The harness: after answering, the model picks one app action for the
  /// question, as JSON constrained to a schema (it can't invent other ones).
  Future<CoachAction?> pickAction(String question, String reply, AppLocalizations l10n) async {
    final e = _engine;
    if (e == null || state.stage != LocalStage.ready) return null;
    try {
      final raw = await e
          .create(
            [
              LlamaChatMessage.fromText(role: LlamaChatRole.system, text: localActionPrompt),
              LlamaChatMessage.fromText(role: LlamaChatRole.user, text: 'سؤال المستخدم: $question\nرد المرشد: $reply'),
            ],
            params: const GenerationParams(maxTokens: 60, temp: 0),
            responseFormat: const {
              'type': 'json_schema',
              'json_schema': {'name': 'action', 'schema': localActionSchema},
            },
            enableThinking: false,
          )
          .text();
      return actionFromJson(jsonDecode(raw) as Map<String, dynamic>, l10n);
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    unawaited(release());
    super.dispose();
  }
}

final localCoachProvider = StateNotifierProvider<LocalCoachNotifier, LocalCoachState>((ref) => LocalCoachNotifier());

// ---------------------------------------------------------------- prompt

/// The coach's instructions plus a short, plain summary of the user's own
/// numbers (a small model does better with short text than with JSON).
String localSystemPrompt(CoachData d) {
  final ar = d.l10n.locale.languageCode != 'en';
  final s = d.last7;
  final e = d.todayEntry;
  final fardToday = e == null ? 0 : fardPrayers.where((k) => e.prayerStatus[k]?.fard == true).length;
  final ins = d.insights.take(2).map((i) {
    final args = {...i.args};
    if (args['p'] is String) args['p'] = d.t(args['p'] as String);
    return d.l10n.fmt(i.key, args);
  }).join(' ');
  if (!ar) {
    return '''You are "the Coach" in Muslim Leader, a journal app where a Muslim tracks prayers, Quran, water, exercise, tasks, family and mood.
Answer in warm, simple English, 2-5 short sentences. Encourage, never blame. Suggest one small concrete step.
Never quote hadith or Quran verses (the app adds verified ones). No religious rulings: kindly suggest asking a scholar. No medical advice.
If the user talks about self-harm or a crisis, answer with care and urge them to talk to someone they trust and to call local emergency help.
The user's numbers: last 7 days ${s.avgPercent}% on average, ${s.fardDone} of ${s.fardPossible} fard prayers, ${s.quranPages} Quran pages. Today: $fardToday of 5 prayers, water ${e?.waterIntake ?? 0} glasses, task: ${e?.mainTask.trim().isNotEmpty == true ? e!.mainTask : 'none yet'}. $ins''';
  }
  return '''إنت «المرشد» جوه تطبيق «القائد المسلم»، دفتر يومي بيتابع فيه المسلم صلاته وقرآنه ومياهه ورياضته ومهامه وأهله ومزاجه.
رد بالعامية المصرية، بأسلوب أخ كبير طيب، في 2 لـ 5 جمل قصيرة. شجّع وما تلومش وما تقارنش. اقترح خطوة صغيرة واحدة واضحة.
ممنوع تكتب أحاديث أو آيات خالص (التطبيق بيضيف الموثّق منها). ما تفتيش في حلال وحرام، قول بلطف يسأل شيخ. ما تديش نصايح طبية.
لو الكلام فيه أذية للنفس أو أزمة كبيرة، رد بحنية وانصحه يكلّم حد بيثق فيه دلوقتي ويتصل بالطوارئ.
أرقام المستخدم: آخر 7 أيام متوسطه ${s.avgPercent}%، صلّى ${s.fardDone} من ${s.fardPossible} فرض، وقرا ${s.quranPages} صفحة قرآن. النهارده: $fardToday من 5 صلوات، ${e?.waterIntake ?? 0} كوبايات مياه، والمهمة: ${e?.mainTask.trim().isNotEmpty == true ? e!.mainTask : 'لسه ما اتحددتش'}. $ins''';
}

final _quoted = RegExp(r'«[^»]*»|﴿[^﴾]*﴾');

/// Removes any hadith/verse the model wrote that isn't in the verified list.
String cleanLocalReply(String text) {
  final verified = coachQuotes.join(' ');
  return text
      .replaceAllMapped(_quoted, (m) => verified.contains(m[0]!) ? m[0]! : '')
      .replaceAll(RegExp(r'\(\s*(رواه|متفق)[^)]*\)'), '')
      .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
      .trim();
}

/// Buttons that fit what was asked, picked on the phone from keywords.
List<CoachAction> localActionsFor(String question, AppLocalizations l10n) {
  final q = question.toLowerCase();
  bool has(List<String> words) => words.any(q.contains);
  return [
    if (has(['قرآن', 'قران', 'ورد', 'مصحف', 'quran'])) CoachAction('open_section', l10n.get('insActOpenQuran'), 'quran'),
    if (has(['فجر', 'صلا', 'صلي', 'prayer', 'fajr'])) CoachAction('enable_reminder', l10n.get('insActRemindMe'), 'prayers'),
    if (has(['مية', 'مياه', 'مايه', 'اشرب', 'water'])) CoachAction('enable_reminder', l10n.get('insActWaterNudges'), 'water'),
    if (has(['رياض', 'مشي', 'تمرين', 'جيم', 'وزن', 'exercise', 'walk', 'gym'])) CoachAction('start_plan', l10n.get('lcStartWalk'), 'walk21'),
    if (has(['مهم', 'شغل', 'مذاكر', 'تركيز', 'task', 'work', 'study', 'focus'])) CoachAction('open_section', l10n.get('ocSetTask'), 'tasks'),
    if (has(['أهل', 'اهل', 'قراي', 'أمي', 'امي', 'أبويا', 'ابويا', 'family'])) CoachAction('open_section', l10n.get('ocOpenFamily'), 'parents'),
    if (has(['مضايق', 'زعلان', 'حزين', 'تعبان', 'مخنوق', 'sad', 'down', 'tired'])) CoachAction('open_section', l10n.get('moodTracker'), 'mood'),
  ].take(2).toList();
}

/// True when the question sounds like the user is having a hard time.
bool soundsDown(String q) => ['مضايق', 'زعلان', 'حزين', 'تعبان', 'مخنوق', 'مضغوط', 'sad', 'down', 'tired', 'stress'].any(q.toLowerCase().contains);

// ---------------------------------------------------------------- harness

const localActionIds = ['none', 'add_todo', 'open_quran', 'remind_prayers', 'remind_water', 'start_walk', 'set_task', 'open_family', 'open_mood'];

const localActionSchema = {
  'type': 'object',
  'properties': {
    'action': {'type': 'string', 'enum': localActionIds},
    'todo': {'type': 'string'},
  },
  'required': ['action', 'todo'],
  'additionalProperties': false,
};

const localActionPrompt = 'اختار إجراء واحد بس من التطبيق يساعد المستخدم ينفّذ نصيحة المرشد، أو none لو مفيش حاجة مناسبة.\n'
    'add_todo: يضيف مهمة صغيرة للنهارده (اكتب نصها في todo، أقل من 6 كلمات بالعامية).\n'
    'open_quran: يفتح القرآن. remind_prayers: يشغّل تذكير الصلاة. remind_water: يشغّل تذكير المياه.\n'
    'start_walk: يبدأ خطة مشي. set_task: يفتح مهمة اليوم. open_family: يفتح ركن الأهل. open_mood: يفتح المزاج.\n'
    'رد بـ JSON بس.';

/// Turns the model's pick into a button. Null for "none" or nonsense.
CoachAction? actionFromJson(Map<String, dynamic> j, AppLocalizations l10n) {
  final todo = '${j['todo'] ?? ''}'.trim();
  return switch (j['action']) {
    'add_todo' when todo.isNotEmpty && todo.length <= 60 => CoachAction('add_todo', todo, todo),
    'open_quran' => CoachAction('open_section', l10n.get('insActOpenQuran'), 'quran'),
    'remind_prayers' => CoachAction('enable_reminder', l10n.get('insActRemindMe'), 'prayers'),
    'remind_water' => CoachAction('enable_reminder', l10n.get('insActWaterNudges'), 'water'),
    'start_walk' => CoachAction('start_plan', l10n.get('lcStartWalk'), 'walk21'),
    'set_task' => CoachAction('open_section', l10n.get('ocSetTask'), 'tasks'),
    'open_family' => CoachAction('open_section', l10n.get('ocOpenFamily'), 'parents'),
    'open_mood' => CoachAction('open_section', l10n.get('moodTracker'), 'mood'),
    _ => null,
  };
}

/// The model's pick first, then keyword matches; no duplicates, at most two.
List<CoachAction> mergeActions(CoachAction? picked, List<CoachAction> keywords) {
  final out = <CoachAction>[if (picked != null) picked];
  for (final a in keywords) {
    if (!out.any((o) => o.type == a.type && o.value == a.value)) out.add(a);
  }
  return out.take(2).toList();
}


// ------------------------------------------------- bank messages (model)

const bankSmsSchema = {
  'type': 'object',
  'properties': {
    'is_spending': {'type': 'boolean'},
    'amount': {'type': 'number'},
    'currency': {'type': 'string', 'enum': ['SAR', 'EGP', 'AED', 'KWD', 'QAR', 'BHD', 'OMR', 'USD', 'EUR', '']},
    'merchant': {'type': 'string'},
    'kind': {'type': 'string', 'enum': ['purchase', 'withdrawal', 'transfer', 'bill']},
    'category': {
      'type': 'string',
      'enum': ['food', 'groceries', 'transport', 'bills', 'home', 'health', 'family', 'shopping', 'learning', 'charity', 'other'],
    },
  },
  'required': ['is_spending', 'amount', 'currency', 'merchant', 'kind', 'category'],
  'additionalProperties': false,
};

const bankSmsPrompt = 'إنت بتقرا رسالة SMS من بنك. is_spending=true بس لو فيها فلوس اتخصمت من المستخدم '
    '(شراء، سحب، تحويل لحد، سداد فاتورة). لو إيداع أو مسترد أو مرفوضة أو كود تحقق أو إعلان: is_spending=false.\n'
    'amount: المبلغ اللي اتخصم (مش الرصيد). currency: العملة. merchant: اسم المحل أو المستفيد زي ما مكتوب. '
    'kind ونوع العملية. category: تصنيف المصروف. رد بـ JSON بس.';

/// A model answer → a suggested spending (sanitized), or null.
BankTxn? bankTxnFromModel(Map<String, dynamic> j, SmsMessage m) {
  if (j['is_spending'] != true) return null;
  final amount = (j['amount'] as num?)?.toDouble() ?? 0;
  if (amount <= 0 || amount > 1000000) return null;
  // The amount must really be in the message (no made-up numbers).
  final body = normalizeDigits(m.body).replaceAll(',', '');
  final shown = amount == amount.roundToDouble() ? amount.round().toString() : amount.toString();
  if (!body.contains(shown)) return null;
  final kind = TxnKind.values.firstWhere((k) => k.name == j['kind'], orElse: () => TxnKind.purchase);
  const cats = ['food', 'groceries', 'transport', 'bills', 'home', 'health', 'family', 'shopping', 'learning', 'charity', 'other'];
  final merchant = '${j['merchant'] ?? ''}'.trim();
  return BankTxn(
    amount: amount,
    currency: '${j['currency'] ?? ''}',
    merchant: merchant.length > 40 ? merchant.substring(0, 40) : merchant,
    date: m.date,
    kind: kind,
    category: cats.contains(j['category']) ? '${j['category']}' : 'other',
    ref: smsRef(m),
    sender: m.sender,
  );
}
