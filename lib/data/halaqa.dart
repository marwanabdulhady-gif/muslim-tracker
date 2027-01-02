import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'docs/synced_doc.dart' show authUserIdProvider;

/// Who reads with you, as counts only: no names, no messages.
class HalaqaCount {
  final int here; // others on the same page
  final int everywhere; // others reading anywhere
  /// The flags of those on your page who chose to show one, no names.
  final List<String> countries;
  const HalaqaCount({this.here = 0, this.everywhere = 0, this.countries = const []});
}

/// Where the halaqa is kept. Supabase in the app; in memory for tests.
abstract class HalaqaBackend {
  bool get signedIn;

  /// Says which page you are on (0 to leave), and hears how many are with you.
  Future<HalaqaCount> here(int page);
}

class SupabaseHalaqa implements HalaqaBackend {
  SupabaseClient? get _c {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  @override
  bool get signedIn => _c?.auth.currentUser != null;

  bool _flagsLive = true; // false once the server turns out not to know flags yet

  @override
  Future<HalaqaCount> here(int page) async {
    List rows;
    if (_flagsLive) {
      try {
        rows = await _c!.rpc('halaqa_here', params: {'p_page': page, 'p_country': halaqaCountry}) as List;
      } on PostgrestException catch (e) {
        if (e.code != 'PGRST202') rethrow; // no such function: a server from before the flags
        _flagsLive = false;
        rows = await _c!.rpc('halaqa_here', params: {'p_page': page}) as List;
      }
    } else {
      rows = await _c!.rpc('halaqa_here', params: {'p_page': page}) as List;
    }
    if (rows.isEmpty) return const HalaqaCount();
    final r = rows.first as Map;
    return HalaqaCount(
      here: r['here'] as int? ?? 0,
      everywhere: r['everywhere'] as int? ?? 0,
      countries: [for (final c in (r['countries'] as List? ?? const [])) '$c'],
    );
  }
}

class MemoryHalaqa implements HalaqaBackend {
  final Map<int, int> readers; // page → others there
  int? at;
  final Map<int, List<String>> flags; // page → the flags shown there
  MemoryHalaqa([this.readers = const {}, this.flags = const {}]);
  @override
  bool get signedIn => true;
  @override
  Future<HalaqaCount> here(int page) async {
    at = page;
    return HalaqaCount(here: readers[page] ?? 0, everywhere: readers.values.fold(0, (a, b) => a + b), countries: flags[page] ?? const []);
  }
}

final halaqaBackendProvider = Provider<HalaqaBackend>((ref) => SupabaseHalaqa());

/// The flag you chose to show in the halaqa (two letters, like EG), or null
/// to show none. Chosen by hand in settings; never taken from where you are.
String? get halaqaCountry => Hive.box('settings').get('halaqaCountry') as String?;
set halaqaCountry(String? code) =>
    code == null ? Hive.box('settings').delete('halaqaCountry') : Hive.box('settings').put('halaqaCountry', code.toUpperCase());

/// Whether you sit in the halaqa while reading. On unless you step out.
bool get halaqaOn => Hive.box('settings').get('halaqaOn', defaultValue: true) as bool;
set halaqaOn(bool on) => Hive.box('settings').put('halaqaOn', on);

/// How many read with you, asked again every minute while the mushaf is open.
class HalaqaNotifier extends StateNotifier<HalaqaCount?> {
  final HalaqaBackend backend;
  Timer? _again, _settle;
  int _page = 0;
  bool _left = true;

  HalaqaNotifier(this.backend) : super(null);

  /// Called when the page turns: waits for the reader to settle on it.
  void on(int page) {
    if (!backend.signedIn || !halaqaOn) {
      if (page == 0) _leave();
      state = null;
      return;
    }
    if (page == _page) return;
    _page = page;
    _settle?.cancel();
    if (page == 0) return _leave();
    _settle = Timer(const Duration(seconds: 2), _ask);
  }

  Future<void> _ask() async {
    _again?.cancel();
    if (_page == 0) return;
    try {
      final c = await backend.here(_page);
      _left = false;
      if (mounted) state = c;
    } catch (e) {
      debugPrint('halaqa: $e');
    }
    if (mounted) _again = Timer(const Duration(minutes: 1), _ask);
  }

  void _leave() {
    _again?.cancel();
    _settle?.cancel();
    _page = 0;
    if (!_left) {
      _left = true;
      backend.here(0).catchError((Object _) => const HalaqaCount());
    }
  }

  /// Stepping out of the halaqa, or back in.
  void set(bool on, int page) {
    halaqaOn = on;
    if (on) {
      _page = 0;
      this.on(page);
    } else {
      _leave();
      state = null;
    }
  }

  @override
  void dispose() {
    _leave();
    super.dispose();
  }
}

final halaqaProvider = StateNotifierProvider<HalaqaNotifier, HalaqaCount?>((ref) {
  ref.watch(authUserIdProvider);
  return HalaqaNotifier(ref.watch(halaqaBackendProvider));
});
