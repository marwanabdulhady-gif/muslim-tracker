import 'package:hive/hive.dart';

part 'daily_entry.g.dart';

@HiveType(typeId: 1)
class PrayerDetails extends HiveObject {
  @HiveField(0)
  bool sunnahBefore;
  
  @HiveField(1)
  bool fard;
  
  @HiveField(2)
  bool sunnahAfter;
  
  @HiveField(3)
  bool onTime;

  PrayerDetails({
    this.sunnahBefore = false,
    this.fard = false,
    this.sunnahAfter = false,
    this.onTime = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'sunnahBefore': sunnahBefore,
      'fard': fard,
      'sunnahAfter': sunnahAfter,
      'onTime': onTime,
    };
  }

  factory PrayerDetails.fromJson(Map<String, dynamic> json) {
    return PrayerDetails(
      sunnahBefore: json['sunnahBefore'] ?? false,
      fard: json['fard'] ?? false,
      sunnahAfter: json['sunnahAfter'] ?? false,
      onTime: json['onTime'] ?? false,
    );
  }
  
  PrayerDetails copyWith({
    bool? sunnahBefore,
    bool? fard,
    bool? sunnahAfter,
    bool? onTime,
  }) {
    return PrayerDetails(
      sunnahBefore: sunnahBefore ?? this.sunnahBefore,
      fard: fard ?? this.fard,
      sunnahAfter: sunnahAfter ?? this.sunnahAfter,
      onTime: onTime ?? this.onTime,
    );
  }
}

@HiveType(typeId: 2)
class DailyEntry extends HiveObject {
  @HiveField(0)
  String id; // Date key "YYYY-MM-DD"
  
  @HiveField(1)
  bool quranRead;
  
  @HiveField(2)
  int quranPages;
  
  @HiveField(3)
  Map<String, PrayerDetails> prayerStatus;
  
  @HiveField(4)
  Map<String, bool> azkar;
  
  @HiveField(5)
  String knowledgeTask;
  
  @HiveField(6)
  bool knowledgeCompleted;
  
  @HiveField(7)
  int fitnessDuration;
  
  @HiveField(8)
  int selfCareProgress;
  
  @HiveField(9)
  String mainTask;
  
  @HiveField(10)
  bool mainTaskCompleted;
  
  @HiveField(11)
  bool silatRahim;
  
  @HiveField(12)
  Map<String, bool> roleSpecificTasks;
  
  @HiveField(13)
  int waterIntake;
  
  @HiveField(14)
  String childMood;
  @HiveField(15)
  String quranSurah;

  @HiveField(16)
  int quranJuz;

  @HiveField(17)
  String familyTiesName;

  @HiveField(18)
  String fitnessActivity;

  /// Salawat on the Prophet ﷺ said today (tap counter).
  @HiveField(19, defaultValue: 0)
  int salawatCount;

  /// Evening reflection (muhasaba) written in the journal.
  @HiveField(20, defaultValue: '')
  String reflection;

  DailyEntry({
    required this.id,
    this.quranRead = false,
    this.quranPages = 0,
    Map<String, PrayerDetails>? prayerStatus,
    Map<String, bool>? azkar,
    this.knowledgeTask = '',
    this.knowledgeCompleted = false,
    this.fitnessDuration = 0,
    this.selfCareProgress = 0,
    this.mainTask = '',
    this.mainTaskCompleted = false,
    this.silatRahim = false,
    Map<String, bool>? roleSpecificTasks,
    this.waterIntake = 0,
    this.childMood = 'happy',
    this.quranSurah = '',
    this.quranJuz = 0,
    this.familyTiesName = '',
    this.fitnessActivity = '',
    this.salawatCount = 0,
    this.reflection = '',
  })  : prayerStatus = prayerStatus ?? _defaultPrayerStatus(),
        azkar = azkar ?? {'morning': false, 'evening': false},
        roleSpecificTasks = roleSpecificTasks ?? {};

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'quranRead': quranRead,
      'quranPages': quranPages,
      'prayerStatus': prayerStatus.map((key, value) => MapEntry(key, value.toJson())),
      'azkar': azkar,
      'knowledgeTask': knowledgeTask,
      'knowledgeCompleted': knowledgeCompleted,
      'fitnessDuration': fitnessDuration,
      'selfCareProgress': selfCareProgress,
      'mainTask': mainTask,
      'mainTaskCompleted': mainTaskCompleted,
      'silatRahim': silatRahim,
      'roleSpecificTasks': roleSpecificTasks,
      'waterIntake': waterIntake,
      'childMood': childMood,
      'quranSurah': quranSurah,
      'quranJuz': quranJuz,
      'familyTiesName': familyTiesName,
      'fitnessActivity': fitnessActivity,
      'salawatCount': salawatCount,
      'reflection': reflection,
    };
  }

  factory DailyEntry.fromJson(Map<String, dynamic> json) {
    return DailyEntry(
      id: json['id'] ?? '',
      quranRead: json['quranRead'] ?? false,
      quranPages: json['quranPages'] ?? 0,
      prayerStatus: (json['prayerStatus'] as Map<String, dynamic>?)?.map(
        (key, value) => MapEntry(key, PrayerDetails.fromJson(value)),
      ),
      azkar: (json['azkar'] as Map<String, dynamic>?)?.map(
        (key, value) => MapEntry(key, value as bool),
      ),
      knowledgeTask: json['knowledgeTask'] ?? '',
      knowledgeCompleted: json['knowledgeCompleted'] ?? false,
      fitnessDuration: json['fitnessDuration'] ?? 0,
      selfCareProgress: json['selfCareProgress'] ?? 0,
      mainTask: json['mainTask'] ?? '',
      mainTaskCompleted: json['mainTaskCompleted'] ?? false,
      silatRahim: json['silatRahim'] ?? false,
      roleSpecificTasks: (json['roleSpecificTasks'] as Map<String, dynamic>?)?.map(
        (key, value) => MapEntry(key, value as bool),
      ),
      waterIntake: json['waterIntake'] ?? 0,
      childMood: json['childMood'] ?? 'happy',
      quranSurah: json['quranSurah'] ?? '',
      quranJuz: json['quranJuz'] ?? 0,
      familyTiesName: json['familyTiesName'] ?? '',
      fitnessActivity: json['fitnessActivity'] ?? '',
      salawatCount: json['salawatCount'] ?? 0,
      reflection: json['reflection'] ?? '',
    );
  }

  /// Returns a copy with only the given fields changed (nothing gets dropped).
  DailyEntry copyWith({
    String? id,
    bool? quranRead,
    int? quranPages,
    Map<String, PrayerDetails>? prayerStatus,
    Map<String, bool>? azkar,
    String? knowledgeTask,
    bool? knowledgeCompleted,
    int? fitnessDuration,
    int? selfCareProgress,
    String? mainTask,
    bool? mainTaskCompleted,
    bool? silatRahim,
    Map<String, bool>? roleSpecificTasks,
    int? waterIntake,
    String? childMood,
    String? quranSurah,
    int? quranJuz,
    String? familyTiesName,
    String? fitnessActivity,
    int? salawatCount,
    String? reflection,
  }) {
    return DailyEntry(
      id: id ?? this.id,
      quranRead: quranRead ?? this.quranRead,
      quranPages: quranPages ?? this.quranPages,
      prayerStatus: prayerStatus ?? this.prayerStatus,
      azkar: azkar ?? this.azkar,
      knowledgeTask: knowledgeTask ?? this.knowledgeTask,
      knowledgeCompleted: knowledgeCompleted ?? this.knowledgeCompleted,
      fitnessDuration: fitnessDuration ?? this.fitnessDuration,
      selfCareProgress: selfCareProgress ?? this.selfCareProgress,
      mainTask: mainTask ?? this.mainTask,
      mainTaskCompleted: mainTaskCompleted ?? this.mainTaskCompleted,
      silatRahim: silatRahim ?? this.silatRahim,
      roleSpecificTasks: roleSpecificTasks ?? this.roleSpecificTasks,
      waterIntake: waterIntake ?? this.waterIntake,
      childMood: childMood ?? this.childMood,
      quranSurah: quranSurah ?? this.quranSurah,
      quranJuz: quranJuz ?? this.quranJuz,
      familyTiesName: familyTiesName ?? this.familyTiesName,
      fitnessActivity: fitnessActivity ?? this.fitnessActivity,
      salawatCount: salawatCount ?? this.salawatCount,
      reflection: reflection ?? this.reflection,
    );
  }

  static Map<String, PrayerDetails> _defaultPrayerStatus() {
    return {
      'fajr': PrayerDetails(),
      'duha': PrayerDetails(),
      'dhuhr': PrayerDetails(),
      'asr': PrayerDetails(),
      'maghrib': PrayerDetails(),
      'isha': PrayerDetails(),
      'witr': PrayerDetails(),
    };
  }

  static DailyEntry createDefault(String dateId, {String? knowledgeTask, String? mainTask}) {
    return DailyEntry(
      id: dateId,
      knowledgeTask: knowledgeTask ?? '',
      mainTask: mainTask ?? '',
      roleSpecificTasks: {
        'callParents': false,
        'visitParents': false,
        'duaaParents': false,
        'helpParents': false,
        'remindParents': false,
        'cleaning': false,
        'cooking': false,
        'laundry': false,
        'childcare': false,
        'groceries': false,
        'organizing': false,
        'nap': false,
        'food': false,
        'play': false,
        'homework': false,
        'reading': false,
        'helping': false,
      },
    );
  }
}
