import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/companion.dart' show Say;
import 'synced_doc.dart';

/// What a school day may hold, each with a small drawing of its own.
enum KidLesson {
  arabic(Say('عربي', 'Arabic')),
  maths(Say('حساب', 'Maths')),
  science(Say('علوم', 'Science')),
  english(Say('إنجليزي', 'English')),
  religion(Say('دين', 'Religion')),
  drawing(Say('رسم', 'Drawing')),
  sport(Say('ألعاب', 'P.E.')),
  social(Say('دراسات', 'Social studies')),
  computer(Say('كمبيوتر', 'Computer'));

  final Say word;
  const KidLesson(this.word);
}

enum KidSport {
  ball(Say('كورة', 'Football')),
  swim(Say('سباحة', 'Swimming')),
  karate(Say('كاراتيه', 'Karate')),
  run(Say('جري', 'Running')),
  bike(Say('عجلة', 'Cycling'));

  final Say word;
  const KidSport(this.word);
}

/// One day of the child's week. Hours are of the afternoon, 1 to 9.
class KidDay {
  final List<KidLesson> lessons;
  final int study; // 0: none
  final KidSport? sport;
  final int sportAt;
  const KidDay({this.lessons = const [], this.study = 0, this.sport, this.sportAt = 5});

  static const most = 7; // lessons

  bool get empty => lessons.isEmpty && study == 0 && sport == null;

  KidDay copyWith({List<KidLesson>? lessons, int? study, KidSport? Function()? sport, int? sportAt}) =>
      KidDay(lessons: lessons ?? this.lessons, study: study ?? this.study, sport: sport == null ? this.sport : sport(), sportAt: sportAt ?? this.sportAt);

  Map<String, dynamic> toJson() => {
        if (lessons.isNotEmpty) 'lessons': [for (final l in lessons) l.name],
        if (study > 0) 'study': study,
        if (sport != null) ...{'sport': sport!.name, 'sportAt': sportAt},
      };

  factory KidDay.fromJson(Map<String, dynamic> j) => KidDay(
        lessons: [for (final l in (j['lessons'] as List? ?? const [])) if (KidLesson.values.asNameMap()[l] case final lesson?) lesson],
        study: j['study'] as int? ?? 0,
        sport: KidSport.values.asNameMap()[j['sport']],
        sportAt: j['sportAt'] as int? ?? 5,
      );
}

/// A row of the timetable on the wall: the day's name, and what it holds.
typedef KidRow = (String name, KidDay day);

const _dayNames = {
  DateTime.sunday: Say('الأحد', 'Sun'),
  DateTime.monday: Say('الاتنين', 'Mon'),
  DateTime.tuesday: Say('التلات', 'Tue'),
  DateTime.wednesday: Say('الأربع', 'Wed'),
  DateTime.thursday: Say('الخميس', 'Thu'),
  DateTime.friday: Say('الجمعة', 'Fri'),
  DateTime.saturday: Say('السبت', 'Sat'),
};
Say kidDayName(int weekday) => _dayNames[weekday]!;

/// The child's room: whose it is, their week, the surah on the stand and the
/// stories they have finished.
class KidRoomDoc {
  /// Null until the child has said who they are.
  final bool? girl;
  final Map<int, KidDay> week;
  final String surah;
  final List<String> stories; // the first one finished first

  /// What the parent keeps: the year the child was born, whether a girl's hair
  /// shows, in two plaits (a light scarf otherwise, as always), which of the
  /// people in «أهلي» the child is, and whether those are the mother's people.
  final int? born;
  final bool plaits;
  final String who;
  final bool? mothers;

  /// How the child dressed themselves, as in [CoachLook.encode]; empty until
  /// they do. Their age and a girl's hair stay what the parent keeps.
  final String look;
  const KidRoomDoc({this.girl, this.week = const {}, this.surah = '', this.stories = const [], this.born, this.plaits = false, this.who = '', this.mothers, this.look = ''});

  KidDay on(int weekday) => week[weekday] ?? const KidDay();

  /// The days in the order of the week, those off only when something is on.
  List<int> get days => [
        if (!on(DateTime.saturday).empty) DateTime.saturday,
        DateTime.sunday, DateTime.monday, DateTime.tuesday, DateTime.wednesday, DateTime.thursday, //
        if (!on(DateTime.friday).empty) DateTime.friday,
      ];

  List<KidRow> rows(String lang) => [for (final d in days) (kidDayName(d).of(lang), on(d))];

  bool get planned => week.values.any((d) => !d.empty);

  KidRoomDoc copyWith({bool? girl, Map<int, KidDay>? week, String? surah, List<String>? stories, int? Function()? born, bool? plaits, String? who, bool? mothers, String? look}) => KidRoomDoc(
        girl: girl ?? this.girl,
        week: week ?? this.week,
        surah: surah ?? this.surah,
        stories: stories ?? this.stories,
        born: born == null ? this.born : born(),
        plaits: plaits ?? this.plaits,
        who: who ?? this.who,
        mothers: mothers ?? this.mothers,
        look: look ?? this.look,
      );

  Map<String, dynamic> toJson() => {
        if (girl != null) 'girl': girl,
        'week': {for (final e in week.entries) if (!e.value.empty) '${e.key}': e.value.toJson()},
        'surah': surah,
        'stories': stories,
        if (born != null) 'born': born,
        if (plaits) 'plaits': true,
        if (who.isNotEmpty) 'who': who,
        if (mothers != null) 'mothers': mothers,
        if (look.isNotEmpty) 'look': look,
      };

  factory KidRoomDoc.fromJson(Map<String, dynamic> j) => KidRoomDoc(
        girl: j['girl'] as bool?,
        week: {
          for (final e in (j['week'] as Map? ?? const {}).entries)
            if (int.tryParse('${e.key}') case final d? when d >= 1 && d <= 7) d: KidDay.fromJson(Map<String, dynamic>.from(e.value as Map)),
        },
        surah: j['surah'] as String? ?? '',
        stories: [for (final s in (j['stories'] as List? ?? const [])) '$s'],
        born: j['born'] as int?,
        plaits: j['plaits'] == true,
        who: j['who'] as String? ?? '',
        mothers: j['mothers'] as bool?,
        look: j['look'] as String? ?? '',
      );
}

class KidRoomNotifier extends SyncedDocNotifier<KidRoomDoc> {
  KidRoomNotifier() : super('kidRoom', const KidRoomDoc());

  @override
  KidRoomDoc decode(Map<String, dynamic> json) => KidRoomDoc.fromJson(json);

  @override
  Map<String, dynamic> encode(KidRoomDoc value) => value.toJson();

  void setGirl(bool girl) => save(state.copyWith(girl: girl));
  void setBorn(int? year) => save(state.copyWith(born: () => year));
  void setPlaits(bool on) => save(state.copyWith(plaits: on));
  void setWho(String id) => save(state.copyWith(who: id));
  void setMothers(bool hers) => save(state.copyWith(mothers: hers));
  void setLook(String look) => save(state.copyWith(look: look));
  void setDay(int weekday, KidDay day) => save(state.copyWith(week: {...state.week, weekday: day}));
  void setSurah(String surah) => save(state.copyWith(surah: surah));
  void addStory(String name) => save(state.copyWith(stories: [...state.stories, name.trim()]));
  void removeStory(int at) => save(state.copyWith(stories: [...state.stories]..removeAt(at)));
}

final kidRoomProvider = StateNotifierProvider<KidRoomNotifier, KidRoomDoc>((ref) {
  ref.watch(authUserIdProvider);
  return KidRoomNotifier();
});
