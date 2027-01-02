import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'synced_doc.dart' show authUserIdProvider;

/// Hive box holding the journal, one record a day.
const journalBox = 'journal';

/// Something written in the journal: typed, or by hand on the screen.
class JournalPiece {
  final String id;
  final DateTime at, edited;
  final String text;

  /// The strokes of the hand, as they are kept (see logic/doodle.dart).
  final String ink;
  const JournalPiece({required this.id, required this.at, required this.edited, this.text = '', this.ink = ''});

  bool get isEmpty => text.trim().isEmpty && ink.isEmpty;

  Map<String, dynamic> toJson() => {
        'id': id,
        'at': at.toIso8601String(),
        'edited': edited.toUtc().toIso8601String(),
        if (text.isNotEmpty) 'text': text,
        if (ink.isNotEmpty) 'ink': ink,
      };

  static JournalPiece? fromJson(Object? json) {
    if (json is! Map) return null;
    final at = DateTime.tryParse('${json['at']}');
    if (at == null || json['id'] is! String) return null;
    return JournalPiece(
      id: json['id'] as String,
      at: at,
      edited: DateTime.tryParse('${json['edited']}') ?? at,
      text: json['text'] as String? ?? '',
      ink: json['ink'] as String? ?? '',
    );
  }
}

/// A day's page in the journal. What was taken away is remembered by its id, so
/// that another copy of the page doesn't bring it back.
class JournalDay {
  final List<JournalPiece> pieces;
  final Set<String> gone;
  const JournalDay([this.pieces = const [], this.gone = const {}]);

  Map<String, dynamic> toJson() => {
        'pieces': [for (final p in pieces) p.toJson()],
        if (gone.isNotEmpty) 'gone': gone.toList(),
      };

  static JournalDay fromJson(Map json) => JournalDay(
        [for (final p in json['pieces'] as List? ?? const []) if (JournalPiece.fromJson(p) case final piece?) piece],
        {for (final id in json['gone'] as List? ?? const []) '$id'},
      );

  JournalDay put(JournalPiece piece) => JournalDay(
        [for (final p in pieces) if (p.id != piece.id) p, piece]..sort((a, b) => a.at.compareTo(b.at)),
        {...gone}..remove(piece.id),
      );

  JournalDay without(String id) => JournalDay([for (final p in pieces) if (p.id != id) p], {...gone, id});

  /// Both copies of the page: the later writing of each piece, and nothing that
  /// was taken away from either.
  JournalDay merge(JournalDay other) {
    final all = {for (final p in other.pieces) p.id: p}, out = {...gone, ...other.gone};
    for (final p in pieces) {
      final theirs = all[p.id];
      if (theirs == null || !theirs.edited.isAfter(p.edited)) all[p.id] = p;
    }
    return JournalDay([for (final p in all.values) if (!out.contains(p.id)) p]..sort((a, b) => a.at.compareTo(b.at)), out);
  }
}

/// The copy of the journal in the user's account, when they ask for one.
abstract class JournalRemote {
  /// The days saved there, and when each was.
  Future<Map<String, DateTime>> days();
  Future<JournalDay?> read(String day);
  Future<DateTime> write(String day, JournalDay page);
  Future<void> clear();
}

/// Rows of `user_docs`, one a day, which only their owner's account can read.
class SupabaseJournal implements JournalRemote {
  static const prefix = 'journal-';
  final SupabaseClient client;
  final String uid;
  SupabaseJournal(this.client, this.uid);

  @override
  Future<Map<String, DateTime>> days() async {
    final found = <String, DateTime>{};
    while (true) {
      final rows = await client.from('user_docs').select('key, updated_at').eq('user_id', uid).like('key', '$prefix%').order('key').range(found.length, found.length + 499);
      for (final r in rows) {
        found[(r['key'] as String).substring(prefix.length)] = DateTime.parse(r['updated_at'] as String);
      }
      if (rows.length < 500) return found;
    }
  }

  @override
  Future<JournalDay?> read(String day) async {
    final row = await client.from('user_docs').select('content').eq('user_id', uid).eq('key', '$prefix$day').maybeSingle();
    return row == null ? null : JournalDay.fromJson(row['content'] as Map);
  }

  @override
  Future<DateTime> write(String day, JournalDay page) async {
    final row = await client
        .from('user_docs')
        .upsert({'user_id': uid, 'key': '$prefix$day', 'content': page.toJson(), 'updated_at': DateTime.now().toUtc().toIso8601String()}, onConflict: 'user_id,key')
        .select('updated_at')
        .single();
    return DateTime.parse(row['updated_at'] as String);
  }

  @override
  Future<void> clear() => client.from('user_docs').delete().eq('user_id', uid).like('key', '$prefix%');
}

/// The journal, by day ("2026-12-27").
///
/// It is private: it stays on this phone, the coach never reads it, and a copy
/// goes to the user's account only if they turn that on.
class JournalNotifier extends StateNotifier<Map<String, JournalDay>> {
  final String uid;
  final JournalRemote? remote;
  final _seen = <String, DateTime>{}; // the account's copy of a day that this phone already has
  final _changed = <String>{};
  Timer? _wait;

  JournalNotifier(this.uid, this.remote) : super(const {}) {
    final days = <String, JournalDay>{};
    for (final k in _box.keys.whereType<String>().where((k) => k.startsWith(_mine))) {
      try {
        final record = jsonDecode(_box.get(k) as String) as Map, day = k.substring(_mine.length);
        days[day] = JournalDay.fromJson(record['page'] as Map);
        if (DateTime.tryParse('${record['seen']}') case final at?) _seen[day] = at;
        if (record['changed'] != false) _changed.add(day);
      } catch (e) {
        debugPrint('journal: unreadable day: $e');
      }
    }
    state = days;
    sync();
  }

  static Box get _box => Hive.box(journalBox);
  String get _mine => '${uid}_';

  List<JournalPiece> on(String day) => state[day]?.pieces ?? const [];

  void put(String day, JournalPiece piece) => _save(day, (state[day] ?? const JournalDay()).put(piece));

  void remove(String day, String id) => _save(day, (state[day] ?? const JournalDay()).without(id));

  void _save(String day, JournalDay page) {
    _changed.add(day);
    _keep(day, page);
    _wait?.cancel();
    if (copied) _wait = Timer(const Duration(seconds: 4), sync);
  }

  void _keep(String day, JournalDay page) {
    state = {...state, day: page};
    _write(day);
  }

  void _write(String day) => _box.put('$_mine$day', jsonEncode({'page': state[day]!.toJson(), 'changed': _changed.contains(day), if (_seen[day] case final at?) 'seen': at.toIso8601String()}));

  // ------------------------------------------------- the copy in the account

  static const copyKey = 'journalCopy';

  /// Whether the user asked for a copy in their account.
  bool get copied => remote != null && Hive.box('settings').get(copyKey, defaultValue: false) == true;

  Future<void> _running = Future.value();

  /// Brings the phone and the account's copy in line, without losing a word
  /// from either. False if it couldn't be reached.
  Future<bool> sync() {
    final done = _running.then((_) => _sync());
    _running = done;
    return done;
  }

  Future<bool> _sync() async {
    if (!copied || !mounted) return copied;
    try {
      final there = await remote!.days();
      for (final MapEntry(key: day, value: at) in there.entries) {
        if (_seen[day] == at) continue;
        final theirs = await remote!.read(day);
        if (!mounted || !copied) return false;
        if (theirs == null) continue;
        final ours = state[day], both = (ours ?? const JournalDay()).merge(theirs);
        _seen[day] = at;
        jsonEncode(both.toJson()) == jsonEncode(theirs.toJson()) ? _changed.remove(day) : _changed.add(day);
        _keep(day, both);
      }
      for (final day in state.keys.toList()) {
        if (there.containsKey(day) && !_changed.contains(day)) continue;
        final page = state[day]!, at = await remote!.write(day, page);
        if (!mounted) return false;
        if (!copied) {
          // turned off while this page was on its way
          await remote!.clear();
          return false;
        }
        _seen[day] = at;
        if (identical(state[day], page)) _changed.remove(day); // written on meanwhile, it goes next time
        _write(day);
      }
      return true;
    } catch (e) {
      debugPrint('journal: not copied: $e');
      return false;
    }
  }

  /// Keeps a copy in the account, or takes it away from there. The pages on
  /// this phone stay either way. False if the account couldn't be reached; then
  /// a copy that was asked for is made later, and one that was to be taken away
  /// is still there, so the choice stays as it was.
  Future<bool> keepCopy(bool on) async {
    final settings = Hive.box('settings');
    if (remote == null) return false;
    if (on) {
      await settings.put(copyKey, true);
      return sync();
    }
    await settings.put(copyKey, false);
    try {
      await _running;
      await remote!.clear();
    } catch (e) {
      debugPrint('journal: copy not removed: $e');
      await settings.put(copyKey, true);
      return false;
    }
    _seen.clear();
    if (mounted) {
      _changed.addAll(state.keys);
      state.keys.forEach(_write);
    }
    return true;
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }
}

/// The signed-in user's account, for the copy; null for a guest.
final journalRemoteProvider = Provider<JournalRemote?>((ref) {
  ref.watch(authUserIdProvider);
  try {
    final client = Supabase.instance.client, uid = client.auth.currentUser?.id;
    return uid == null ? null : SupabaseJournal(client, uid);
  } catch (_) {
    return null;
  }
});

final journalProvider = StateNotifierProvider<JournalNotifier, Map<String, JournalDay>>((ref) => JournalNotifier(ref.watch(authUserIdProvider).valueOrNull ?? 'guest', ref.watch(journalRemoteProvider)));

/// Whether the account keeps a copy too.
final journalCopiedProvider = StreamProvider<bool>((ref) async* {
  final settings = Hive.box('settings');
  bool now() => settings.get(JournalNotifier.copyKey, defaultValue: false) == true;
  yield now();
  yield* settings.watch(key: JournalNotifier.copyKey).map((_) => now());
});
