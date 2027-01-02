import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'synced_doc.dart';

/// Something agreed with someone: who, what, when and where.
class Meeting {
  final String id;
  final DateTime at;
  final String who, what, place;
  final String person; // the relative's id, or empty for anyone else
  final bool remind; // an hour before
  const Meeting({required this.id, required this.at, required this.who, this.what = '', this.place = '', this.person = '', this.remind = true});

  Map<String, dynamic> toJson() => {
        'id': id,
        'at': at.toIso8601String(),
        'who': who,
        if (what.isNotEmpty) 'what': what,
        if (place.isNotEmpty) 'place': place,
        if (person.isNotEmpty) 'person': person,
        'remind': remind,
      };

  static Meeting? fromJson(Map<String, dynamic> j) {
    final at = DateTime.tryParse('${j['at']}');
    if (at == null) return null;
    return Meeting(
      id: j['id'] as String? ?? '',
      at: at,
      who: j['who'] as String? ?? '',
      what: j['what'] as String? ?? '',
      place: j['place'] as String? ?? '',
      person: j['person'] as String? ?? '',
      remind: j['remind'] as bool? ?? true,
    );
  }
}

class MeetingsNotifier extends SyncedDocNotifier<List<Meeting>> {
  MeetingsNotifier() : super('meetings', const []);

  @override
  List<Meeting> decode(Map<String, dynamic> json) => [
        for (final m in json['list'] as List? ?? const [])
          if (Meeting.fromJson(Map<String, dynamic>.from(m as Map)) case final Meeting meeting) meeting,
      ];

  @override
  Map<String, dynamic> encode(List<Meeting> value) => {'list': [for (final m in value) m.toJson()]};

  void add(Meeting m) => save([...state, m]..sort((a, b) => a.at.compareTo(b.at)));

  void remove(String id) => save(state.where((m) => m.id != id).toList());
}

final meetingsProvider = StateNotifierProvider<MeetingsNotifier, List<Meeting>>((ref) {
  ref.watch(authUserIdProvider);
  return MeetingsNotifier();
});

/// What is still to come after [now], the nearest first.
List<Meeting> comingUp(List<Meeting> all, DateTime now) => all.where((m) => m.at.isAfter(now)).toList();
