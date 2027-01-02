import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../docs/house.dart';
import 'family.dart';

/// Whether the server lets a family's members see who of them is here. It
/// needs the policies in `majlis_presence.sql`; until they are there, the
/// sitting room only keeps a place for each.
const majlisLive = bool.fromEnvironment('MAJLIS_LIVE');

/// Who of the family has the app open, and chose to be seen in the sitting
/// room. Nothing of it is kept: no last time, and nobody is told who isn't.
abstract class FamilyPresence {
  /// The others who are here now. With [seen], they see you too.
  Stream<Set<String>> here(String familyId, {required bool seen});
}

class NoPresence implements FamilyPresence {
  const NoPresence();
  @override
  Stream<Set<String>> here(String familyId, {required bool seen}) => Stream.value(const {});
}

class SupabasePresence implements FamilyPresence {
  const SupabasePresence();

  @override
  Stream<Set<String>> here(String familyId, {required bool seen}) {
    final client = Supabase.instance.client, me = client.auth.currentUser?.id;
    if (me == null) return Stream.value(const {});
    // private: the server asks whether this person is of the family
    final channel = client.channel('majlis:$familyId', opts: RealtimeChannelConfig(private: true, key: me, enabled: true));
    late final StreamController<Set<String>> out;
    out = StreamController(onCancel: () => client.removeChannel(channel));
    channel.onPresenceSync((_) {
      if (!out.isClosed) out.add({for (final p in channel.presenceState()) if (p.key != me) p.key});
    }).subscribe((status, error) {
      if (status == RealtimeSubscribeStatus.subscribed && seen) unawaited(channel.track(const {}));
      if (error != null) debugPrint('majlis: $error');
    });
    return out.stream;
  }
}

/// Swap in previews and tests.
final familyPresenceProvider = Provider<FamilyPresence>((ref) => majlisLive ? const SupabasePresence() : const NoPresence());

final familyHereProvider = StreamProvider<Set<String>>((ref) {
  final family = ref.watch(familyProvider.select((s) => s.family?.id)), seen = ref.watch(houseProvider.select((h) => h.seen));
  return family == null ? Stream.value(const {}) : ref.watch(familyPresenceProvider).here(family, seen: seen);
});
