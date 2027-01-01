import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'synced_doc.dart';

/// Something the user shared during the day: what they were doing, a line
/// about it, or a photo.
class Moment {
  final String id;
  final DateTime at;
  final String kind; // an activity's id, a mood slot, 'note' or 'photo'
  final String emoji;
  final String text;

  /// The photo's file name. The photo itself stays on the phone that took it.
  final String photo;

  const Moment({required this.id, required this.at, this.kind = 'note', this.emoji = '', this.text = '', this.photo = ''});

  Map<String, dynamic> toJson() => {
        'id': id,
        'at': at.toIso8601String(),
        'kind': kind,
        if (emoji.isNotEmpty) 'emoji': emoji,
        if (text.isNotEmpty) 'text': text,
        if (photo.isNotEmpty) 'photo': photo,
      };

  static Moment? fromJson(Map<String, dynamic> j) {
    final at = DateTime.tryParse('${j['at']}');
    if (at == null) return null;
    return Moment(
      id: j['id'] as String? ?? '',
      at: at,
      kind: j['kind'] as String? ?? 'note',
      emoji: j['emoji'] as String? ?? '',
      text: j['text'] as String? ?? '',
      photo: j['photo'] as String? ?? '',
    );
  }
}

/// Every moment, by day.
class MomentsDoc {
  final Map<String, List<Moment>> days;
  const MomentsDoc([this.days = const {}]);

  List<Moment> on(String day) => days[day] ?? const [];
}

class MomentsNotifier extends SyncedDocNotifier<MomentsDoc> {
  MomentsNotifier() : super('moments', const MomentsDoc());

  @override
  MomentsDoc decode(Map<String, dynamic> json) => MomentsDoc({
        for (final e in (json['days'] as Map? ?? const {}).entries)
          '${e.key}': [
            for (final m in e.value as List)
              if (Moment.fromJson(Map<String, dynamic>.from(m as Map)) case final Moment moment) moment,
          ],
      });

  @override
  Map<String, dynamic> encode(MomentsDoc value) => {
        'days': {
          for (final e in value.days.entries) e.key: [for (final m in e.value) m.toJson()],
        },
      };

  Moment add(DateTime at, {String kind = 'note', String emoji = '', String text = '', String photo = ''}) {
    final m = Moment(id: 'm${at.microsecondsSinceEpoch}', at: at, kind: kind, emoji: emoji, text: text.trim(), photo: photo);
    final day = dayKey(at);
    save(MomentsDoc({
      ...state.days,
      day: [...state.on(day), m]..sort((a, b) => a.at.compareTo(b.at)),
    }));
    return m;
  }

  void remove(Moment m) {
    final day = dayKey(m.at);
    final left = state.on(day).where((x) => x.id != m.id).toList();
    save(MomentsDoc({...state.days, day: left}..removeWhere((_, v) => v.isEmpty)));
  }
}

final momentsProvider = StateNotifierProvider<MomentsNotifier, MomentsDoc>((ref) {
  ref.watch(authUserIdProvider);
  return MomentsNotifier();
});
