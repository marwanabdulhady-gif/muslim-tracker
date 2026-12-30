import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/synced_doc.dart' show authUserIdProvider, dayKey;
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/preferences_provider.dart';
import '../providers/rukhsah_provider.dart';
import 'companion.dart' show Say;
import 'prayer_schedule.dart';
import 'prayer_settings.dart';

/// Something the user wants to leave.
enum SwapFrom {
  lateNight(Say('السهر', 'Staying up late')),
  phone(Say('الموبايل', 'The phone')),
  anger(Say('العصبية', 'Losing my temper')),
  smoking(Say('التدخين', 'Smoking')),
  gossip(Say('الكلام على الناس', 'Talking about people')),
  delay(Say('التأجيل', 'Putting things off'));

  final Say label;
  const SwapFrom(this.label);
}

/// The small good deed that takes its place.
enum SwapTo {
  quran(Say('أقرا صفحة قرآن', 'read a page of Quran')),
  istighfar(Say('أستغفر شوية', 'seek forgiveness for a while')),
  twoRakahs(Say('أصلّي ركعتين', 'pray two rak‘ahs')),
  dua(Say('أدعي لحد بحبه', 'make dua for someone I love')),
  charity(Say('أتصدّق بحاجة بسيطة', 'give a little charity')),
  kindWord(Say('أكلّم أهلي', 'talk to my family'));

  final Say label;
  const SwapTo(this.label);

  bool get excused => this == quran || this == twoRakahs;
}

enum SwapAt {
  fajr(Say('بعد الفجر', 'After Fajr')),
  dhuhr(Say('بعد الضهر', 'After Dhuhr')),
  asr(Say('بعد العصر', 'After Asr')),
  maghrib(Say('بعد المغرب', 'After Maghrib')),
  isha(Say('بعد العشا', 'After Isha')),
  bed(Say('قبل النوم', 'Before bed'));

  final Say label;
  const SwapAt(this.label);

  /// Voluntary prayer isn't offered after Fajr or after Asr.
  bool fits(SwapTo deed) => deed != SwapTo.twoRakahs || (this != fajr && this != asr);

  DateTime from(PrayerSchedule s) => this == bed ? s.bedtime : s.timeOf(name)!.add(const Duration(minutes: 15));
}

enum SwapPlace {
  home(Say('في البيت', 'at home')),
  mosque(Say('في المسجد', 'at the mosque')),
  work(Say('في الشغل', 'at work')),
  way(Say('في السكة', 'on the way'));

  final Say label;
  const SwapPlace(this.label);

  bool fits(SwapTo deed) => deed != SwapTo.twoRakahs || this != way;
}

/// One agreement: what to leave, and what to do instead, when and where.
class Swap {
  final SwapFrom? from; // null: in the user's own words
  final String own;
  final SwapTo to;
  final SwapAt at;
  final SwapPlace place;
  final Set<String> done; // the days it was kept
  const Swap({this.from, this.own = '', required this.to, required this.at, required this.place, this.done = const {}});

  String leaving(String lang) => from?.label.of(lang) ?? own;

  Swap keep(Set<String> days) => Swap(from: from, own: own, to: to, at: at, place: place, done: days);

  Map<String, dynamic> toJson() => {'from': from?.name, 'own': own, 'to': to.name, 'at': at.name, 'place': place.name, 'done': done.toList()..sort()};

  static Swap? read(Object? j) {
    if (j is! Map) return null;
    final from = SwapFrom.values.asNameMap()[j['from']], own = '${j['own'] ?? ''}'.trim();
    final to = SwapTo.values.asNameMap()[j['to']], at = SwapAt.values.asNameMap()[j['at']], place = SwapPlace.values.asNameMap()[j['place']];
    if ((from == null && own.isEmpty) || to == null || at == null || place == null) return null;
    return Swap(from: from, own: own, to: to, at: at, place: place, done: ((j['done'] as List?) ?? const []).cast<String>().toSet());
  }
}

final swapProvider = StateNotifierProvider<SwapNotifier, Swap?>((ref) {
  ref.watch(authUserIdProvider);
  return SwapNotifier(ref.read(currentUserIdProvider));
});

/// One agreement at a time. On this phone only: not backed up, not shared, and
/// never read by the coach's model. A day it wasn't kept is not counted.
class SwapNotifier extends StateNotifier<Swap?> {
  final String _key;
  SwapNotifier(String user)
      : _key = keyFor(user),
        super(Swap.read(Hive.box('settings').get(keyFor(user))));

  static String keyFor(String user) => 'swap_$user';

  void set(Swap? swap) {
    state = swap;
    swap == null ? Hive.box('settings').delete(_key) : Hive.box('settings').put(_key, swap.toJson());
  }

  void mark(DateTime day, bool done) {
    final swap = state;
    if (swap == null) return;
    final key = dayKey(day);
    set(swap.keep({for (final d in swap.done) if (d != key) d, if (done) key}));
  }
}

/// The agreement whose time has come today and isn't done yet: for three hours,
/// or until the end of the evening.
final swapDueProvider = Provider<Swap?>((ref) {
  final swap = ref.watch(swapProvider);
  if (swap == null || ref.watch(userRoleProvider) == UserRole.child) return null;
  if (swap.to.excused && ref.watch(restingProvider)) return null;
  final now = ref.watch(timeProvider);
  if (swap.done.contains(dayKey(now))) return null;
  final from = swap.at.from(PrayerSchedule.of(ref.watch(cityProvider), now, rules: ref.watch(prayerRulesProvider)));
  return now.isBefore(from) || !now.isBefore(from.add(const Duration(hours: 3))) ? null : swap;
});
