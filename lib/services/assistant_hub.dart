import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/docs/synced_doc.dart' show authUserIdProvider;
import '../models/daily_entry.dart';
import '../providers/app_providers.dart';
import 'assistant_links.dart' show AssistantPart;

/// A connected assistant: one the person signed in from, or one that came in
/// with a message and has a key of its own, whose [clientId] starts with `key:`
/// (supabase/migrations/20261228160000_assistant_sign_in.sql and
/// 20270102120000_assistant_invites.sql).
class AssistantGrant {
  final String clientId, name;
  final Set<AssistantPart> parts;
  final bool canSend;
  final DateTime? lastUsedAt;
  const AssistantGrant({required this.clientId, required this.name, required this.parts, required this.canSend, this.lastUsedAt});

  AssistantGrant having({Set<AssistantPart>? parts, bool? canSend}) =>
      AssistantGrant(clientId: clientId, name: name, parts: parts ?? this.parts, canSend: canSend ?? this.canSend, lastUsedAt: lastUsedAt);

  factory AssistantGrant.fromRow(Map<String, dynamic> r) => AssistantGrant(
        clientId: r['client_id'] as String,
        name: r['name'] as String,
        parts: {for (final p in AssistantPart.values) if ((r['parts'] as List).contains(p.name)) p},
        canSend: r['can_send'] == true,
        lastUsedAt: DateTime.tryParse(r['last_used_at'] as String? ?? '')?.toLocal(),
      );
}

/// One thing an assistant read, for the person to see.
class AssistantRead {
  final String source, tool;
  final DateTime at;
  const AssistantRead(this.source, this.tool, this.at);
}

/// Something an assistant says the person did, waiting for the phone.
class InboxItem {
  final String id, source, kind;
  final Map<String, dynamic> item;
  final String day; // YYYY-MM-DD
  final String status; // waiting, applied, undone, declined
  const InboxItem({required this.id, required this.source, required this.kind, required this.item, required this.day, this.status = 'waiting'});

  factory InboxItem.fromRow(Map<String, dynamic> r) => InboxItem(
        id: r['id'] as String,
        source: r['source'] as String,
        kind: r['kind'] as String,
        item: Map<String, dynamic>.from(r['item'] as Map),
        day: (r['day'] as String).substring(0, 10),
        status: r['status'] as String,
      );

  /// Worship, and anything that writes in the person's own words, waits for
  /// their tap: an assistant can mishear, and a prayer is theirs to tick.
  bool get waitsForTap => const {'prayer', 'quran_pages', 'note', 'focus'}.contains(kind);

  InboxItem withStatus(String s) => InboxItem(id: id, source: source, kind: kind, item: item, day: day, status: s);
}

/// The person's assistants: who is connected, what they read, what they sent.
abstract class AssistantHub {
  Future<List<AssistantGrant>> grants();
  Future<void> remove(String clientId);

  /// What it may see and whether it may send, as [g] says.
  Future<void> change(AssistantGrant g);

  /// Lets [g] back in after [remove]. One with a key only within ten minutes.
  Future<void> bringBack(AssistantGrant g);
  Future<List<AssistantRead>> reads();
  Future<List<InboxItem>> waiting();
  Future<void> mark(String id, String status);
}

class SupabaseAssistantHub implements AssistantHub {
  final SupabaseClient client;
  const SupabaseAssistantHub(this.client);

  @override
  Future<List<AssistantGrant>> grants() async {
    final rows = await client.from('assistant_grants').select('client_id, name, parts, can_send, created_at, last_used_at').order('created_at');
    return [for (final r in rows) AssistantGrant.fromRow(r)];
  }

  @override
  Future<void> remove(String clientId) => client.from('assistant_grants').delete().eq('client_id', clientId);

  @override
  Future<void> change(AssistantGrant g) => client
      .from('assistant_grants')
      .update({'parts': [for (final p in g.parts) p.name], 'can_send': g.canSend}).eq('client_id', g.clientId);

  @override
  Future<void> bringBack(AssistantGrant g) {
    final parts = [for (final p in g.parts) p.name];
    return g.clientId.startsWith('key:')
        ? client.rpc<void>('open_assistant', params: {'p_id': g.clientId.substring(4), 'p_parts': parts, 'p_send': g.canSend})
        : client.rpc<void>('grant_assistant', params: {'p_client': g.clientId, 'p_name': g.name, 'p_parts': parts, 'p_send': g.canSend});
  }

  @override
  Future<List<AssistantRead>> reads() async {
    final rows = await client.from('assistant_reads').select('source, tool, at').order('at', ascending: false).limit(50);
    return [for (final r in rows) AssistantRead(r['source'] as String, r['tool'] as String, DateTime.parse(r['at'] as String).toLocal())];
  }

  @override
  Future<List<InboxItem>> waiting() async {
    final rows = await client.from('assistant_inbox').select('id, source, kind, item, day, status').eq('status', 'waiting').order('created_at').limit(100);
    return [for (final r in rows) InboxItem.fromRow(r)];
  }

  @override
  Future<void> mark(String id, String status) => client.from('assistant_inbox').update({'status': status}).eq('id', id);
}

final assistantHubProvider = Provider<AssistantHub>((ref) => SupabaseAssistantHub(Supabase.instance.client));

final assistantGrantsProvider = FutureProvider.autoDispose<List<AssistantGrant>>((ref) {
  ref.watch(authUserIdProvider);
  return ref.watch(assistantHubProvider).grants();
});

final assistantReadsProvider = FutureProvider.autoDispose<List<AssistantRead>>((ref) {
  ref.watch(authUserIdProvider);
  return ref.watch(assistantHubProvider).reads();
});

/// What assistants sent and is still waiting, signed in or not.
final assistantInboxProvider = FutureProvider.autoDispose<List<InboxItem>>((ref) async {
  ref.watch(authUserIdProvider);
  try {
    return await ref.watch(assistantHubProvider).waiting();
  } catch (_) {
    return const []; // offline, or not signed in: nothing to show
  }
});

/// Writes [it] into the day that is open, which must be its day. What comes
/// back takes it out again.
void Function() applyInboxItem(WidgetRef ref, InboxItem it) {
  final n = ref.read(dailyEntryProvider.notifier), e = ref.read(dailyEntryProvider);
  final text = (it.item['text'] as String? ?? '').trim();
  int number(String k) => (it.item[k] as num?)?.toInt() ?? 0;
  switch (it.kind) {
    case 'prayer':
      final k = it.item['prayer'] as String? ?? '';
      final was = e.prayerStatus[k] ?? PrayerDetails();
      n.updatePrayer(k, was.copyWith(fard: true, onTime: it.item['on_time'] == true || was.onTime));
      return () => n.updatePrayer(k, was);
    case 'quran_pages':
      final was = e.quranPages, read = e.quranRead;
      n.updateQuranPages(was + number('pages'));
      n.updateQuranRead(true);
      return () {
        n.updateQuranPages(was);
        n.updateQuranRead(read);
      };
    case 'task_done':
      if (text.isNotEmpty && e.mainTask.trim() == text) {
        n.updateMainTaskCompleted(true);
        return () => n.updateMainTaskCompleted(false);
      }
      final had = e.roleSpecificTasks.containsKey(text);
      n.updateRoleTask(text, true);
      return had ? () => n.updateRoleTask(text, false) : n.removeRoleTask(text);
    case 'task_add':
      if (text.isEmpty || e.roleSpecificTasks.containsKey(text)) return () {};
      n.updateRoleTask(text, false);
      return () => n.removeRoleTask(text);
    case 'focus':
      final line = '⏳ ${number('minutes')}′ ${text.isEmpty ? '' : text}'.trim();
      n.updateRoleTask(line, true);
      return () => n.removeRoleTask(line);
    case 'sport':
      final was = e.fitnessDuration, what = e.fitnessActivity;
      n.updateFitnessDuration(was + number('minutes'));
      if ((it.item['activity'] as String? ?? '').isNotEmpty && what.isEmpty) n.updateFitnessActivity(it.item['activity'] as String);
      return () {
        n.updateFitnessDuration(was);
        n.updateFitnessActivity(what);
      };
    case 'water':
      final was = e.waterIntake;
      n.updateWaterIntake(was + number('glasses'));
      return () => n.updateWaterIntake(was);
    case 'note':
      final was = e.reflection;
      n.updateReflection(was.trim().isEmpty ? text : '${was.trim()}\n$text');
      return () => n.updateReflection(was);
  }
  return () {};
}
