import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/cloud_backup.dart' show CloudBackup;

/// Hive box holding long-lived user documents (library, sports, plans…).
const userDocsBox = 'user_docs';

/// A JSON document that lives on the phone and syncs to Supabase
/// (`user_docs` table, one row per user and key, protected by RLS).
///
/// Local first: the UI always reads the local copy; changes are written
/// locally right away and pushed to the cloud after a short debounce.
/// On start, the newer of local/remote wins (by `updatedAt`).
abstract class SyncedDocNotifier<T> extends StateNotifier<T> {
  final String key;
  Timer? _debounce;

  SyncedDocNotifier(this.key, T initial) : super(initial) {
    _loadLocal();
    _pullRemote();
  }

  T decode(Map<String, dynamic> json);
  Map<String, dynamic> encode(T value);

  SupabaseClient? get _client {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  String get _userId => _client?.auth.currentUser?.id ?? 'guest';
  String get _localKey => '${_userId}_$key';
  Box get _box => Hive.box(userDocsBox);

  DateTime _localUpdatedAt = DateTime.fromMillisecondsSinceEpoch(0);

  void _loadLocal() {
    final raw = _box.get(_localKey);
    if (raw is! String) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      state = decode(Map<String, dynamic>.from(m['data'] as Map));
      _localUpdatedAt = DateTime.tryParse(m['updatedAt'] as String? ?? '') ?? _localUpdatedAt;
    } catch (e) {
      debugPrint('user_docs[$key]: bad local copy: $e');
    }
  }

  Future<void> _pullRemote() async {
    final client = _client;
    final uid = client?.auth.currentUser?.id;
    if (client == null || uid == null) return;
    // CloudBackup will combine the two copies; don't let one replace the other.
    if (CloudBackup.restorePending && _box.containsKey(_localKey)) return;
    try {
      // The date first: most days the phone already has the latest copy.
      final date = await client.from('user_docs').select('updated_at').eq('user_id', uid).eq('key', key).maybeSingle();
      if (date == null) {
        if (_box.containsKey(_localKey)) await _push();
        return;
      }
      var remoteAt = DateTime.tryParse(date['updated_at'] as String? ?? '') ?? DateTime(1970);
      if (remoteAt.isAfter(_localUpdatedAt)) {
        final row = await client.from('user_docs').select('content, updated_at').eq('user_id', uid).eq('key', key).maybeSingle();
        if (row == null || !mounted) return;
        remoteAt = DateTime.tryParse(row['updated_at'] as String? ?? '') ?? remoteAt;
        // changed here while we were asking: what is on the phone is newer
        if (!remoteAt.isAfter(_localUpdatedAt)) return;
        state = decode(Map<String, dynamic>.from(row['content'] as Map));
        _writeLocal(remoteAt);
      } else if (_localUpdatedAt.isAfter(remoteAt)) {
        await _push();
      }
    } catch (e) {
      debugPrint('user_docs[$key]: pull failed: $e');
    }
  }

  void _writeLocal(DateTime at) {
    _localUpdatedAt = at;
    _box.put(_localKey, jsonEncode({'data': encode(state), 'updatedAt': at.toIso8601String()}));
  }

  Future<void> _push() async {
    final client = _client;
    final uid = client?.auth.currentUser?.id;
    if (client == null || uid == null || CloudBackup.restorePending) return;
    try {
      await client.from('user_docs').upsert({
        'user_id': uid,
        'key': key,
        'content': encode(state),
        'updated_at': _localUpdatedAt.toUtc().toIso8601String(),
      }, onConflict: 'user_id,key');
    } catch (e) {
      debugPrint('user_docs[$key]: push failed: $e');
    }
  }

  /// Replace the document, save locally and schedule a cloud push.
  @protected
  void save(T value) {
    state = value;
    _writeLocal(DateTime.now());
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), _push);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}

/// Today's date key used inside documents ("2026-11-28").
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Rebuild documents when the signed-in user changes.
final authUserIdProvider = StreamProvider<String>((ref) async* {
  SupabaseClient? client;
  try {
    client = Supabase.instance.client;
  } catch (_) {}
  yield client?.auth.currentUser?.id ?? 'guest';
  if (client == null) return;
  yield* client.auth.onAuthStateChange.map((s) => s.session?.user.id ?? 'guest');
});

/// [items] with [item] back at [at], or at the end if the list got shorter.
List<T> putAt<T>(Iterable<T> items, int at, T item) => items.toList()..insert(at.clamp(0, items.length), item);
