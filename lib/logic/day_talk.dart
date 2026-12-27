import '../data/talk_lines.dart';
import '../l10n/app_localizations.dart';
import 'companion.dart' show Say;
import 'day_log.dart';
import 'fold_text.dart';

/// Something the coach has to ask before it can write a thing down.
class TalkAsk {
  /// quran, water, sport: how much. sure: whether it was heard right.
  final String kind;

  /// For [sure], what was heard, as a sentence.
  final String about;

  /// For [sure], when it's a task: done or todo.
  final String task;
  const TalkAsk(this.kind, [this.about = '', this.task = '']);

  /// The amounts to pick from; -1 is "I don't remember".
  List<int> get picks => switch (kind) {
        'quran' => const [1, 2, 5, 10, -1],
        'water' => const [1, 2, 3],
        'sport' => const [10, 20, 30, 60],
        _ => const [1, 0],
      };

  Map<String, dynamic> toJson() => {'kind': kind, 'about': about, if (task.isNotEmpty) 'task': task};
  factory TalkAsk.fromJson(Map j) => TalkAsk('${j['kind']}', '${j['about'] ?? ''}', '${j['task'] ?? ''}');
}

/// What was understood from the user's words: what is clear enough to write
/// down at once, and what has to be asked first.
class Heard {
  final DayLog sure;
  final List<TalkAsk> asks;
  final String? mood; // one of the adults' moods

  /// Meant for the coach to answer, rather than for the day's page.
  final bool question;

  /// Words of someone who may be in danger from themselves.
  final bool grave;
  const Heard(this.sure, {this.asks = const [], this.mood, this.question = false, this.grave = false});
}

const _low = {'تعبان', 'زعلان', 'مخنوق', 'متضايق', 'مضايق', 'قلقان', 'حزين', 'مكتئب', 'مرهق', 'خايف', 'موجوع', 'محبط', 'متوتر', 'sad', 'tired', 'anxious', 'worried', 'exhausted', 'upset'};
const _meh = {'زهقان', 'عادي', 'ملل', 'bored', 'meh', 'okay'};
const _good = {'كويس', 'مرتاح', 'good', 'fine', 'calm'};
const _great = {'مبسوط', 'فرحان', 'سعيد', 'متحمس', 'happy', 'great', 'excited', 'glad'};
const _not = {'مش', 'مو', 'مب', 'موش', 'not', 'ولا'};

final _grave = RegExp(r'انتحر|انتحار|[اه]موت نفسي|اقتل نفسي|ا?اذي نفسي|اخلص من (?:حياتي|نفسي)|(?:مش|مو) عايزه? (?:اعيش|اكمل حياتي)|نفسي اموت|عايزه? اموت|suicid|kill myself|hurt myself|end my life|want to die');
final _asksCoach = RegExp(r'^(?:هل|ازاي|ليه|امتي|فين|ايه|اعمل ايه|ينفع|تفتكر|رايك|how|why|what|when|where|should|can|could|do you)(?:\s|$)');

List<String> _words(String s) => foldText(s).split(RegExp(r'[^\p{L}\p{N}]+', unicode: true)).where((w) => w.isNotEmpty).toList();
String _plain(String w) => w.length > 4 && w.startsWith('و') ? w.substring(1) : w;

String? _moodIn(List<String> words) {
  String? found;
  for (final (i, raw) in words.indexed) {
    final forms = {for (final x in {raw, _plain(raw)}) ...[x, if (x.endsWith('ه')) x.substring(0, x.length - 1)]};
    final no = i > 0 && _not.contains(_plain(words[i - 1]));
    if (forms.any(_low.contains)) {
      if (!no) return '😔'; // it matters more than anything else said
    } else if (forms.any(_great.contains)) {
      found = no ? '😔' : '😄';
      if (no) return found;
    } else if (forms.any(_good.contains)) {
      found ??= no ? '😐' : '🙂';
    } else if (forms.any(_meh.contains) && !no) {
      found ??= '😐';
    }
  }
  return found;
}

/// What a line that names no amount is about, if the amount matters.
String? _amountOf(String line) {
  final w = [for (final x in _words(line)) _plain(x)];
  bool any(Iterable<String> of) => of.any((o) => w.contains(o) || w.contains('ال$o'));
  final read = any(const ['قريت', 'قرات', 'قرينا', 'ختمت', 'راجعت', 'read']);
  if (read && !any(const ['كتاب', 'روايه', 'book', 'novel']) && any(const ['قران', 'مصحف', 'ورد', 'وردي', 'سوره', 'quran'])) return 'quran';
  if (any(const ['شربت', 'drank']) && any(const ['ميه', 'مايه', 'مياه', 'ماء', 'water'])) return 'water';
  if (any(const ['اتمرنت', 'اتمشيت', 'مشيت', 'جريت', 'سبحت', 'لعبت كوره', 'exercised', 'ran', 'walked', 'swam']) || (any(const ['لعبت', 'رحت']) && any(const ['رياضه', 'كوره', 'جيم', 'الجيم', 'gym']))) return 'sport';
  return null;
}

/// Understands [text] by rules, without the internet and without a model.
Heard hear(String text, AppLocalizations l10n) {
  final folded = _words(text).join(' '), words = folded.split(' ');
  if (_grave.hasMatch(folded)) return const Heard(DayLog(), grave: true);
  final log = DayLog.fromWords(text), sure = <DayLog>[], asks = <TalkAsk>[];
  for (final l in log.lines) {
    final about = l.log.done.firstOrNull;
    final amount = about == null ? null : _amountOf(about);
    if (amount != null) {
      if (!asks.any((a) => a.kind == amount)) asks.add(TalkAsk(amount));
    } else if (l.heard.isNotEmpty) {
      asks.add(TalkAsk('sure', l.log.say(l10n), l.log.done.isNotEmpty ? 'done' : (l.log.todo.isNotEmpty ? 'todo' : '')));
    } else {
      sure.add(l.log);
    }
  }
  final clear = DayLog.join(sure);
  var mood = _moodIn(words);
  // "قريت كويس" is about the reading
  if ((mood == '🙂' || mood == '😐') && (log.hasFacts || log.done.isNotEmpty)) mood = null;
  final question = (text.contains(RegExp('[؟?]')) || _asksCoach.hasMatch(folded)) && !clear.hasFacts && asks.isEmpty;
  if (question) return Heard(const DayLog(), mood: mood, question: true);
  // nothing is thrown away: what isn't a thing to log is kept as it was said
  if (clear.isEmpty && asks.isEmpty) return Heard(DayLog(note: text.trim()), mood: mood);
  return Heard(clear, asks: asks, mood: mood);
}

/// What an answer to [ask] adds to the day; empty when the answer is no.
DayLog answered(TalkAsk ask, int pick) => switch (ask.kind) {
      'quran' => DayLog(quranPages: pick < 0 ? 0 : pick),
      'water' => DayLog(water: pick),
      'sport' => DayLog(exerciseMinutes: pick),
      _ when pick != 1 => const DayLog(),
      _ when ask.task == 'done' => DayLog(done: [ask.about]),
      _ when ask.task == 'todo' => DayLog(todo: [ask.about]),
      _ => DayLog.join([for (final l in DayLog.fromWords(ask.about).lines) l.log]),
    };

/// The sport a line is about, as the fitness page calls it.
String sportIn(String said) {
  final w = {for (final x in _words(said)) _plain(x)};
  bool any(List<String> of) => of.any((o) => w.contains(o) || w.contains('ال$o'));
  if (any(const ['مشيت', 'اتمشيت', 'مشي', 'walked'])) return 'walking';
  if (any(const ['جريت', 'جري', 'ran', 'running'])) return 'running';
  if (any(const ['سبحت', 'سباحه', 'swam'])) return 'swimming';
  if (any(const ['عجله', 'cycling', 'bike'])) return 'cycling';
  if (any(const ['كوره', 'football'])) return 'football';
  if (any(const ['جيم', 'gym'])) return 'gym';
  return 'home';
}

/// One thing the user wrote on the day's page, with what came of it.
class TalkLine {
  final String id, said;

  /// What the coach wrote under it.
  final String reply;

  /// What was written down because of it, in a few words.
  final List<String> noted;
  final String? mood;
  final List<TalkAsk> asks; // still to be answered, the first one now

  /// What it changed, so rubbing it out takes back just that.
  final Map<String, dynamic> did;
  const TalkLine({required this.id, required this.said, this.reply = '', this.noted = const [], this.mood, this.asks = const [], this.did = const {}, this.question = false});

  final bool question; // for the coach's own page

  TalkLine copyWith({String? reply, List<String>? noted, List<TalkAsk>? asks, Map<String, dynamic>? did}) =>
      TalkLine(id: id, said: said, reply: reply ?? this.reply, noted: noted ?? this.noted, mood: mood, asks: asks ?? this.asks, did: did ?? this.did, question: question);

  Map<String, dynamic> toJson() => {
        'id': id,
        'said': said,
        'reply': reply,
        'noted': noted,
        if (mood != null) 'mood': mood,
        'asks': [for (final a in asks) a.toJson()],
        'did': did,
        if (question) 'question': true,
      };

  factory TalkLine.fromJson(Map j) => TalkLine(
        id: '${j['id']}',
        said: '${j['said']}',
        reply: '${j['reply'] ?? ''}',
        noted: [for (final x in j['noted'] as List? ?? const []) '$x'],
        mood: j['mood'] as String?,
        asks: [for (final x in j['asks'] as List? ?? const []) TalkAsk.fromJson(x as Map)],
        did: Map<String, dynamic>.from(j['did'] as Map? ?? const {}),
        question: j['question'] == true,
      );
}

/// What the coach writes back about [h].
Say replyTo(Heard h, {required bool resting, int turn = 0}) {
  if (h.grave) return graveLine;
  if (h.question) return askCoachLine;
  final d = h.sure;
  if (h.mood == '😔') return lowLines[turn % lowLines.length];
  if (d.missed.isNotEmpty && !resting) return missedLine;
  if (d.prayers.isNotEmpty || d.quranPages > 0 || d.azkar.isNotEmpty) return acceptedTalk[turn % acceptedTalk.length];
  if (h.mood == '😄') return gladLines[turn % gladLines.length];
  if (d.water > 0) return waterTalk;
  if (d.exerciseMinutes > 0) return sportTalk;
  if (d.todo.isNotEmpty) return todoTalk;
  if (d.hasFacts || d.done.isNotEmpty) return writtenLines[turn % writtenLines.length];
  return h.asks.isNotEmpty ? const Say('', '') : keptLines[turn % keptLines.length];
}

/// Where in [said] the words are that were understood, with what they're
/// about: they're coloured in on the page.
List<({int from, int to, String about})> understood(String said, {required bool logged}) {
  final out = <({int from, int to, String about})>[];
  for (final m in RegExp(r'[\p{L}\p{N}\p{M}]+', unicode: true).allMatches(said)) {
    final w = foldText(m[0]!), x = _plain(w).replaceFirst(RegExp('^[بل]?ال(?=.{2,})'), '');
    final about = _moodIn([w]) != null
        ? 'mood'
        : !logged
            ? null
            : RegExp(r'^(?:فجر|ضهر|ظهر|عصر|مغرب|عشاء?|fajr|dhuhr|asr|maghrib|isha)$').hasMatch(x)
                ? 'prayer'
                : RegExp(r'^(?:كوباي\p{L}*|كوب|ميه|مايه|water|glass(?:es)?)$', unicode: true).hasMatch(x)
                    ? 'water'
                    : RegExp(r'^(?:قران|مصحف|ورد|سوره|صفح\p{L}*|اذكار|quran|pages?)$', unicode: true).hasMatch(x)
                        ? 'quran'
                        : RegExp(r'^(?:ريال|جنيه|riyals?|pounds?)$').hasMatch(x) || RegExp(r'^\d+$').hasMatch(x)
                            ? 'money'
                            : RegExp(r'^(?:ا?تمشيت|مشيت|جريت|سبحت|اتمرنت|جيم|كوره|walked|ran|gym)$').hasMatch(x)
                                ? 'sport'
                                : null;
    if (about == null) continue;
    final last = out.lastOrNull;
    if (last != null && last.about == about && said.substring(last.to, m.start).trim().isEmpty) {
      out[out.length - 1] = (from: last.from, to: m.end, about: about);
    } else {
      out.add((from: m.start, to: m.end, about: about));
    }
  }
  return out;
}

/// The question the coach writes for [ask].
String askText(TalkAsk ask, AppLocalizations l10n) => ask.kind == 'sure' ? l10n.fmt('talkSure', {'t': ask.about}) : l10n.get('talkHowMuch_${ask.kind}');

String pickText(TalkAsk ask, int pick, AppLocalizations l10n) => switch (ask.kind) {
      'sure' => l10n.get(pick == 1 ? 'talkYes' : 'talkNo'),
      _ when pick < 0 => l10n.get('talkForgot'),
      'quran' when pick > 2 => l10n.fmt('talkPagesN', {'n': pick}),
      'quran' => l10n.get(pick == 1 ? 'talkPage' : 'talkPages2'),
      'water' => l10n.get(const ['talkCup', 'talkCups2', 'talkCups3'][(pick - 1).clamp(0, 2)]),
      _ => l10n.fmt('talkMinutes', {'n': pick}),
    };
