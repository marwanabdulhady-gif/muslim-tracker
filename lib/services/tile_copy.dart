import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The `user_docs` key of the copy of «تحت البلاطة». The account's backup
/// leaves this key alone both ways (`CloudBackup.apart`).
const tileDocKey = 'tile';

/// The copy in the account, for who asks for one: only their own account can
/// read it. In memory in tests.
abstract class TileRemote {
  Future<Map<String, dynamic>?> read();
  Future<void> write(Map<String, dynamic> content);
  Future<void> clear();
}

class SupabaseTileRemote implements TileRemote {
  const SupabaseTileRemote();

  (SupabaseClient, String) get _me {
    final c = Supabase.instance.client, uid = c.auth.currentUser?.id;
    if (uid == null) throw StateError('not signed in');
    return (c, uid);
  }

  @override
  Future<Map<String, dynamic>?> read() async {
    final (c, uid) = _me;
    final row = await c.from('user_docs').select('content').eq('user_id', uid).eq('key', tileDocKey).maybeSingle();
    return row == null ? null : Map<String, dynamic>.from(row['content'] as Map);
  }

  @override
  Future<void> write(Map<String, dynamic> content) async {
    final (c, uid) = _me;
    await c.from('user_docs').upsert({'user_id': uid, 'key': tileDocKey, 'content': content, 'updated_at': DateTime.now().toUtc().toIso8601String()}, onConflict: 'user_id,key');
  }

  @override
  Future<void> clear() async {
    final (c, uid) = _me;
    await c.from('user_docs').delete().eq('user_id', uid).eq('key', tileDocKey);
  }
}

final tileRemoteProvider = Provider<TileRemote>((ref) => const SupabaseTileRemote());
