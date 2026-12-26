library;

/// A prayer is an anchor for attention, not a promise about someone's brain,
/// hormones, or biological performance. Each anchor offers two small routines;
/// the person chooses one. These are design opportunities, not religious rules.
class PrayerRoutine {
  final String id;
  final String labelKey;
  final String actionKey;

  const PrayerRoutine(this.id, this.labelKey, this.actionKey);
}

class PrayerAnchorSpec {
  final String prayerKey;
  final String titleKey;
  final List<PrayerRoutine> routines;

  const PrayerAnchorSpec(this.prayerKey, this.titleKey, this.routines);

  String get defaultRoutineId => routines.first.id;
}

const List<PrayerAnchorSpec> prayerAnchorSpecs = <PrayerAnchorSpec>[
  PrayerAnchorSpec('fajr', 'fajr', <PrayerRoutine>[
    PrayerRoutine('intention', 'anchorFajrIntention', 'anchorFajrIntentionAction'),
    PrayerRoutine('quran', 'anchorFajrQuran', 'anchorFajrQuranAction'),
  ]),
  PrayerAnchorSpec('dhuhr', 'dhuhr', <PrayerRoutine>[
    PrayerRoutine('review', 'anchorDhuhrReview', 'anchorDhuhrReviewAction'),
    PrayerRoutine('priority', 'anchorDhuhrPriority', 'anchorDhuhrPriorityAction'),
  ]),
  PrayerAnchorSpec('asr', 'asr', <PrayerRoutine>[
    PrayerRoutine('energy', 'anchorAsrEnergy', 'anchorAsrEnergyAction'),
    PrayerRoutine('family', 'anchorAsrFamily', 'anchorAsrFamilyAction'),
  ]),
  PrayerAnchorSpec('maghrib', 'maghrib', <PrayerRoutine>[
    PrayerRoutine('reflection', 'anchorMaghribReflection', 'anchorMaghribReflectionAction'),
    PrayerRoutine('gratitude', 'anchorMaghribGratitude', 'anchorMaghribGratitudeAction'),
  ]),
  PrayerAnchorSpec('isha', 'isha', <PrayerRoutine>[
    PrayerRoutine('closure', 'anchorIshaClosure', 'anchorIshaClosureAction'),
    PrayerRoutine('prepare', 'anchorIshaPrepare', 'anchorIshaPrepareAction'),
  ]),
];

PrayerAnchorSpec? prayerAnchorSpec(String prayerKey) {
  for (final spec in prayerAnchorSpecs) {
    if (spec.prayerKey == prayerKey) return spec;
  }
  return null;
}

/// The selected routine, or the first small routine when no choice was saved.
PrayerRoutine? prayerRoutineFor(String prayerKey, String? routineId) {
  final spec = prayerAnchorSpec(prayerKey);
  if (spec == null) return null;
  for (final routine in spec.routines) {
    if (routine.id == routineId) return routine;
  }
  return spec.routines.first;
}
