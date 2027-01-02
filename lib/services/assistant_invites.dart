import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../data/docs/synced_doc.dart' show authUserIdProvider;
import 'assistant_links.dart' show AssistantPart;

/// The address an assistant connects to. Without a key it asks the person to
/// sign in, which is how Claude connects.
String get assistantAddress => '${SupabaseConfig.url}/functions/v1/mcp';

/// Opens Claude with Wanas's name and address already written in its "add a
/// connector" form (claude.com/docs/connectors/building/directory-vs-custom).
Uri get claudeInstallLink => Uri.https('claude.ai', '/customize/connectors', {
      'modal': 'add-custom-connector',
      'connectorName': 'Wanas',
      'connectorUrl': assistantAddress,
    });

/// The message the person sends their assistant, in pieces, as it is shown on
/// the page: the words, the address, the words, the code, the words.
List<String> assistantMessage(String code, {required bool arabic}) => [
      arabic ? 'وصّل نفسك بـ«ونس»، كراستي اليومية. ابعت POST للعنوان ده:' : 'Connect yourself to Wanas, my daily journal app. Send a POST to:',
      '$assistantAddress/connect',
      arabic ? 'وفيه الـ JSON ده:' : 'with this JSON:',
      '{"code":"$code"}',
      arabic
          ? 'احفظ المفتاح اللي هيرجع في مكان آمن عندك وماتكتبوش هنا، وقولّي الرقم اللي جه معاه.'
          : 'Save the key it returns somewhere safe and never write it here. Then tell me the number that came with it.',
    ];

/// An assistant on its way in: a message was written for it, and it may have
/// knocked (supabase/migrations/20270102120000_assistant_invites.sql).
class AssistantInvite {
  final String id, name;
  final Set<AssistantPart> parts;
  final bool canSend;
  final DateTime codeUntil;

  /// What the assistant was told to say, once it has knocked.
  final int? number;
  final bool knocked;
  const AssistantInvite({required this.id, required this.name, required this.parts, required this.canSend, required this.codeUntil, this.number, this.knocked = false});

  bool lateAt(DateTime now) => !knocked && !codeUntil.isAfter(now);

  factory AssistantInvite.fromRow(Map<String, dynamic> r) => AssistantInvite(
        id: r['id'] as String,
        name: r['name'] as String,
        parts: {for (final p in AssistantPart.values) if ((r['parts'] as List).contains(p.name)) p},
        canSend: r['can_send'] == true,
        codeUntil: DateTime.parse(r['code_until'] as String).toLocal(),
        number: (r['number'] as num?)?.toInt(),
        knocked: r['knocked_at'] != null,
      );
}

/// Letting an assistant in with one message. Supabase in the app, in memory in
/// tests.
abstract class AssistantInvites {
  /// A new invite and the code for its message. The code can't be read again.
  Future<(AssistantInvite, String)> make(String name, Set<AssistantPart> parts, {required bool canSend});

  /// The last one still at the door or on its way, if any.
  Future<AssistantInvite?> latest();

  /// The person's tap: from now on its key works.
  Future<void> open(AssistantInvite it);

  /// "Not them", or changed their mind: the code and any key are gone.
  Future<void> drop(String id);

  /// A key to put in the assistant's own safe box, instead of the message.
  Future<String> keyFor(String id);
}

class SupabaseAssistantInvites implements AssistantInvites {
  final SupabaseClient client;
  const SupabaseAssistantInvites(this.client);

  static List<String> _names(Set<AssistantPart> parts) => [for (final p in parts) p.name];

  @override
  Future<(AssistantInvite, String)> make(String name, Set<AssistantPart> parts, {required bool canSend}) async {
    final r = Map<String, dynamic>.from(
      await client.rpc<dynamic>('create_assistant_invite', params: {'p_name': name, 'p_parts': _names(parts), 'p_send': canSend}) as Map,
    );
    return (
      AssistantInvite(id: r['id'] as String, name: name, parts: {...parts}, canSend: canSend, codeUntil: DateTime.parse(r['until'] as String).toLocal()),
      r['code'] as String,
    );
  }

  @override
  Future<AssistantInvite?> latest() async {
    final rows = await client
        .from('assistant_invites')
        .select('id, name, parts, can_send, code_until, number, knocked_at')
        .isFilter('opened_at', null)
        .gt('created_at', DateTime.now().toUtc().subtract(const Duration(days: 1)).toIso8601String())
        .order('created_at')
        .limit(1);
    return rows.isEmpty ? null : AssistantInvite.fromRow(rows.first);
  }

  @override
  Future<void> open(AssistantInvite it) =>
      client.rpc<void>('open_assistant', params: {'p_id': it.id, 'p_parts': _names(it.parts), 'p_send': it.canSend});

  @override
  Future<void> drop(String id) => client.from('assistant_invites').delete().eq('id', id);

  @override
  Future<String> keyFor(String id) => client.rpc<String>('assistant_key_for', params: {'p_id': id});
}

final assistantInvitesProvider = Provider<AssistantInvites>((ref) => SupabaseAssistantInvites(Supabase.instance.client));

/// Who is on the way in, or nobody: offline and signed out count as nobody.
final latestInviteProvider = FutureProvider.autoDispose<AssistantInvite?>((ref) async {
  ref.watch(authUserIdProvider);
  try {
    return await ref.watch(assistantInvitesProvider).latest();
  } catch (_) {
    return null;
  }
});
