import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:llamadart/llamadart.dart';

import '../data/docs/plans.dart';
import '../l10n/app_localizations.dart';
import '../logic/day_log.dart';
import '../logic/bank_sms.dart';
import '../logic/coach_tools.dart';
import '../logic/day_score.dart';
import '../logic/dialect_profile.dart';
import '../logic/insights.dart';
import '../logic/offline_coach.dart';
import '../logic/plan_draft.dart' show soundsLikePlan;
import 'local_model/platform.dart';

export 'local_model/platform.dart' show localModelsSupported;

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
  // The default: in side-by-side tries it stuck to what the user said, while
  // Nile-Chat blamed, wandered and made things up.
  LocalModelInfo('gemma4e2b', 'Gemma 4 E2B', 'hf://unsloth/gemma-4-E2B-it-GGUF/gemma-4-E2B-it-Q4_K_M.gguf', 3.1, 'lcNoteGemma'),
  // Egyptian Arabic, trained for it (MBZUAI-Paris, on Gemma 3 4B).
  LocalModelInfo('nile4b', 'Nile-Chat 4B', 'hf://mradermacher/Nile-Chat-4B-GGUF/Nile-Chat-4B.Q4_K_M.gguf', 2.5, 'lcNoteNile'),
  // Egyptian + Arabizi chat on Qwen 2.5 3B (UBC-NLP): lighter, follows formats well.
  LocalModelInfo('nile3b', 'NileChat 3B', 'hf://DevQuasar/UBC-NLP.NileChat-3B-GGUF/UBC-NLP.NileChat-3B.Q4_K_M.gguf', 2.1, 'lcNoteNile3'),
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

  LocalCoachState copy({LocalStage? stage, double? fraction, String? error, bool? generating}) =>
      LocalCoachState(stage ?? this.stage, fraction: fraction ?? this.fraction, error: error, generating: generating ?? this.generating);
}

/// Downloads, loads and runs the on-device coach. The model is in memory only
/// while the coach page is open ([open] / [release]); a download carries on
/// when the page is closed.
class LocalCoachNotifier extends StateNotifier<LocalCoachState> {
  /// [folder]: where the model files are kept, instead of the usual place (tests).
  LocalCoachNotifier({this.folder}) : super(const LocalCoachState(LocalStage.idle));

  final String? folder;

  static const _screen = MethodChannel('muslim_leader/screen');

  LlamaEngine? _engine;
  ModelDownloadCancelToken? _cancel;
  Future<void> _freeing = Future.value();
  bool _wanted = false; // the coach page is open

  /// The model picked on this phone.
  LocalModelInfo get model {
    try {
      return localModelById(Hive.box('settings').get('localModel') as String?);
    } catch (_) {
      return localModels.first;
    }
  }

  bool get _picked {
    try {
      return Hive.box('settings').get('localModel') != null;
    } catch (_) {
      return true;
    }
  }

  DefaultModelDownloadManager? _manager;
  Future<ModelDownloadManager> _files() async =>
      _manager ??= DefaultModelDownloadManager(defaultCacheDirectory: folder ?? await localModelsFolder());

  /// Switches model: frees the current one and checks the new one. A running
  /// download stops; it carries on from the same point if started again.
  Future<void> choose(String id) async {
    if (id == model.id) return;
    final wanted = _wanted;
    cancelDownload();
    await release();
    try {
      await Hive.box('settings').put('localModel', id);
    } catch (_) {}
    if (!mounted) return;
    state = const LocalCoachState(LocalStage.idle);
    wanted ? await open() : await check();
  }

  /// Looks whether the picked model is on the phone, without loading it.
  Future<ModelCacheEntry?> check() async {
    var m = model;
    var entry = await _entry(m);
    if (entry == null && !_picked) {
      // nothing chosen, but a model from before the default changed is here
      for (final old in localModels.skip(1)) {
        if ((entry = await _entry(old)) == null) continue;
        await Hive.box('settings').put('localModel', old.id);
        m = old;
        break;
      }
    }
    if (entry == null && mounted && m.id == model.id && state.stage == LocalStage.idle) {
      state = const LocalCoachState(LocalStage.absent);
    }
    return entry;
  }

  /// The coach page opened: loads the model if it is on the phone.
  Future<void> open() async {
    _wanted = true;
    if (state.stage == LocalStage.ready || state.stage == LocalStage.downloading || state.stage == LocalStage.loading) return;
    final entry = await check();
    if (entry != null && _wanted && mounted && state.stage != LocalStage.loading) await _load(entry);
  }

  /// Downloads the picked model (carries on from a partial download), then
  /// loads it if the coach page is open.
  Future<void> download() async {
    if (state.stage == LocalStage.downloading) return;
    final cancel = _cancel = ModelDownloadCancelToken();
    state = const LocalCoachState(LocalStage.downloading, fraction: 0);
    unawaited(_keepScreenOn(true));
    var shown = 0;
    try {
      final entry = await (await _files()).ensureModel(
        ModelSource.parse(model.uri),
        options: ModelLoadOptions(cancelToken: cancel),
        onProgress: (p) {
          final f = p.fraction;
          final permille = f == null ? 0 : (f * 1000).round();
          if (!mounted || _cancel != cancel || permille == shown) return;
          shown = permille;
          state = LocalCoachState(LocalStage.downloading, fraction: f);
        },
      );
      if (!mounted || _cancel != cancel) return;
      _cancel = null;
      state = const LocalCoachState(LocalStage.idle);
      if (_wanted) await _load(entry);
    } catch (e) {
      if (!mounted || _cancel != cancel) return;
      _cancel = null;
      state = LocalCoachState(LocalStage.error, error: '$e');
    } finally {
      if (_cancel == null) unawaited(_keepScreenOn(false));
    }
  }

  void cancelDownload() {
    final cancel = _cancel;
    if (cancel == null) return;
    _cancel = null;
    cancel.cancel();
    unawaited(_keepScreenOn(false));
    if (mounted) state = const LocalCoachState(LocalStage.absent);
  }

  /// A download of gigabytes stops when the phone goes to sleep.
  Future<void> _keepScreenOn(bool on) async {
    try {
      await _screen.invokeMethod<void>('keepOn', on);
    } catch (_) {} // not on Android
  }

  Future<void> _load(ModelCacheEntry entry) async {
    state = const LocalCoachState(LocalStage.loading);
    await _freeing; // never two models in memory
    if (!mounted || !_wanted || state.stage != LocalStage.loading) return;
    final e = _engine = LlamaEngine(LlamaBackend());
    try {
      await e.setModel(LlamaModel(ModelSource.path(entry.filePath)), params: const ModelParams(contextSize: 2048));
      if (mounted && _engine == e) state = const LocalCoachState(LocalStage.ready);
    } catch (err) {
      if (!mounted || _engine != e) return; // closed meanwhile
      _engine = null;
      _freeing = e.dispose().catchError((_) {});
      state = LocalCoachState(LocalStage.error, error: '$err');
    }
  }

  /// The coach page closed: frees the model's memory. The file stays on the
  /// phone, and a running download carries on.
  Future<void> release() async {
    _wanted = false;
    final e = _engine;
    _engine = null;
    if (mounted && (state.stage == LocalStage.ready || state.stage == LocalStage.loading)) {
      state = const LocalCoachState(LocalStage.idle);
    }
    if (e != null) {
      e.cancelGeneration();
      final before = _freeing;
      _freeing = before.then((_) => e.dispose()).catchError((_) {});
    }
    await _freeing;
  }

  Future<ModelCacheEntry?> _entry(LocalModelInfo m) async {
    try {
      return await (await _files())
          .ensureModel(ModelSource.parse(m.uri), options: ModelLoadOptions(cachePolicy: ModelCachePolicy.cacheOnly));
    } catch (_) {
      return null;
    }
  }

  /// The size in bytes of [m]'s file, or null if it isn't on the phone.
  Future<int?> downloadedBytes(LocalModelInfo m) async {
    final e = await _entry(m);
    return e == null ? null : e.bytes ?? 1;
  }

  /// Deletes a model's file from the phone (the current one by default).
  Future<void> remove([LocalModelInfo? which]) async {
    final m = which ?? model;
    final current = m.id == model.id;
    if (current) {
      final wanted = _wanted;
      cancelDownload();
      await release();
      _wanted = wanted;
    }
    try {
      // By key, so an unfinished download is deleted too.
      await (await _files()).remove(ModelSource.parse(m.uri).cacheKey);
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
  Stream<String> ask({required String system, required List<Map<String, dynamic>> chat, int maxTokens = 260}) async* {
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
        params: GenerationParams(maxTokens: maxTokens, temp: 0.4, topP: 0.9, penalty: 1.12),
        enableThinking: false,
      )) {
        if (c.text.isNotEmpty) yield c.text;
      }
    } finally {
      if (mounted) state = state.copy(generating: false);
    }
  }

  void stop() => _engine?.cancelGeneration();

  /// True while a page is using the model (see [open] and [release]).
  bool get inUse => _wanted;

  /// One question answered as JSON locked to [schema], or null. For plans and tools.
  Future<Map<String, dynamic>?> askJson({
    required String system,
    required String user,
    required Map<String, dynamic> schema,
    required int maxTokens,
    double temp = 0.4,
  }) async {
    final e = _engine;
    if (e == null || state.stage != LocalStage.ready) return null;
    state = state.copy(generating: true);
    try {
      final raw = await e
          .create(
            [
              LlamaChatMessage.fromText(role: LlamaChatRole.system, text: system),
              LlamaChatMessage.fromText(role: LlamaChatRole.user, text: user),
            ],
            params: GenerationParams(maxTokens: maxTokens, temp: temp, topP: 0.9),
            responseFormat: {
              'type': 'json_schema',
              'json_schema': {'name': 'answer', 'schema': schema},
            },
            enableThinking: false,
          )
          .text();
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    } finally {
      if (mounted) state = state.copy(generating: false);
    }
  }

  /// The tools that fit [question]; empty when it only needs an answer.
  Future<List<ToolCall>> pickTools(String question) async =>
      settleCalls(toolCallsFrom(await askJson(system: toolPrompt, user: question, schema: toolSchema, maxTokens: 200, temp: 0)), question);

  /// What the user said about the day, with misheard words corrected when the
  /// model is awake. Slow or no answer: the words as they are.
  Future<DayLog> readDay(String text) async {
    final plain = DayLog.fromWords(text);
    if (state.stage != LocalStage.ready || plain.isTalk) return plain;
    final tooLong = Timer(const Duration(seconds: 45), stop);
    try {
      return DayLog.corrected(text, await askJson(system: tidyPrompt, user: text, schema: tidySchema, maxTokens: 700, temp: 0));
    } finally {
      tooLong.cancel();
    }
  }

  /// Bank messages the fixed rules couldn't read: the model pulls out the
  /// spending (JSON locked to [bankSmsSchema]). Loads the model if needed and
  /// frees it again afterwards. At most [max] messages, on the phone only.
  Future<List<BankTxn>> readSms(List<SmsMessage> messages, {int max = 12}) async {
    if (state.stage == LocalStage.downloading || await _entry(model) == null) return const [];
    final pageOpen = _wanted;
    await open();
    final e = _engine;
    if (e == null || state.stage != LocalStage.ready) {
      if (!pageOpen) await release();
      return const [];
    }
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
      if (!pageOpen) await release();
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
    cancelDownload();
    unawaited(release());
    super.dispose();
  }
}

final localCoachProvider = StateNotifierProvider<LocalCoachNotifier, LocalCoachState>((ref) => LocalCoachNotifier());

// ---------------------------------------------------------------- prompt

/// The coach's instructions. The user's own numbers go in only when [numbers]
/// is set (they asked about them): otherwise a small model answers "my boss
/// shouted at me" with how many prayers were missed.
String localSystemPrompt(CoachData d, {Plan? plan, bool numbers = false}) {
  final ar = d.l10n.locale.languageCode != 'en';
  final s = d.last7;
  final e = d.todayEntry;
  final fardToday = e == null ? 0 : fardPrayers.where((k) => e.prayerStatus[k]?.fard == true).length;
  final ins = d.insights.take(2).map((i) {
    final args = {...i.args};
    if (args['p'] is String) args['p'] = d.t(args['p'] as String);
    return d.l10n.fmt(i.key, args);
  }).join(' ');
  final step = plan?.next;
  final planLine = step == null
      ? ''
      : ar
          ? ' خطته الحالية: ${plan!.title}، والخطوة الجاية فيها: ${step.text}.'
          : ' Current plan: ${plan!.title}; its next step: ${step.text}.';
  if (!ar) {
    final own = numbers
        ? "\nThe user's numbers: last 7 days ${s.avgPercent}% on average, ${s.fardDone} of ${s.fardPossible} fard prayers, ${s.quranPages} Quran pages. Today: $fardToday of 5 prayers, water ${e?.waterIntake ?? 0} glasses, task: ${e?.mainTask.trim().isNotEmpty == true ? e!.mainTask : 'none yet'}.$planLine $ins"
        : '';
    return '''You are "the Coach" in Korrasti, a daily journal app for a Muslim. Talk like a calm, sensible friend, in simple English.
Read the message carefully and answer exactly what it says, in 2-4 short sentences.
If the user is upset or stuck: first name what is bothering them, from their own words, then give one small step for that problem, saying what to do and for how long.
If they ask a question, answer it straight away with something practical. If the message is unclear, ask one short question.
Don't blame, don't bring up their prayers, Quran or numbers unless they ask, don't call them by a name, and don't assume what they didn't say.
Never quote hadith or Quran verses (the app adds verified ones). No religious rulings or medical advice.
Never say you saved, added or will remind: here you only talk. The app shows a button for those.
If the user talks about self-harm or a crisis, answer with care and urge them to talk to someone they trust now and to call local emergency help.$own''';
  }
  // their own words say more about their dialect than the city they live in
  final place = d.dialect;
  final voice = place == null || place.dialect == Dialect.egyptian ? 'رد بالعامية المصرية البسيطة.' : 'رد بنفس لهجة كلام المستخدم. لو مش باينة: ${place.coachVoiceAr()}';
  final own = numbers
      ? '\nأرقام المستخدم: آخر 7 أيام متوسطه ${s.avgPercent}%، صلّى ${s.fardDone} من ${s.fardPossible} فرض، وقرا ${s.quranPages} صفحة قرآن. النهارده: $fardToday من 5 صلوات، ${e?.waterIntake ?? 0} كوبايات مياه، والمهمة: ${e?.mainTask.trim().isNotEmpty == true ? e!.mainTask : 'لسه ما اتحددتش'}.$planLine $ins'
      : '';
  return '''إنت «المرشد» في تطبيق «كُرّاستي»، دفتر يومي للمسلم. اتكلم كصاحب عاقل وهادي. $voice
اقرا الرسالة كويس وافهم المطلوب، ورد على اللي مكتوب فيها بالظبط، في 2 لـ 4 جمل قصيرة.
لو صاحبها متضايق أو محتار: اذكر الأول اللي مضايقه من كلامه هو، وبعدين خطوة واحدة صغيرة تخص مشكلته، وقول يعمل إيه بالظبط وفي قد إيه وقت.
لو سأل سؤال: جاوب عليه على طول بحاجة عملية. لو الرسالة مش واضحة: اسأل سؤال واحد قصير.
ما تلومش، وما تفتحش سيرة الصلاة أو القرآن أو أي أرقام إلا لو اتسألت عنها، وما تناديش حد باسم، وما تفترضش حاجة ما اتقالتش.
ممنوع آيات أو أحاديث (التطبيق بيضيف الموثّق منها) أو فتاوى أو نصايح طبية.
ما تقولش إنك سجّلت أو ضفت أو هتفكّره: إنت هنا بتتكلم بس، والتطبيق بيطلّع زرار للحاجات دي.
لو الكلام فيه أذية للنفس أو خطر، رد بحنية وانصحه يكلّم حد بيثق فيه دلوقتي ويتصل بالطوارئ.$own''';
}

/// The last few messages, in the shape chat models insist on: starting with
/// the user, user and coach taking turns, and short enough to fit in memory.
List<Map<String, dynamic>> localChatHistory(List<Map<String, dynamic>> chat, {int maxMessages = 5, int maxChars = 1400}) {
  final out = <Map<String, dynamic>>[];
  var chars = 0;
  for (final m in chat.reversed) {
    final text = '${m['content'] ?? ''}'.trim();
    if (text.isEmpty) continue;
    chars += text.length;
    if (out.isNotEmpty && (chars > maxChars || out.length >= maxMessages)) break;
    final role = m['role'] == 'user' ? 'user' : 'assistant';
    if (out.isNotEmpty && out.first['role'] == role) {
      out.first = {'role': role, 'content': '$text\n${out.first['content']}'};
    } else {
      out.insert(0, {'role': role, 'content': text});
    }
  }
  while (out.isNotEmpty && out.first['role'] != 'user') {
    out.removeAt(0);
  }
  return out;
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
    if (soundsLikePlan(question)) CoachAction('make_plan', l10n.get('plMake'), question),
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
/// Asking for a plan always keeps its button.
List<CoachAction> mergeActions(CoachAction? picked, List<CoachAction> keywords) {
  final out = <CoachAction>[...keywords.where((a) => a.type == 'make_plan'), if (picked != null) picked];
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
