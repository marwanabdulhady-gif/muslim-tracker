import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/docs/heart.dart';
import '../data/docs/synced_doc.dart';
import '../logic/day_score.dart';
import '../logic/insights.dart';
import '../logic/period_summary.dart';
import '../logic/screen_time.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';

// ---------------------------------------------------------------- results

class WeeklyReview {
  final String title, closing;
  final List<String> wins, focus;
  final List<({String text, String area})> goals;
  const WeeklyReview({required this.title, required this.wins, required this.focus, required this.goals, required this.closing});

  factory WeeklyReview.fromJson(Map<String, dynamic> j) => WeeklyReview(
        title: j['title'] as String? ?? '',
        wins: List<String>.from(j['wins'] as List? ?? const []),
        focus: List<String>.from(j['focus'] as List? ?? const []),
        goals: [
          for (final g in (j['goals'] as List? ?? const []))
            (text: (g as Map)['text'] as String? ?? '', area: g['area'] as String? ?? ''),
        ],
        closing: j['closing'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        'wins': wins,
        'focus': focus,
        'goals': [for (final g in goals) {'text': g.text, 'area': g.area}],
        'closing': closing,
      };
}

class CoachReply {
  final String reply;
  final List<CoachAction> actions;
  const CoachReply(this.reply, this.actions);

  factory CoachReply.fromJson(Map<String, dynamic> j) => CoachReply(
        j['reply'] as String? ?? '',
        [for (final a in (j['actions'] as List? ?? const [])) CoachAction.fromJson(Map<String, dynamic>.from(a as Map))]
            .where((a) => !a.isNone)
            .toList(),
      );
}

class DailyNudge {
  final String title, body, notifyAt;
  final CoachAction? action;
  const DailyNudge({required this.title, required this.body, required this.notifyAt, this.action});

  factory DailyNudge.fromJson(Map<String, dynamic> j) {
    final a = j['action'] == null ? null : CoachAction.fromJson(Map<String, dynamic>.from(j['action'] as Map));
    return DailyNudge(
      title: j['title'] as String? ?? '',
      body: j['body'] as String? ?? '',
      notifyAt: j['notify_at'] as String? ?? '',
      action: a == null || a.isNone ? null : a,
    );
  }

  Map<String, dynamic> toJson() => {'title': title, 'body': body, 'notify_at': notifyAt, if (action != null) 'action': action!.toJson()};

  /// Today at [notifyAt] ("HH:MM"), or null if missing / already past.
  DateTime? when(DateTime now) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(notifyAt.trim());
    if (m == null) return null;
    final h = int.parse(m.group(1)!), min = int.parse(m.group(2)!);
    if (h > 23 || min > 59) return null;
    final t = DateTime(now.year, now.month, now.day, h, min);
    return t.isAfter(now) ? t : null;
  }
}

/// Why a call didn't work, for a friendly message.
class AiError implements Exception {
  final String code; // no_access | daily_limit | busy | refusal | offline | server
  const AiError(this.code);
  @override
  String toString() => 'AiError($code)';
}

// ---------------------------------------------------------------- client

abstract class AiCoachClient {
  Future<bool> hasAccess();
  Future<Map<String, dynamic>> call(String action, Map<String, dynamic> body);
}

class SupabaseAiCoach implements AiCoachClient {
  SupabaseClient? get _c {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> hasAccess() async {
    final c = _c;
    if (c?.auth.currentUser == null) return false;
    try {
      return await c!.rpc('has_ai_access') == true;
    } catch (e) {
      debugPrint('has_ai_access failed: $e');
      return Hive.box('settings').get('aiAccess', defaultValue: false) as bool; // last known
    }
  }

  @override
  Future<Map<String, dynamic>> call(String action, Map<String, dynamic> body) async {
    final c = _c;
    if (c == null) throw const AiError('offline');
    try {
      final res = await c.functions.invoke('ai-coach', body: {...body, 'action': action});
      final data = res.data;
      if (data is Map && data['error'] != null) throw AiError(data['error'] as String);
      if (data is Map && data['data'] is Map) return Map<String, dynamic>.from(data['data'] as Map);
      throw const AiError('server');
    } on FunctionException catch (e) {
      final d = e.details;
      final code = d is Map && d['error'] is String ? d['error'] as String : null;
      throw AiError(code ?? (e.status == 429 ? 'daily_limit' : e.status == 403 ? 'no_access' : 'server'));
    } on AiError {
      rethrow;
    } catch (e) {
      debugPrint('ai-coach call failed: $e');
      throw const AiError('offline');
    }
  }
}

final aiClientProvider = Provider<AiCoachClient>((ref) => SupabaseAiCoach());

/// Whether this account may use the AI coach. The server decides; the last
/// answer is kept on the phone so the coach shows at once on the next start.
class AiAccessNotifier extends StateNotifier<bool> {
  final AiCoachClient client;
  AiAccessNotifier(this.client) : super(Hive.box('settings').get('aiAccess', defaultValue: false) as bool) {
    refresh();
  }

  Future<void> refresh() async {
    final ok = await client.hasAccess();
    Hive.box('settings').put('aiAccess', ok);
    if (mounted) state = ok;
  }
}

final aiAccessProvider = StateNotifierProvider<AiAccessNotifier, bool>((ref) {
  ref.watch(authUserIdProvider);
  return AiAccessNotifier(ref.watch(aiClientProvider));
});

/// The user turned the coach on (opt-in, per device).
final aiEnabledProvider = StateProvider<bool>((ref) => Hive.box('settings').get('aiEnabled', defaultValue: false) as bool);

void setAiEnabled(WidgetRef ref, bool v) {
  ref.read(aiEnabledProvider.notifier).state = v;
  Hive.box('settings').put('aiEnabled', v);
}

/// Access granted and switched on.
final aiReadyProvider = Provider<bool>((ref) => ref.watch(aiAccessProvider) && ref.watch(aiEnabledProvider));

// ---------------------------------------------------------------- context

/// What the coach sees: numbers per day and the on-device insights.
/// No reflections, notes, family or relatives' names.
Map<String, dynamic> buildCoachContext({
  required List<DailyEntry> history,
  required UserRole role,
  required DateTime now,
  Set<String>? habits,
  HeartDoc heart = const HeartDoc(),
  List<Insight> insights = const [],
  ScreenTimeSnapshot? screenTime,
  int screenTimeLimitMinutes = 240,
  int days = 14,
}) {
  final today = DateUtils.dateOnly(now);
  final list = <Map<String, dynamic>>[];
  for (var i = days - 1; i >= 0; i--) {
    final d = today.subtract(Duration(days: i));
    final e = HistoryRepo.onDay(history, d);
    final k = dayKey(d);
    if (e == null) {
      list.add({'date': k, 'logged': false});
      continue;
    }
    final s = DayScore.of(e, role, habits: habits);
    list.add({
      'date': k,
      'weekday': d.weekday,
      'percent': s.percent,
      'fard': [for (final p in fardPrayers) if (e.prayerStatus[p]?.fard == true) p],
      'quran_read': e.quranRead,
      'quran_pages': e.quranPages,
      'azkar_morning': e.azkar['morning'] == true,
      'azkar_evening': e.azkar['evening'] == true,
      'water_cups': e.waterIntake,
      'fitness_minutes': e.fitnessDuration,
      'main_task': e.mainTask.trim(),
      'main_task_done': e.mainTaskCompleted,
      'silat_rahim': e.silatRahim,
      'moods': heart.moodsOn(k),
      'niyyah_renewed': heart.renewedOn(k).length,
    });
  }
  final week = PeriodSummary.of(daysOf(Period.week, today), history, role, habits: habits);
  return {
    'today': dayKey(today),
    'role': role.name,
    'tracked_areas': habits?.toList() ?? 'all',
    'days': list,
    'this_week': {
      'avg_percent': week.avgPercent,
      'fard': '${week.fardDone}/${week.fardPossible}',
      'quran_pages': week.quranPages,
      'fitness_minutes': week.fitnessMinutes,
      'tasks_done': '${week.tasksDone}/${week.tasksSet}',
    },
    'app_noticed': [for (final i in insights) {'id': i.id, ...i.args.map((k, v) => MapEntry(k, '$v'))}],
    // Totals only for the cloud coach: which apps he used stays on the phone.
    if (screenTime != null && screenTime.isReady)
      'screen_time_today': {
        'minutes': screenTime.totalMinutes,
        'limit_minutes': screenTimeLimitMinutes,
        'over_limit': screenTime.isOverLimit(screenTimeLimitMinutes),
        'top_app_minutes': screenTime.topApp?.foreground.inMinutes ?? 0,
      },
  };
}

// ---------------------------------------------------------------- saved AI pages

/// Weekly reviews, the chat and daily nudges, synced like other user docs.
class AiDoc {
  final Map<String, Map<String, dynamic>> reviews; // week start → review
  final List<Map<String, dynamic>> chat; // {role, content, actions?}
  final Map<String, Map<String, dynamic>> nudges; // day → nudge

  const AiDoc({this.reviews = const {}, this.chat = const [], this.nudges = const {}});

  WeeklyReview? reviewFor(DateTime weekStartDay) {
    final r = reviews[dayKey(weekStartDay)];
    return r == null ? null : WeeklyReview.fromJson(r);
  }

  DailyNudge? nudgeOn(String day) {
    final n = nudges[day];
    return n == null ? null : DailyNudge.fromJson(n);
  }

  Map<String, dynamic> toJson() => {'reviews': reviews, 'chat': chat, 'nudges': nudges};
  factory AiDoc.fromJson(Map<String, dynamic> j) => AiDoc(
        reviews: {for (final e in (j['reviews'] as Map? ?? {}).entries) e.key as String: Map<String, dynamic>.from(e.value as Map)},
        chat: [for (final m in (j['chat'] as List? ?? [])) Map<String, dynamic>.from(m as Map)],
        nudges: {for (final e in (j['nudges'] as Map? ?? {}).entries) e.key as String: Map<String, dynamic>.from(e.value as Map)},
      );
}

class AiDocNotifier extends SyncedDocNotifier<AiDoc> {
  AiDocNotifier() : super('ai', const AiDoc());

  @override
  AiDoc decode(Map<String, dynamic> json) => AiDoc.fromJson(json);
  @override
  Map<String, dynamic> encode(AiDoc value) => value.toJson();

  void saveReview(DateTime weekStartDay, WeeklyReview r) =>
      save(AiDoc(reviews: {...state.reviews, dayKey(weekStartDay): r.toJson()}, chat: state.chat, nudges: state.nudges));

  void saveNudge(String day, DailyNudge n) {
    // keep the last two weeks of nudges
    final keep = Map.of(state.nudges)..removeWhere((k, _) => k.compareTo(dayKey(DateTime.now().subtract(const Duration(days: 14)))) < 0);
    save(AiDoc(reviews: state.reviews, chat: state.chat, nudges: {...keep, day: n.toJson()}));
  }

  void addChat(Map<String, dynamic> m) {
    final chat = [...state.chat, m];
    save(AiDoc(reviews: state.reviews, chat: chat.length > 60 ? chat.sublist(chat.length - 60) : chat, nudges: state.nudges));
  }

  void clearChat() => save(AiDoc(reviews: state.reviews, nudges: state.nudges));
}

final aiDocProvider = StateNotifierProvider<AiDocNotifier, AiDoc>((ref) {
  ref.watch(authUserIdProvider);
  return AiDocNotifier();
});
