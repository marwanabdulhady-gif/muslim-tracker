import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'synced_doc.dart';

/// The four moments of the day you check in on your mood.
class MoodSlot {
  final String id;
  final String emoji;
  final String labelKey;
  final int fromHour; // the slot starts at this hour
  const MoodSlot(this.id, this.emoji, this.labelKey, this.fromHour);
}

const moodSlots = [
  MoodSlot('morning', '🌅', 'slotMorning', 0),
  MoodSlot('noon', '☀️', 'slotNoon', 12),
  MoodSlot('afternoon', '🌤️', 'slotAfternoon', 15),
  MoodSlot('night', '🌙', 'slotNight', 19),
];

/// The slot that "now" falls in.
MoodSlot currentMoodSlot(DateTime now) => moodSlots.lastWhere((s) => now.hour >= s.fromHour);

/// One mood choice: emoji, label and a 1–4 score for trends.
class MoodOption {
  final String emoji;
  final String labelKey;
  final int score;
  const MoodOption(this.emoji, this.labelKey, this.score);
}

const adultMoods = [
  MoodOption('😄', 'moodGreat', 4),
  MoodOption('🙂', 'moodGood', 3),
  MoodOption('😐', 'moodMeh', 2),
  MoodOption('😔', 'moodLow', 1),
];

const kidMoods = [
  MoodOption('😊', 'moodHappy', 4),
  MoodOption('😐', 'moodMeh', 2),
  MoodOption('😢', 'moodSad', 1),
  MoodOption('😴', 'moodSleepy', 2),
];

int moodScore(String emoji) {
  for (final m in [...adultMoods, ...kidMoods]) {
    if (m.emoji == emoji) return m.score;
  }
  return 0;
}

/// An action to renew one's intention for, with a suggested intention.
class NiyyahItem {
  final String key;
  final String emoji;
  final String ar, en; // the action
  final String intentAr, intentEn; // the intention
  const NiyyahItem(this.key, this.emoji, this.ar, this.en, this.intentAr, this.intentEn);

  String name(String lang) => lang == 'ar' ? ar : en;
  String intent(String lang) => lang == 'ar' ? intentAr : intentEn;

  Map<String, dynamic> toJson() => {'key': key, 'emoji': emoji, 'name': ar, 'intent': intentAr};
  factory NiyyahItem.custom(Map<String, dynamic> j) {
    final n = j['name'] as String? ?? '';
    final i = j['intent'] as String? ?? '';
    return NiyyahItem(j['key'] as String, j['emoji'] as String? ?? '✨', n, n, i, i);
  }
}

const builtInNiyyat = [
  NiyyahItem('prayer', '🕌', 'الصلاة', 'Prayer', 'أصلّي طاعةً لله وشكرًا على نعمه، وأقف بين يديه كأنها آخر صلاة.',
      'I pray to obey Allah and thank Him, as if it were my last prayer.'),
  NiyyahItem('quran', '📖', 'القرآن', 'Quran', 'أقرأ لأتدبّر وأعمل بما أقرأ، وليكون القرآن شفيعًا لي.',
      'I read to reflect and act on it, so the Quran intercedes for me.'),
  NiyyahItem('work', '💼', 'الشغل', 'Work', 'أشتغل لأعفّ نفسي وأهلي، وأتقن عملي لأن الله يحب الإتقان، وأنفع الناس.',
      'I work to provide for my family, do it well because Allah loves excellence, and benefit people.'),
  NiyyahItem('learn', '📚', 'العلم', 'Learning', 'أتعلّم لأرفع الجهل عن نفسي وأنفع غيري، ويكون علمي طريقًا للجنة.',
      'I learn to lift ignorance from myself, benefit others, and walk a path to Jannah.'),
  NiyyahItem('family', '👨‍👩‍👧', 'الأهل', 'Family', 'أبرّ أهلي وأُدخل السرور عليهم ابتغاء وجه الله، وخيركم خيركم لأهله.',
      'I am good to my family seeking Allah\'s pleasure — the best of you are best to their families.'),
  NiyyahItem('sport', '🏃', 'الرياضة', 'Exercise', 'أقوّي جسمي لأتقوّى على الطاعة؛ المؤمن القوي خير وأحب إلى الله.',
      'I strengthen my body for worship — the strong believer is better and more beloved to Allah.'),
  NiyyahItem('food', '🍽️', 'الأكل', 'Eating', 'آكل باسم الله لأتقوّى على طاعته، وأحمده على رزقه.',
      'I eat in Allah\'s name to have strength for obeying Him, and thank Him for His provision.'),
  NiyyahItem('sleep', '😴', 'النوم', 'Sleep', 'أنام لأقوم نشيطًا للفجر وللعمل، وأحتسب نومتي كما أحتسب قومتي.',
      'I sleep to wake up fresh for Fajr and work, seeking reward in my rest too.'),
  NiyyahItem('help', '🤲', 'مساعدة الناس', 'Helping others', 'أساعد ابتغاء وجه الله، والله في عون العبد ما كان العبد في عون أخيه.',
      'I help for Allah\'s sake — Allah helps a servant as long as he helps his brother.'),
];

/// Mood check-ins and renewed intentions, per day.
class HeartDoc {
  final Map<String, Map<String, String>> moods; // day → slot → emoji
  final Map<String, List<String>> niyyah; // day → item keys renewed
  final List<NiyyahItem> custom;

  const HeartDoc({this.moods = const {}, this.niyyah = const {}, this.custom = const []});

  Map<String, String> moodsOn(String day) => moods[day] ?? const {};
  Set<String> renewedOn(String day) => (niyyah[day] ?? const []).toSet();
  List<NiyyahItem> get items => [...builtInNiyyat, ...custom];

  /// Latest mood logged that day, or null.
  String? lastMood(String day) {
    final m = moodsOn(day);
    for (final s in moodSlots.reversed) {
      if (m[s.id] != null) return m[s.id];
    }
    return null;
  }

  /// Average 1–4 mood score that day (0 = nothing logged).
  double avgScore(String day) {
    final v = moodsOn(day).values.map(moodScore).where((s) => s > 0).toList();
    return v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;
  }

  Map<String, dynamic> toJson() => {
        'moods': moods,
        'niyyah': niyyah,
        'custom': [for (final c in custom) c.toJson()],
      };

  factory HeartDoc.fromJson(Map<String, dynamic> j) => HeartDoc(
        moods: {
          for (final e in (j['moods'] as Map? ?? {}).entries)
            e.key as String: Map<String, String>.from(e.value as Map),
        },
        niyyah: {
          for (final e in (j['niyyah'] as Map? ?? {}).entries) e.key as String: List<String>.from(e.value as List),
        },
        custom: [for (final c in (j['custom'] as List? ?? [])) NiyyahItem.custom(Map<String, dynamic>.from(c as Map))],
      );
}

class HeartNotifier extends SyncedDocNotifier<HeartDoc> {
  HeartNotifier() : super('heart', const HeartDoc());

  @override
  HeartDoc decode(Map<String, dynamic> json) => HeartDoc.fromJson(json);

  @override
  Map<String, dynamic> encode(HeartDoc value) => value.toJson();

  /// Sets (or clears, when the same emoji is tapped again) a mood check-in.
  void setMood(String day, String slot, String emoji) {
    final m = {...state.moods};
    final dayMap = {...m[day] ?? {}};
    if (dayMap[slot] == emoji) {
      dayMap.remove(slot);
    } else {
      dayMap[slot] = emoji;
    }
    m[day] = dayMap;
    save(HeartDoc(moods: m, niyyah: state.niyyah, custom: state.custom));
  }

  /// Marks an intention renewed (or un-marks it). Returns true when renewed.
  bool toggleNiyyah(String day, String key) {
    final n = {...state.niyyah};
    final list = [...n[day] ?? <String>[]];
    final renewed = !list.contains(key);
    renewed ? list.add(key) : list.remove(key);
    n[day] = list;
    save(HeartDoc(moods: state.moods, niyyah: n, custom: state.custom));
    return renewed;
  }

  void addCustom(String name, String intent, String emoji) {
    final item = NiyyahItem('c${DateTime.now().microsecondsSinceEpoch}', emoji, name, name, intent, intent);
    save(HeartDoc(moods: state.moods, niyyah: state.niyyah, custom: [...state.custom, item]));
  }

  void removeCustom(String key) {
    save(HeartDoc(moods: state.moods, niyyah: state.niyyah, custom: state.custom.where((c) => c.key != key).toList()));
  }

  /// Undo a delete: the same custom intention, renewed-days history intact
  /// (removeCustom never touched it).
  void restoreCustom(NiyyahItem item) {
    if (state.custom.any((c) => c.key == item.key)) return;
    save(HeartDoc(moods: state.moods, niyyah: state.niyyah, custom: [...state.custom, item]));
  }
}

final heartProvider = StateNotifierProvider<HeartNotifier, HeartDoc>((ref) {
  ref.watch(authUserIdProvider);
  return HeartNotifier();
});
