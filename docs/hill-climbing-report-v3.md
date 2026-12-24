# تقرير Hill Climbing v3 — تدقيق عميق وتصحيح وتطوير PR #32 (كراستي / Korrasti)

**التاريخ:** 2026-12-24 · **الفرع:** `arena/df8290d0-muslim-tracker` (PR #32) · **أداة التحقق:** Flutter 3.50.0 / Dart 3.14.0

> هذا التقرير يستكمل `docs/hill-climbing-report-v2.md` **بعد فحص فعلي بالكود والأدوات** (تحليل حقيقي، اختبارات فعلية، حساب تباين WCAG رياضيًا، وفحص مستودعات `hermes-agent` و`Bakeeza` و`tilawa` و`Roamies`).

---

## 1) أخطاء حقيقية اكتشفناها في PR #32 وأصلحناها ✅

| # | المشكلة في PR #32 | الأثر | الإصلاح |
|---|---|---|---|
| 1 | `unused_import` في `lib/providers/seasonal_provider.dart:1` | **أوقف CI `checks` بالفعل** (exit code 1) | حذف استيراد `package:flutter/material.dart` |
| 2 | `build-apk.yml` جمع `--split-per-abi` + `--obfuscate --split-debug-info` + `--analyze-size` | **كان سيفشل البناء حتماً** (Flutter يمنع جمع `--analyze-size` مع `--split-per-abi` أو `--split-debug-info`) | فصل خطوة `--analyze-size --target-platform android-arm64 --code-size-directory=build/size` كخطوة مستقلة non-blocking |
| 3 | `build-play-bundle.yml` جمع `--split-debug-info` + `--analyze-size` | **كان سيفشل البناء حتماً** | حذف `--analyze-size` من أمر `appbundle` وإضافة `build/symbols/**` للـ artifact |
| 4 | فشل اختبار `test/seasonal_resolver_test.dart:139` | مرّر `hijriDay(9, 27)` الساعة `20:00` (بعد المغرب!) فالتفّ لليلة **28** الزوجية | تصحيح الاختبار لـ `hijriDay(9, 26)` الساعة `20:00` + إضافة اختبارات rollover والتفرقة بين ليلة/يوم عرفة وعيد/تشريق |
| 5 | `BlendMode.clear` بدون `saveLayer` في `seasonal_ornament.dart` | كان يقطع **ثقبًا أسود** عبر الخلفية كلها تحت الهلال | استبداله بـ `Path.combine(PathOperation.difference, outer, inner)` — أسرع وبلا `saveLayer` |
| 6 | **فشل تباين WCAG AA** في الوضع النهاري للمواسم (`app_themes.dart` ربط `pen` بـ `dress.accent`) | رمضان `1.70:1`، العشر الأواخر `1.34:1`، عيد الفطر `2.26:1`، ذو الحجة `3.30:1`، عيد الأضحى `3.02:1` — نصوص غير مقروءة! | فصل `pen` (قراءة ≥ 5.5:1) عن `accent` (زخرفة ذهبية) + تناغم `card` / `cardAlt` / `ruled` / `ink` / `heroGradient` |
| 7 | `SeasonalNotifier` لم يحفظ `pinnedEvent` في Hive ولم يمرر `maghrib` الفعلي ولم يتفاعل مع تغيير `seasonalModeProvider` | إعادة التشغيل تضيع التثبيت، والمغرب كان دائمًا `18:00` | إعادة بنائه بـ `seasonalPinnedProvider` + `hijriOffsetProvider` + `seasonalProvider` يقرأ `PrayerSchedule.of(city, now).maghrib` |
| 8 | دقة دينية وبصرية: `"يوم عرفة — ليلة الوقوف"` و`"أيام الحج"`، وعلامة عرفة مربوطة بـ `progress >= 0.9`، والتشريق يظهر يوم العيد 10 | تعبير غير دقيق + زخرفة تظهر خطأ | تفريق `"ليلة عرفة"` عن `"يوم عرفة"` و`"العشر من ذي الحجة"`، وتمرير `isArafah` و`tashreeqDay` عبر `SeasonalDecor` |
| 9 | أجزاء كانت "مخطّطة" ولم تُربط | البانر ونجوم العشر الأواخر واختيار اسم العدّاد والموسم غير ظاهرة للمستخدم | ربط `SeasonalOrnamentLayer` و`TenNightsStars` و`rewardTermProvider` في `HeroHeader` و`WeekView` + بطاقتين نظيفتين في `SettingsScreen` |

---

## 2) تصحيحات رقمية لتقرير v2 (بعد القياس الفعلي)

| المقياس | ما ذكره v2 | القياس الفعلي بالكود |
|---|---|---|
| عدد الاختبارات قبل الإضافة | 269+ | **132** (131 نجح، 1 فشل في `seasonal_resolver_test`) |
| `ref.watch(` مقابل `.select(` | 119 مقابل 16 | **158** مقابل **16** |
| `ListView(` بدون builder | 4 | **5** (`ai_widgets`, `money_widgets`, `fitness_widgets`, `child_factory`, `adult_factory`) |
| `RepaintBoundary` في `lib/` | 4 | **2** ودجات (`islamic_pattern`, `illustrations/base`) + `RenderRepaintBoundary` في `offscreen.dart` |
| `Isolate.run` / `compute(` | 0 | **0** (مطابق) |
| ملفات PR #25 | 100 ملف | **173 ملف** (`+20,267 / -1,892`) |
| `llamadart` `cpu_profile: compact` | مفترض | **مؤكد** في `llamadart-0.26.2/lib/src/hook/native_bundle_config.dart` لـ `android-arm64` |
| `assets/fonts/` العربية | 111+ حرف | **مؤكد:** `ArefRuqaa` و`Marhey` يحتويان على **11/11 تشكيل**، **10/10 أرقام عربية شرقية**، **37/37 حرفًا عربيًا**، وعلامات `،؛؟«»ـٰ` كاملة |

---

## 3) جدول فحص تباين WCAG AA للألوان الموسمية (قبل ← بعد)

| الموسم / الوضع | `pen` على `paper` (قبل) | `pen` على `paper` (بعد) | الحالة |
|---|---|---|---|
| رمضان نهاري | `#E9B949` → **1.70:1** ❌ | `#4A3D8F` → **8.28:1** | ✅ AAA |
| العشر الأواخر نهاري | `#FFD166` → **1.34:1** ❌ | `#3B2F78` → **10.47:1** | ✅ AAA |
| عيد الفطر نهاري | `#C9A227` → **2.26:1** ❌ | `#1B6B4F` → **6.01:1** | ✅ AA |
| ذو الحجة نهاري | `#B7791F` → **3.30:1** ⚠️ | `#8A5610` → **5.57:1** | ✅ AA |
| عيد الأضحى نهاري | `#C97B2A` → **3.02:1** ⚠️ | `#8E4914` → **6.16:1** | ✅ AA |
| ذو الحجة ليلي | `#B7791F` → 5.02:1 | `#E5B454` → **9.56:1** | ✅ AAA |
| عيد الأضحى ليلي | `#C97B2A` → 5.73:1 | `#E9A258` → **8.81:1** | ✅ AAA |

*(مثبّت تلقائيًا داخل `test/seasonal_palettes_test.dart` لكل موسم × نهاري/ليلي على `paper` و`card`.)*

---

## 4) استدراك جوهري: **Hermes Agent (`NousResearch/hermes-agent`)** ≠ Meta Hermes

تقرير v2 حلّل فقط محرك JavaScript **`meta/hermes`**. لكن جنبًا إلى جنب مع **OpenClaw**، المقصود الأرجح هو **`NousResearch/hermes-agent`** (~217k★، MIT، أُطلق فبراير 2026)!

| البُعد | `NousResearch/hermes-agent` | `openclaw/openclaw` | `meta/hermes` (JS Engine) |
|---|---|---|---|
| الفلسفة | **وكيل شخصي ينمو معك** (Single-user daemon + Learning Loop) | **منصة/Gateway موزعة** لعدة قنوات وفرق | محرك bytecode AOT لـ React Native |
| الميزة الفارقة | **حلقة تعلم مغلقة**: يحوّل المهام المتكررة إلى Skills، ويحسّنها مع الاستخدام | سجل **ClawHub** ضخم (6000+ skill)، Cron، Hooks، قنوات مراسلة | ترجمة وقت البناء + Hades GC |
| الذاكرة | بحث نصي كامل **FTS5** عبر الجلسات + تلخيص + نمذجة تفضيلات (Honcho) | ذاكرة متعددة الطبقات (P0/P1/P2 / 3-tier memory skills) | لا ينطبق |
| التوافق مع كراستي | **الأقرب فلسفيًا لـ "كراستي"** (مستخدم واحد ينمو معه المرشد!) | مفيد لبنية **Skills / Allowlist / Cron العائلي** | دروس AOT / tree-shaking فقط |

**ماذا نأخذ من `hermes-agent` مباشرة داخل كراستي (دون حقنه داخل الـ APK)؟**
1. **حلقة التعلم الشخصية الخفيفة (Local Learning Loop):** بعد أن يكرر المستخدم روتينًا أسبوعًا (مثلاً: يسجل قراءة 4 صفحات بعد الفجر)، يقترح المرشد حفظه كـ "عادة/خطة" قابلة للتخصيص.
2. **FTS5 / بحث نصي سريع داخل اليوميات:** مطابقة مثالية مع PR #28 (بحث في اليوميات، المصروفات، والملاحظات) بدون إرسال البيانات للسحابة.
3. **نموذج تفضيلات بسيط ومحلي للمستخدم (User Model Card):** يُخزَّن محليًا (مثلاً: نبرة التذكير المفضلة، وقت النوم المعتاد، الأذكار الثابتة) ليُقرأ كسياق مختصر للمدرب المحلي/السحابي.
4. **Command Allowlist + تأكيد بشري:** نفس قاعدة **OpenClaw** و**Roamies** — أي تعديل على بيانات أو مصروفات يحتاج ضغطة تأكيد صريحة.

---

## 5) خريطة مهارات Flutter / UI-UX / الحجم (مُحدَّثة وموثّقة)

| Repo | التركيز | لماذا يهمنا |
|---|---|---|
| **[flutter/agent-plugins](https://github.com/flutter/agent-plugins)** (`flutter/skills`) | رسمي من فريق Flutter | مهارات `flutter-reducing-app-size`، `flutter-performance`، `flutter-accessibility`، `flutter-apply-architecture-best-practices` |
| **[zakariaf/Flutter-Skills](https://github.com/zakariaf/Flutter-Skills)** | هندسة Flutter عملية | 33+ مهارة تشمل `app-startup-and-bootstrap`، `.select`، `RepaintBoundary` الجراحي، `dependency-hygiene`، `on-device reminders` (سقف iOS = 64 إشعار!) |
| **[nextlevelbuilder/ui-ux-pro-max-skill](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill)** | ذكاء تصميم UI/UX | قاعدة محلية searchable بـ BM25: **79 أسلوب UI**، 192 palette، 74 تنسيق خط، **119 قاعدة UX**، 22 stack منها Flutter |
| **[ceorkm/mobile-app-ui-design](https://github.com/ceorkm/mobile-app-ui-design)** | تصميم موبايل احترافي | قواعد spacing وtouch targets وملاحة موبايل واضحة |
| **[thienqo/flutter-skills](https://github.com/thienqo/flutter-skills)** | تسليم تطبيق كامل | تغطي `flutter-build-release`، `flutter-ci-cd`، `flutter-text-rendering`، `flutter-animation` |
| **[RobertAlvv/flutter-skills](https://github.com/RobertAlvv/flutter-skills)** | مدقّقات (Auditors) | مدقّق أداء الودجات، مدقّق Runtime/Isolates، مدقّق CI/CD |
| **[kevmoo/dash_skills](https://github.com/kevmoo/dash_skills)** | Dart & Flutter ecosystem | يجمع فهارس مهارات Dart وFlutter الرسمية |
| **[leehack/llamadart](https://github.com/leehack/llamadart)** | `llamadart-flutter-app` | قواعد `hooks.user_defines` لتصغير حجم `llama.cpp` |

---

## 6) تدقيق الريبوهات الثلاثة للمستخدم (مبني على قراءة الملفات الفعلية)

1. **`Bakeeza-Voice-Assistant`** (TypeScript/Vite/Hono/Gemini Live/Remotion):
   - **أقوى ما يُنقل:** نمط **ephemeral server tokens (`POST /api/token`)** لحفظ `GEMINI_API_KEY` على السيرفر فقط، وبث PCM 16kHz/24kHz مع **barge-in**.
   - **ملاحظة:** `prompts/architecture-prompt.md` يشدّد على clean architecture وعدم ترك أي configs في الكود. يتطابق تمامًا مع احتياجات PR #27 (الصوت).
2. **`tilawa`** (مرتبط بـ `yazinsai/tilawa` — محرك مراجعة حفظ أوفلاين):
   - **أرقام دقيقة من `docs/model-card.md`:**
     - `tilawa-v2-full-c16-l128-int8@1`: **67.8 MB**
     - `tilawa-v2-lite-c16-l128-int8@1`: **24.7 MB** (الأنسب للهواتف!)
     - معمارية `zipformer2-streaming-v2-multihead` على صوت **16 kHz mono**.
     - النص المرجعي `ref-v3` (حفص — رسم عثماني من Tanzil) + تحقق **sha256** لكل تنزيل.
   - **التحذير:** `@tilawa/core/react-native` ما زال تجريبيًا؛ لا يُدمج داخل الـ base APK الآن. أفضل مسار: رابط/تجربة ويب أولًا ثم on-demand فقط.
3. **`Roamies`** (Tauri 2 / Rust / Node sidecar):
   - **أقوى ما يُنقل:**
     - ملف **`safety.mjs`** + اختباره: كل أداة تلمس ملفات/روابط/أوامر تمر ببوابة أمان واحدة وقائمة `HANDS_OFF` (نطبّق الفكرة على إجراءات المرشد فوق التطبيقات في PR #30!).
     - تحديثات ذاتية موقّعة + fallback على فرع `updates`.
     - **تحكم بالصوت أوفلاين** عبر نموذج **Parakeet (~670 MB)** يُنزَّل عند الإعداد فقط — نفس مبدأ عدم تضخيم الـ base APK!

---

## 7) النسختان (main vs local-coach) وخطة الدمج

- **`main`:** عند `dd35b55` (بعد دمج PR #24 الذي جلب Offline Coach).
- **`local-coach`:** متباعد بـ **+13 متقدمة / -21 متأخرة** عن `main` (تعتبر أرشيف مقارنة بعد توحيد المزايا في `main`).
- **تحذير مهم عند دمج PR #32 مع سلسلة #25–#31:**
  - **PR #25 ضخم جدًا (173 ملف!)** ومكدّس تحته #26، #28، #29، #30، #31.
  - الملفات المشتركة المحتمل فيها conflict: `lib/main.dart`, `lib/theme/app_themes.dart`, `lib/widgets/dashboard/hero_header.dart`, `lib/screens/settings_screen.dart`, `lib/l10n/app_localizations.dart`, `pubspec.yaml`.
  - **الاستراتيجية الأنظف:** دمج **إصلاحات البناء والخطوط وPR #32** أولًا (لأنها صغيرة ومختبرة وتُصغّر الـ APK)، ثم rebase خفيف لـ PR #25 فوق `main` (لأن الموسم يعيش في `ThemeExtension` مستقل!).

---

## 8) الخطوات القادمة (Round 4 — أكبر مكاسب متبقية)

1. **فصل `llamadart` عن الـ base install:** هو أكبر سبب وحيد للحجم (~40–50MB على arm64)؛ إنزال المحرك/الموديل عند الطلب يعيد حجم كراستي الأساسي إلى **~20–25MB**.
2. **الأذان (~150KB):** وضع `adhan_short.mp3` (أول 25–30 ثانية، mono 64kbps) في `android/app/src/main/res/raw/adhan_short.mp3` + `.caf` ≤ 30s لـ iOS، وتفعيل `playSound: true` (**تذكير:** قنوات Android 8+ لا تغيّر صوتها بعد الإنشاء — استخدم ID قناة جديد عند إضافة الصوت!).
3. **تلاوة القرآن (0 MB حجم تثبيت):** `just_audio` + `just_audio_background` مع **mp3quran API v3/v4** أو **Quran Foundation Content API v4** (`download.quranicaudio.com`) لبث السور وكاش عند الطلب.
4. **أداء القوائم والبدء:** تحويل `ListView(` الـ 5 إلى `builder`، وتقليص `ref.watch` من 158 إلى `.select` في `dashboard/` و`prayer_widgets`، وتفعيل `StatefulTextField` على الـ sheets المتبقية (`money_widgets`, `relatives_widgets`, `library_widgets`, `family_widgets`, `heart_widgets`).
5. **UX مستوحى من Pillars / Quranly / Tarteel / BetterMuslim:**
   - **Period Mode** يحمي الـ streak تلقائيًا بدون شعور بالذنب (مثل Pillars!).
   - **متتبع القضاء (Qada Tracker)** للصيام والصلوات.
   - **سلسلة صبر مرنة ("لا تُحبط يومًا سيئًا")** — درس SABR وQuranly.
   - **أوقات الثلث الأخير ومنتصف الليل** من `adhan` الموجود بالفعل (صفر حزم إضافية!).
