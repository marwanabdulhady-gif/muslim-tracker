# المحرك الأسبوعي 168 ساعة

## الثوابت

- `kHoursPerWeek = 168`.
- `kCorePrioritiesPerDay = 3` (سقف أولويات الأسبوع، لا مهمات يومية مخفية).
- `kCyclePlanningWeeks = 12` و`kCycleLengthWeeks = 13`؛ الأسبوع 13 للراحة.
- `kWeeklyReflectionMinutes = 30` و`1800` ثانية.

## بداية الأسبوع

`WeekStartDay` يدعم السبت/الأحد/الاثنين. القيمة الافتراضية السبت للتوافق مع التثبيتات القديمة. `weekStart` و`daysOf` و`offlineReview` تستقبل `start` اختياريًا.

## الحساب

`hoursRemainingInWeek` يحسب الساعات حتى بداية الأسبوع التالي، لا «بعد ستة أيام» ثابتة. الأسبوع يبدأ بـ168 ساعة ولا يصبح اليوم «ضائعًا» لأن نصفه مرّ.

## الخطة والمراجعة

- `WeeklyPlan` يحفظ `cycleStart` و`corePriorities`.
- الرابع يُرفض، والتكرارات والمعرّفات المجهولة تُنظّف.
- `startNewCycle` يمسح الأولويات ولا يمسح سجل اليوميات.
- خمس أسئلة مراجعة، ومؤقت 30 دقيقة حقيقي قابل للإيقاف مؤقت ومتابعة.
- `weeklyPlanProvider` محلي في Hive؛ لا بديل بعيد.

## الملفات

`lib/logic/weekly_engine.dart`، `lib/providers/weekly_engine_provider.dart`، `lib/widgets/weekly/weekly_review_sheet.dart`، ومعدّلات `period_summary.dart` و`offline_coach.dart` و`dashboard_screen.dart` و`period_views.dart` و`ai_widgets.dart`.

## التحقق

`test/weekly_engine_test.dart` و`test/weekly_review_sheet_test.dart`. اختبار التكرار والمعرّفات المجهولة فُصل عن تبديل الأولوية حتى لا نغيّر دلالة التبديل لحل اختبار.
