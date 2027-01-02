import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/docs/synced_doc.dart' show authUserIdProvider;

/// The parts of the journal a link can open. The names are the server's
/// (supabase/migrations/20261226120000_assistant_links.sql).
enum AssistantPart { worship, tasks, body, money }

/// A read-only window on the journal, opened for one AI assistant: the older
/// way in. No new ones are made; those still open work until they expire.
class AssistantLink {
  final String id;
  final String label;
  final Set<AssistantPart> parts;
  final DateTime expiresAt;
  final DateTime? lastUsedAt;
  const AssistantLink({required this.id, required this.label, required this.parts, required this.expiresAt, this.lastUsedAt});

  factory AssistantLink.fromRow(Map<String, dynamic> r) => AssistantLink(
        id: r['id'] as String,
        label: r['label'] as String,
        parts: {
          for (final p in AssistantPart.values)
            if ((r['parts'] as List).contains(p.name)) p,
        },
        expiresAt: DateTime.parse(r['expires_at'] as String).toLocal(),
        lastUsedAt: DateTime.tryParse(r['last_used_at'] as String? ?? '')?.toLocal(),
      );
}

/// Where the links live. Supabase in the app, in memory in tests.
abstract class AssistantLinks {
  Future<List<AssistantLink>> all();

  Future<void> close(String id);
}

class SupabaseAssistantLinks implements AssistantLinks {
  final SupabaseClient client;
  const SupabaseAssistantLinks(this.client);

  @override
  Future<List<AssistantLink>> all() async {
    final rows = await client
        .from('assistant_links')
        .select('id, label, parts, expires_at, last_used_at')
        .gt('expires_at', DateTime.now().toUtc().toIso8601String())
        .order('created_at');
    return [for (final r in rows) AssistantLink.fromRow(r)];
  }

  @override
  Future<void> close(String id) => client.from('assistant_links').delete().eq('id', id);
}

final assistantLinksProvider = Provider<AssistantLinks>((ref) => SupabaseAssistantLinks(Supabase.instance.client));

final openAssistantLinksProvider = FutureProvider.autoDispose<List<AssistantLink>>((ref) {
  ref.watch(authUserIdProvider);
  return ref.watch(assistantLinksProvider).all();
});
