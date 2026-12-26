# معمارية Flutter — Flutter Architecture (Phase 13)

**الفرع:** `arena/9ea1a220-muslim-tracker` · **HEAD:** `75b04db` · **التاريخ:** ٢٠٢٦-١٢-٢٥

---

## 1. الشجرة

```
lib/                                    128 ملف Dart · ~35,700 سطر
├── main.dart                           الإقلاع والتهيئة
├── config/                             إعداد Supabase
├── data/                               بيانات ثابتة (+ docs/, family/)
│   ├── cities.dart                     ٣٢ مدينة + اختيار طريقة الحساب بالإقليم
│   └── quran_data.dart                 نص قرآني
├── factories/                          مصانع
├── l10n/app_localizations.dart         **٩٥٢ مفتاح × لغتين، متطابقة**
├── logic/                              **٢١ ملف منطق محض — بلا Flutter UI**
│   ├── prayer_schedule.dart            حساب المواقيت (محلي بالكامل)
│   ├── prayer_settings.dart            ★ جديد: المذهب + خطوط العرض العليا
│   ├── digital_wellbeing.dart          ★ جديد: وقت كرّاستي
│   ├── deed_metaphor.dart              استعارات النموّ بمصادرها
│   ├── seasonal_resolver.dart          محرّك المواسم الهجرية
│   ├── dialect_profile.dart            ٩ لهجات
│   ├── cycle_care.dart · friday.dart · khatma.dart · day_score.dart · insights.dart
│   ├── coach_persona.dart · tone_profile.dart · habit_reminders.dart · woop_plan.dart
│   └── bank_sms.dart · day_log.dart · offline_coach.dart · period_summary.dart · self_care.dart
├── models/                             DailyEntry · GamificationStats · UserRole (+ .g.dart)
├── providers/                          **١٥ provider** (+ guest_mode_provider ★ جديد)
├── screens/                            ٩ ملفات
├── services/                           ١٢ خدمة (+ local_model/)
├── theme/                              app_tokens · app_palette · app_themes
└── widgets/                            **٤٩ ملفًا في ١٧ مجلدًا**
    ├── journal/                        كراسة: ورق · زخرفة · أيقونات مرسومة · غلاف
    ├── ui/                             بطاقات · حركة · حديقة · خريطة مدينة · كوب ماء
    ├── ai/ · dashboard/ · family/ · fitness/ · heart/ · knowledge/ · money/
    ├── onboarding/ · periods/ · print/ · selfcare/ · settings/ · illustrations/

test/                                   **٣٠ ملف اختبار**
android/ · ios? · .github/workflows/    build-apk.yml · build-play-bundle.yml
docs/                                   ★ ١٨ وثيقة (انظر §6)
```

---

## 2. الطبقات

```
┌──────────────────────────────────────────────────────────────┐
│  widgets/ + screens/        واجهة فقط                        │
├──────────────────────────────────────────────────────────────┤
│  providers/                 Riverpod — الحالة                 │
├──────────────────────────────────────────────────────────────┤
│  logic/                     **منطق محض، قابل للاختبار بلا UI**│
├──────────────────────────────────────────────────────────────┤
│  services/                  إشعارات · موقع · نسخ · مدرّب محلي │
├──────────────────────────────────────────────────────────────┤
│  data/ + models/ + Hive     التخزين المحلي                    │
└──────────────────────────────────────────────────────────────┘
                          ↓ (اختياري تمامًا بعد fef3f64)
                        Supabase
```

**نقطة قوّة حقيقية:** `lib/logic/` **بلا أي استيراد Flutter UI** في أغلب ملفاته — وده اللي
خلّى `prayer_settings.dart` و`digital_wellbeing.dart` يتكتبوا ويتختبروا **بلا شاشة**.

---

## 3. القرارات المعمارية المُتَّخذة (ومبرّراتها)

| القرار | المبرّر | البديل المرفوض |
|---|---|---|
| **Riverpod** | ١٥ provider، بلا boilerplate، قابل للاختبار | Bloc (أثقل) · Provider (أضعف) |
| **Hive** | خفيف، محلي، **بلا استعلامات مركّبة مطلوبة** | Drift/SQLite (بلا مبرّر) |
| **لا router** | التنقّل بسيط والعمق ٢–٣ | `go_router` — **مرفوض الآن**، لكنه شرط للـ deep links في Phase 10 |
| **حساب المواقيت محليًا (`adhan`)** | **صفر شبكة، صفر إذن موقع إجباري** | AlAdhan API — **مرفوض**: شبكة + خصوصية |
| **٦ خطوط OFL مدمجة** | **أول رسم بلا اتصال** | `google_fonts` — **مُشال بالفعل** |
| **النموذج يُنزَّل لا يُدمَج** | حجم الـ APK ~٧٢ ميجا بدل ~١٤٦ | تضمين GGUF — **مرفوض** |
| **توجيه على الجهاز** (`llamadart` + llama.cpp) | **بلا مفتاح API، بلا خادم استدلال** | سحابة — انظر `ai-integration-architecture.md` |
| **inexact notifications** | **بلا صلاحية exact alarm** | exact — **مرفوض** (وأزلنا الصلاحية من المانيفست) |

---

## 4. نقاط الضعف المقيسة — بصراحة

| # | الضعف | القياس | الأثر |
|---|---|---|---|
| ١ | **مفيش router** | `home: const AuthWrapper()` | **يمنع الروابط العميقة** المطلوبة في Phase 10 |
| ٢ | **مفيش حقن اعتماديات** | توصيل علوي في `main()` | الاختبارات محتاجة `Supabase.initialize` وهمي |
| ٣ | **`main()` بيعمل ٥ عمليات قبل `runApp`** | `Supabase.initialize` · `Hive.initFlutter` · ٤ adapters · ٤ boxes · `NotificationService.init` | **زمن الإقلاع** — انظر `performance-audit.md` |
| ٤ | **`ai_widgets.dart` ~١٤٣٠ سطر** | ملف واحد فيه ٦ مكوّنات | صيانة |
| ٥ | **`settings_screen.dart` فيه ١٤ قسمًا** | — | اختبار الجدة |
| ٦ | **مفيش اختبار migration** | — | **أخطر فجوة** — `database-architecture.md` |
| ٧ | **`hive ^2.2.3` متوقّف** | — | خطر صيانة طويل المدى |

---

## 5. ما تغيّر في هذا الفرع

| الـ commit | التغيير |
|---|---|
| `fef3f64` | **الحساب بقى اختياري** — `guest_mode_provider.dart` + `AuthWrapper` + `LoginScreen` + الإعدادات |
| `fd1337f` | **١٢ تسمية للعدّاد** بدل ٧ + إصلاح تسمية الطفل |
| `be90bf8` | **المذهب قابل للاختيار** + قاعدة خطوط العرض — `prayer_settings.dart` + `madhab_card.dart` + رسمتان جديدتان |
| `52b8c8b` | إصلاح اختبار كان بيقفل صندوق Hive |
| `38a75e5` | **الرفاهية الرقمية** — `digital_wellbeing.dart` |
| `47cdeb2`/`75b04db` | **إزالة صلاحية `SCHEDULE_EXACT_ALARM` غير المستخدمة** + `permissions_test.dart` |

**الجديد في الشجرة:** ملفان في `logic/`، ملف في `providers/`، ملف في `widgets/settings/`، **٥ ملفات اختبار**، **١٩ مفتاح ترجمة × ٢**.

---

## 6. وثائق هذا المجلد

`product-audit` · `ux-audit` · `grandma-test` · `design-system` · `visual-research` ·
`flutter-architecture` · `performance-audit` · `app-size-optimization` · `database-architecture` ·
`gamification-system` · `islamic-content-research` · `localization-strategy` ·
`voice-and-audio-architecture` · `digital-wellbeing` · `ai-integration-architecture` ·
`seasonal-themes` · `roadmap` · `hill-climbing-log` · `dependency-audit` · `benchmarks` · `references`
