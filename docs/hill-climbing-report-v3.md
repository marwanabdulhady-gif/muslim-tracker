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

---

## 9) وثيقة «هندسة التزكية والعادات» — تحليل وتطبيق فوري

مصدر مرفق من المستخدم: بحث تأصيلي يجمع الغزالي/المحاسبي/ابن تيمية/ابن القيم مع علم النفس الإسلامي الحديث (Rothman, Badri, TIIP) وعلم العادات (Lally, Fogg, Clear, Deci). أبرز أرقامه وأثرها على كراستي:

| الرقم / المبدأ | المصدر | التطبيق في كراستي |
|---|---|---|
| **66 يومًا** متوسط التلقائية (18–254) | Lally et al. 2010 | ملاحظة `streak66Note` على عدّاد السلسلة |
| **تفويت يوم واحد لا يكسر المسار** | Lally et al. (140 فرصة فائتة) | ✅ **مُنفّذ:** قاعدة **Never Miss Twice** |
| **d = −0.40** للمكافآت الخارجية | Deci, Koestner & Ryan 1999 (128 تجربة) | ملاحظة `rewardTermNote`: «الأجر وحده عند الله» + اختيار اسم العدّاد |
| **d = +0.33** للتغذية الهدوء المعلوماتية | نفس المصدر | رسائل الإنجاز تمجّد لا تُحصي نقاط صاخبة |
| **التعاطف مع الذات يرفع الدافع** | Breines & Chen 2012 | شاشة رحيمة بعد يوم فات بدل شاشة حمراء |
| **Never Miss Twice** | James Clear / اتساق Lally | يوم واحد فات → السلسلة تبقى + ملاحظة `streakGraceNote` |
| **B = MAP** (أصغر نسخة في يوم التعب) | Fogg | توجد في المرشد/offline coach |
| **خطط «إذا–فإن» d=0.65** | Gollwitzer & Sheeran 2006 | أهداف الأسبوع في المرشد |
| **WOOP** | Wang et al. 2021 | أهداف الأسبوع (Wish→Obstacle→Plan) |
| **إزالة الهاتف من مجال الرؤية** | Ward et al. 2017 (Brain Drain) | توجيه «أبعد الهاتف» — ميزة PR قادمة |
| **دورة المحاسبة الستة** | المحاسبي/الغزالي | ✅ موجود جزئيًا: «محاسبة اليوم» + ملاحظة المساء `ocNudgeNight1` |
| **الرياء وأوسمة السر** | ربع المهلكات | وضع «عبادة سرّية» (مخفي اللوحات) — مقترح |
| **مهلكات + علاج مزدوج** | الغزالي | مؤقّت 3 دقائق لموجة الرغبة + بطاقة تشخيص — مقترح |

### ما نُفّذ فورًا من الوثيقة (هذا الدور)

**1. Never Miss Twice — إصلاح جوهري في `gamification_stats.dart`:**
- قبل: أي غياب يوم واحد (`daysDifference ≥ 2`) كان يصفّر السلسلة إلى 1 → ما يشجّع حذف التطبيق.
- بعد: `daysDifference == 2` (يوم واحد فات) **يُبقي العدّاد** ويُظهر ملاحظة لطيفة (`streakGraceNote` + tooltip `streak66Note`)؛ `daysDifference > 2` يصفّر بصدق بدون شعور بالذنب.
- مُثبت باختبارات في `test/streak_grace_test.dart` (6 حالات: نفس اليوم/متتالي/يوم فات/يومين فاتين/متابعة بعد الرحمة/الاتساق).
- الواجهة: `HeroHeader` يعرض الملاحظة تحت عدّاد 🔥 ويُخفيها بلمسة (`acknowledgeStreakGrace`).

**2. الرسائل اللطيفة:** مفاتيح l10n جديدة AR/EN (`streakGraceNote`, `streakResumeHint`, `streak66Note`).

### ما يبقى مقترحًا من الوثيقة (Round 4+)

- **وضع عبادة سرّية (Anti-Riya):** إخفاء/تعطيل أي عرض عام (إنجازات، مشاركة) — ربع المهلكات.
- **مؤقّت موجة الرغبة (3 دقائق)** + بطاقة تشخيص خفيفة للمهلكات.
- **توصية «أبعد الهاتف» قبل الأذان** (Ward 2017).
- **سؤال تفكر مساءً** بعد المحاسبة: «ما الآية التي لامست قلبك اليوم؟» (ربع المنجيات).

---

## 10) بحث محدَّث: مهارات / Pinterest / المنافسون

### مهارات وكومنتس (دورة 3)

| Repo | ★ | الدرس المستفاد لكراستي |
|---|---|---|
| **obra/superpowers** | 343k | منهجية agentic كاملة؛ تؤكد: لا تكتب كود قبل spec — نطبّق على PR القادمة |
| **anthropics/skills** | 211k | معيار Agent Skills الرسمي |
| **agentskills/agentskills** | 28k | المواصفة المفتوحة (نفس ما أشار إليه hermes-agent) |
| **addyosmani/agent-skills** | 126k | مهارات هندسة إنتاجية |
| **flutter/skills** | official | `flutter-reducing-app-size` path (يُقرأ عبر `gh api contents`) |
| **zakariaf/Flutter-Skills** | — | `.select`، startup، dependency hygiene |

### Pinterest / تطبيقات مشابهة — ما نغيّره

من مراجعة Niyyah / Muslim Mate / Quran Mushaf / Pillars / Salah Habit / Muslim Now:

| النمط | المصدر | كراستي اليوم | الفجوة |
|---|---|---|---|
| **Streak ي survived يوم راحة** | Quran Mushaf ("gentle streak") | ✅ Never Miss Twice مُنفّذ | — |
| **حديقة 90 يوم (أخضر/كهرماني/فراغ)** بدل سلسلة | Goals & Progress / HabitKit | شبكة شهرية حالية | نضيف لون كهرماني لليوم "خفيف" |
| **Lazy Day / أصغر نسخة** | Tiny Habits / Fogg | المرشد يقترح خطوة صغيرة | ربط مباشر بالورود |
| **Prayer Focus / إيقاف التطبيقات المشتتة** | Muslim Now / Salah Habit | لا يوجد | PR قادم مع توجيه «أبعد الهاتف» |
| **Qada tracker** | Pillars / Muslim Now | لا يوجد | Round 4 |
| **أوقات الثلث الأخير + منتصف الليل** | Pillars / Muslim Now | `adhan` جاهز بدون حزم | Round 4 |
| **وضع خلفية OLED/سيبيا/زمردي** | Quran Mushaf (10 أوضاع) | مواسم موسمية + نهاري/ليلي | كافٍ حاليًا |
| **بدون إعلانات + خصوصية** | Muslim Now / Pillars | مفتوح المصدر محلي أولًا | ✅ |

### Hermes / OpenClaw — خلاصة مُحدَّثة

- **`NousResearch/hermes-agent`** (~276k★، فبراير 2026): Learning Loop + FTS5 + Honcho user modeling + skills ذاتية التحسين. **الأقرب فلسفيًا لـ«المرشد»** — ننقل: (1) حلقة تعلّم محلية بعد تكرار روتين أسبوع، (2) بحث FTS5 في اليوميات (PR #28)، (3) بطاقة تفضيلات محلية مختصرة.
- **`openclaw/openclaw`** (~397k★): gateway/ClawHub — نأخذ **Skills كـEdge Functions** بسماحة allowlist + cron فقط، **لا gateway داخل APK**.
- **`meta/hermes`:** محرك AOT لـ RN — دروس tree-shaking فقط (موجودة أصلًا).

### الإجابة على سؤال المستخدم: الأذان/التلاوة كـPR منفصل أم ترتيب PR #25 أولاً؟

**التوصية: أضف PR #32 أولًا (خضّر الآن MERGEABLE + CI أخضر)، ثم نظّف/أعد قاعدة PR #25، ثم PR الأذان/التلاوة منفصل.**

السبب:
1. PR #32 صغير نسبيًا (+35 ملف) ويخفض الحجم ويصلّح الموسم — تأخيره يرفع تكلفة كل PR بعده.
2. PR #25 ضخم (173 ملف) ومكدّس — أي تغيير في `main` (مثل مواسم #32) يزيد conflict عليه؛ من الأنظب دمجه/إعادة قاعدته **بعد** استقرار #32.
3. الأذان/التلاوة يمسكان `notification_service.dart` و`pubspec.yaml` — منفصل تمامًا عن الموسم والخطوط؛ PR صافٍ أسرع مراجعة وأختبار.

**الترتيب المقترح:** #32 ← rebase خفيف لـ #25 ← #26–#31 ← PR الأذان (~150KB ملف) ← PR التلاوة (just_audio + streaming).

---

## 11) أدلة النبرة الحوارية (مرفق المستخدم) — تحليل وتنفيذ

مرفقان جديدان: **«كراستي بلسان الرجال»** و**«كراستي بلسان النساء»** — أربع فئات عمرية × خمسة أبعاد نبرة × قواعد أداء برمجي.

### الخلاصة المُعمَّقة

| البُعد | المضمون |
|---|---|
| **الفئات العمرية** | 13–17 (ناشئ) · 18–29 (شاب) · 30–49 (مسؤول) · 50+ (حكيم) |
| **أبعاد النبرة** | دفء · ترغيب · حزم محب · ترهيب موقظ · خفة ظل |
| **الطول** | سطر واحد (مراهق) → سطرين (شاب/مسؤول) → ثلاثة (ناضج) |
| **نسبة الظل** | مرتفعة للمراهق → متوسطة للشاب → خفيفة للمسؤول → معدومة للناضج |
| **المرساة** | استراحة مذاكرة / بداية اليوم / أذان وسط الشغل / الفجر والضحى |
| **النساء خصوصًا** | **أيام العذر = رخصة لا انقطاع**؛ «حمل ذهني»؛ احتساب خدمة البيت عبادة |
| **الخصوصية** | وضع الرخصة **سرّي ومحلي ومشفَّر** + تبديل بنقرة واحدة |
| **الممنوع** | وعظ طويل للمراهق · لغة صبيانية للمسؤول · مزاح زائد للناضج · أرقام حمراء أثناء العذر |

### ما نُفّذ

1. **`lib/logic/tone_profile.dart`** — `AgeGroup` + `ToneKind` + `ToneProfile`:
   - `fromRole(UserRole)` → teen/adult bands
   - `maxLines`, `humorShare`, `allowFirmWarning`, `preferredTones`, `toneForDay` (دوران يومي)
   - `allows(kind)` يمنع الترهيب أثناء الرخصة والهزار مع الناضجين
   - `reframesWorshipDuringRukhsah` — تفريغ العبادة بدل شاشة حمراء
2. **`lib/providers/rukhsah_provider.dart`** — مفتاح Hive `rukhsahActive` محلي فقط؛ `toggle()` بنقرة.
3. **`lib/widgets/settings/rukhsah_card.dart`** — بطاقة في الإعدادات لـ `adultFemale` فقط، برسالة خصوصية.
4. **`test/tone_garden_rukhsah_test.dart`** — يغطي النبرة + الحديقة (تصنيف full/light/empty/future).
5. **ربط السلسلة:** `gamification_provider` يعامل يوم الرخصة كـ grace (Never Miss Twice) لا كعطل.

### جاهز للـ Coach (الخطوة التالية)

حقن `ToneProfile` في `localSystemPrompt` و `offlineNudge`: اختيار `toneForDay` ثم صياغة الرسالة بطول `maxLines` ونبرة `preferredTones.first` المسموحة.

---

## 12) حديقة الأعمال (Forest-like) — بديل لطيف

**البحث:** Forest (2014+) يبني شجرة كل جلسة تركيز؛ تغيير التطبيق يقتلها (loss aversion). لكن وثيقة التزكية تحذّر من العقاب: **التعاطف بعد الزلة يرفع الدافع** (Breines & Chen 2012) بينما «الشجرة الميتة» تغذي what-the-hell effect.

**التنفيذ في كراستي — `GardenPlot` (`lib/widgets/ui/garden_plot.dart`):**
- شبكة 28 يومًا: 🌳 يوم كامل · 🌱 يوم خفيف · تربة فاضية (مش فشل) · مستقبل باهت
- عكست النبرة: **الفراغ عادي، المسار ماشي** — لا موت، لا أحمر
- مربوط في `WeekView` بعد شبكة الأسبوع، يعمل من `HistoryRepo.forRole` + `DayScore`
- tooltips إنسانية: «يوم هادي مجرد قطعة فاضية»

**لماذا مش Forest حرفيًا:** كراستي عبادة يومية لا جلسة تركيز ٤٥ دقيقة؛ الفقد هنا نفسي لا إنتاجي. نأخذ **النمو المرئي** فقط ونترك القتل.

---

## 13) Digital Wellbeing — قراءة إحصاءات الموبايل

**البحث (2026):**
| المنصة | API | الملاحظات |
|---|---|---|
| Android | **`UsageStatsManager`** + `PACKAGE_USAGE_STATS` | إذن خاص في الإعدادات (ليس dialog)؛ `UsageEvents` للتدفق |
| iOS | **Screen Time API** (Family Controls / ManagedSettings) | يحتاج Swift extension أصلي |
| Flutter plugins | `Parassharmaa/usage_stats` (19★) · `ioridev/flutter_screentime` (99★) · `kboy-silvergym/screen_time_api_ios` | جاهزة للتجربة |

**قواعد تصميم من الأبحاث:**
1. **محلي أولًا** — لا رفع بيانات استخدام للسحابة ( liability + خصوصية ).
2. **مقارنات لا أحكام:** «٤٥ دقيقة أقل عن الأسبوع اللي فات» بدل «قضيت ٣ ساعات».
3. **إيجابي:** Forest/one.sec يرفعون الاحتفاظ ٤٠٪ مقابل قيود/خجل.
4. **Korrasti angle:** ربط «وقت الشاشة» بـ **وقت الورد**: «خلّص وردك الأول فابدأ الجلسة» — لا نبني app blocker كامل في هذه الدورة.

**خطة PR منفصل (Round 5):** channel `MethodChannel('korrasti/usage')` + Kotlin `UsageStatsManager` + شاشة «وقتي اليوم» تقارن اتجاهيًا؛ iOS لاحقًا.

---

## 14) مهارات محدَّثة (دورة جديدة)

| Repo | ★ | الدلالة |
|---|---|---|
| **bamlab/flashlight** | 1.6k | «Lighthouse للموبايل» — score أداء بدون setup؛ نضيفه لـ CI بعد الاندماج |
| **zakariaf/Flutter-Skills** | 85 | 40 skill: `flutter-performance`, `app-startup-and-bootstrap`, `dependency-hygiene`, `design-system-structure`, `state-management-riverpod` |
| **obra/superpowers** | 343k | منهجية: لا كود قبل spec — نطبق على كل PR جديد |
| **anthropics/skills** | 211k | معيار Agent Skills |
| **agentskills/agentskills** | 28k | المواصفة المفتوحة (hermes-agent متوافق) |
| **ai-dashboad/flutter-skill** | 418 | E2E testing عبر 10 منصات |

---

## 15) حالة النسختين + خلاصة الدورة

| النسخة | الحالة |
|---|---|
| **main / PR #32** (`arena/df8290d0-muslim-tracker`) | **MERGEABLE · CLEAN** — CI أخضر (checks + build) |
| **local-coach** | أرشيف مقارنة بعد توحيد المزايا في main |
| **claude/local-coach-application-id** | `fcfc55b` — تُطَبَّق نفس التغييرات الصغيرة عند اللزوم |

**ما سلّمناه في هذه الدورة (فوق ما كان في #32):**
1. Never Miss Twice + ملاحظة لطيفة (commitان)
2. `ToneProfile` + دليل النبرة مطبَّق
3. وضع الرخصة (محلي + بطاقة إعدادات + grace للسلسلة)
4. حديقة الأعمال في WeekView
5. تقرير v3 أقسام 9–15

**الخطوة التالية المقترحة:** دمج #32 ← تطبيق `ToneProfile` على نصوص المرشد ← PR الأذان (~150KB) ← PR التلاوة (streaming) ← Digital Wellbeing channel.

---

## 16) خريطة + لهجة حسب المدينة + جسر MCP للمساعدين (دورة 2026-12-24)

### 16.1 المشكلة
المرشد كان **دائماً** يردّ بالعامية المصرية مهما كانت المدينة، والخريطة كانت مجرد قائمة نصوص (CityPicker).

### 16.2 الخريطة الخفيفة `CityMap`
- ملف: `lib/widgets/ui/city_map.dart`
- **بدون** plugin خرائط ثقيل (APK لا يزيد) — CustomPaint لوحة MENA + دبابيس المدن + زر GPS
- مدمجة في **onboarding (خطوة 3)** و**settings (قسم مدينتي)**
- ضغط الدبوس ← `cityProvider` ← طريقة الحساب + اللهجة فوراً

### 16.3 اللهجة `DialectProfile`
- ملف: `lib/logic/dialect_profile.dart`
- خرائط: مصر → egyptian · الحجاز → hijazi · الخليج → gulf · الشام → levantine · خارج الصناديق → formal
- GPS (`City.custom`) يستخدم نفس صناديق `methodFor`
- يُحقن في:
  - `localSystemPrompt` (المرشد المحلي) عبر `CoachData.dialect`
  - `ai-coach` edge function عبر حقل `dialect` جديد
  - مربع يعرض المدينة + اللهجة تحت الخريطة

### 16.4 جسر MCP
- ملف: `supabase/functions/mcp/index.ts` + `supabase/config.toml` (`verify_jwt = false`)
- أدوات: `get_today_summary` · `get_streak` · `get_last7` · `log_reflection` · `ask_coach`
- دليل ربط كامل: `docs/ai-assistant-mcp.md`
- يخدم: **Claude Duet** (custom connector) · **Instinct** (account MCP) · **Muse** (custom MCP) · **Dots** (ChatGPT connector)

### 16.5 اختبارات
`test/dialect_map_test.dart` — تغطية كل المدن + GPS + `coachVoiceAr` + fallback formal.

### 16.6 ما تبقّى بعد هذه الدورة
1. دمج #32 ثم دمج هذه الدورة (أو ربطها بـ #32 قبل الإغلاق)
2. نشر `mcp` + `ai-coach` بعد deploy على Supabase
3. PR الأذان + PR التلاوة كما كان مخططاً
4. Digital Wellbeing (UsageStats) كـ PR منفصل
5. تزكية: Muhasabah · if-then/WOOP · urge timer · khushoo · riya · phone-away

---

## 17) دورة بحث وتطوير إضافية (2026-12-24 — مسائية)

### 17.1 مراجع Flutter / UI-UX / الحجم
| المصدر | الفائدة |
|---|---|
| `kamranbekirovyz/skills` | مهارات AI: improve-design, ui-essentials, analyze-app-size, add-home-widget |
| `sayedsaad96/flutter-ui-ux-skills` | AUDIT → REDESIGN → VERIFY evidence-first |
| `flutter/agent-plugins` (official) | widget preview/test, responsive, localization skills |
| `Munaikh/design-skills` (Emil Kowalski adapted) | microinteractions, fewer words, verify motion |
| Size: split-per-abi + AAB + deferred + tree-shake icons + strip unused assets | نحن نستخدم `--split-per-abi` + obfuscate؛ الخطوة التالية: deferred للـ offline coach إن ثبت حجمه |

### 17.2 Pinterest / تطبيقات مشابهة — ماذا نغيّر
- **Werd**: social leaderboards — نحن نرفض المقارنة (صحيح تربويًا)؛ نضيف بدلًا: تحديات خاصة بك وحدك + شريك حساب (family) اختياري.
- **Just Deen / Just Pray**: garden of deeds ✓ عندنا؛ lock-screen widget — **فكرة**: اقتراح home_widget لـ next prayer.
- **Muhasaba (iOS)**: voice journaling + virtue patterns (sabr/shukr/tawbah) — **نضيف**: نمط الفضائل في Insights من الهدف/المزاج الحالي.
- **DeenMinder**: بدون streak pressure ✓ (grace + garden عندنا).
- **Forest**: موت الشجرة مرفوض ✓ — حديقتنا: الفراغ ≠ فشل.

### 17.3 Hermes / OpenClaw / Roamies / Bakeeza / Tilawa
| Repo | كيف يفيد كُرّاستي |
|---|---|
| **Hermes Agent** (Nous) | Skills hub + cron + memory: نفس فكرة المرشد المحلي — نوثّق skill pack للـ MCP (خطوة بعد الدمج) |
| **OpenClaw** | قنوات messaging — ربط مستقبلي: أذكار/تذكير عبر Telegram لو المستخدم فعّله |
| **Roamies** (لقطة مكتوبة) | buddy على الكيرسير + تذكير لحظي — **الفعل**: FAB long-press quick actions (تم تنفيذه) + nudge timing |
| **Bakeeza** (لقطة مكتورة) | Gemini Live ephemeral tokens + full-duplex — مسار صوتي مستقبلي للمرشد (ليس الآن) |
| **Tilawa** | ONNX offline word-by-word Quran checker (25–68MB) — **مكلف للحجم**؛ نبدأ بـ streaming تلاوة خفيف ثم Tilawa كـ deferred |

### 17.4 الأذان + التلاوة — أخف مسار
1. **الأذان (شُغّل جزئيًا)**: قناة `adhan_channel` صامتة حاليًا (صفر حجم) + تعليق بملف `res/raw/adhan_short.mp3` mono ~150KB. لا نجمّع adhan كامل.
2. **التلاوة**: `just_audio` stream من mp3quran (بلا تحميل) + mini-player؛ لا نضيف ONNX الآن.
3. **Digital Wellbeing**: `usage_stats` plugin (Android-only) أو platform channel خفيف — PR منفصل بعد #32؛ البيانات on-device فقط.

### 17.5 هاشنة/بدائل الحسنات
موجود: hasanat · ajr · thawab · amal · points + **مُضاف: ni'mah · barakah** (الإعدادات → اسم العدّاد).

### 17.6 مواسم جديدة
- **محرم 1–10** (غبارة + عاشوراء في اليوم 10)
- **الإسراء والمعراج 27 رجب**
- الباقي: رمضان · العشر · عيد الفطر · ذو الحجة · عيد الأضحى ✓

### 17.7 UX / الزر العائم
- **CoachButton**: ضغطة = المرشد · **ضغط مطوّل = quick actions** (سجّل ما فعلت · +1 ماء) — Roamies-style.
- `TapScale` يدعم `onLongPress` الآن.

### 17.8 علم السلوك المتبقي (تزكية)
| البند | الحالة |
|---|---|
| Muhasabah prompts | جزئي (evening reflection موجود) |
| 30-day consistency UI | pending |
| if-then / WOOP | pending |
| Urge timer | pending |
| Khushoo / Riya mode | pending |
| Phone-away | pending (Digital Wellbeing) |

### 17.9 خطة الدمج كما هي
#32 (أخضر) ← rebase #25 ← #26–#31 ← PR الأذان ← PR التلاوة ← PR Wellbeing ← deferred size.

---

## 18) نظام الجامفيكيشن من النصوص + سهولة الاستخدام (2026-12-24 — مسائية ٢)

### 18.1 النصوص المرجعية (Metaphor catalog)
| النص | المصدر | الاستخدام في التطبيق |
|---|---|---|
| **حبّة أنبتت سبع سنابل** | البقرة ٢٦١ | toast بعد الحسنة + مرحلة `seed` |
| **فسيلة… فليغرسها** | الأدب المفرد · صحيح على شرط مسلم | مرحلة `shoot` + حافز «زرع ولو قربت الساعة» |
| **الخامة من الزرع** | البخاري ٥٦٤٣ | مرحلة `sprout` — الريح تعدلها |
| **السنبلة تستقيم وتخر** | الجامع ٥٨٤٤ حسن | مرحلة `ear` + رسالة «اليوم الفاضي مش فشل» |
| **النحلة / سبيكة الذهب** | الجامع ٥٨٤٦ | قراءة لاحقة لصفات الاستمرار |

الملف: `lib/logic/deed_metaphor.dart` — `GrowthStage` · `stageForLevel` · `stageCaption` · `emptyDayCaption` · `deedToast` · `stage_*` badges.

### 18.2 visuals / animation
- **الحديقة**: بذرة → نبتة → سنبلة → نخلة (تدرّج بالمستوى عبر `stageForLevel`)
- **تحت شريط XP**: caption مثل «سنبلة — تميل ثم تقوم»
- **empty plot**: «أرض فاضية — مش يوم ضايع» (لا موت شجرة)
- الانتقالات: InkStamp scale + AnimatedSwitcher للتشجيع (موجودة)

### 18.3 Database structure
```
gamification_stats (موجود — Hive + Supabase jsonb):
  total_xp, current_streak, longest_streak, badges{}, last_active_date
  badges += stage_seed|stage_shoot|stage_sprout|stage_ear|stage_palm

deed_milestones (migration جاهزة 20261224120000 — RLS own-row):
  user_id, stage, level, unlocked_at, note · unique(user_id, stage)
```
لا نكسر المزامنة الحالية: المراحل تُشتق من `total_xp` على الجهاز.

### 18.4 UX لغير المتمرّسين (Gramma / grandmother test)
| القاعدة | التطبيق |
|---|---|
| أهداف لمس ≥48dp | ChoiceChip الاسم + FAB |
| ضغطة واحدة | تبويبات السفلى · المرشد |
| لا إيماءات معقدة | long-press FAB له بديل مرئي (Tooltip + Semantics) |
| تغذية راجعة فورية | haptic + sticky note |
| لغة بلا جرائم | «مش يوم ضايع» · grace · رخصة |
| تدرّج المعرفة | إعدادات مقسّمة بطاقات |

### 18.5 بحث مُكمّل
- **Pinterest-style**: Werd / Just Pray / Muhasaba / Forest — ملخّص §17
- **Hermes / OpenClaw / Roamies / Bakeeza / Tilawa** — §17
- **MCP** Muse/Duet/Dots/Instinct — منفّذ §16
- **خريطة + لهجة** — منفّذ §16
- **مواسم** رمضان/عشر/محرم/إسراء — §15–17
- **الحسنات alternatives** — §17 + ni‘mah/barakah
- **أذان/tلاوة** خفيف — §17 (قناة صامتة + stream)
- **Wellbeing** — research §17 (usage_stats PR منفصل)
- **.dataset الأصوات** alconost 5 dialects × 9 emotions — مرشّح لصوت المرشد المستقبلي (TTS/voice UI)؛ لا نحمّله الآن (حجم)

### 18.6 تخطيط الدورة التالية
1. WOOP / if-then + urge timer (تزكية)
2. home_widget للصلاة القادمة
3. PR الأذان (res/raw ~150KB)
4. Wellbeing stats (Android)
5. deferred size للـ offline coach إن لزم

---

## 19) WOOP / إذا–فإن + مهلة الرغبة + UX الجدة (2026-12-24)

### 19.1 WOOP / Implementation Intentions
- منهج: Gollwitzer · Wang 2021 (g=0.336) · Sheeran 2024 (d=0.36 / 642 اختبارًا)
- ملفات: `lib/logic/woop_plan.dart` · `lib/providers/woop_provider.dart` · `lib/widgets/settings/woop_card.dart`
- بطاقة في **الإعدادات**: حقول كبيرة (≥48dp) + «أمثلة جاهزة» + «احفظ خطتي»
- يظهر سطر «إذا… فسأفعل…» تحت **بطاقة نصيحة المرشد** اليومية
- تخزين محلي فقط (Hive settings) — نية خاصة، ليست درجة

### 19.2 مهلة الرغبة (urge timer)
- من القائمة السريعة للـ FAB: عدّاد **٩٠ ثانية** + تنفّس (Bowen & Marlatt surfing the urge)
- لا لوم بعد الانتهاء — «تمام، عدّيت»

### 19.3 UX الجدة (grandmother test)
| | |
|---|---|
| حقول قليلة + كلمات يومية | إذا / فسأفعل |
| أهداف ≥48dp | أزرار الحفظ والمثال |
| تغذية راجعة | snackbar بنص الخطة |
| بلا رسوم بيانية معقّدة | جملة واحدة |

### 19.4 ما تبقّى من التزكية
Muhasabah prompts أعمق · 30-day consistency UI · khushoo · riya mode · phone-away (Wellbeing)

### 19.5 الدمج
#32 أخضر ← rebase #25 ← #26–#31 ← أذان ← تلاوة ← Wellbeing

---

## 20) حجم + أمان + تحسين Flutter (من repos) + UX الجدة (2026-12-25)

### 20.1 مصادر GitHub / أدلة (هذا الدور)
| المصدر | ما أخذه |
|---|---|
| [ihimesh7/flutter_perf](https://github.com/ihimesh7/flutter_perf) · [youssef336/flutter-app-size-budget](https://github.com/youssef336/flutter-app-size-budget) | قياس حجم + budget في CI + تعليق diff |
| [flutter/skills flutter-reducing-app-size](https://github.com/flutter/skills) | analyze-size · split-debug-info · tree-shake-icons · R8 · AAB |
| [google/osv-scanner](https://github.com/google/osv-scanner) | مطابقة `pubspec.lock` مع قاعدة OSV (Pub) — exit 128 = lockfile مفقود = fail |
| [hossam9k/masaudit](https://github.com/hossam9k/masaudit) · [MaharajaKumar/flutter-app-security-cookbook](https://github.com/MaharajaKumar/flutter-app-security-cookbook) · OWASP MASVS | cleartext=false · allowBackup=false · data-extraction · ATS |
| [anasfik/FlutterGuard](https://github.com/anasfik/FlutterGuard) | ما يُفرَّغ من APK: مفاتيح مضمّنة = عامة دائمًا |
| [youssef336/flutter_unused_code](https://github.com/youssef336/flutter_unused_code) · ciach | كود ميت (لا يُحذف جماعيًا بدون مدخلات فعلية) |
| theflutterk.it size checklist · Afaq Zahir OWASP | obfuscate+split · لا `badCertificateCallback=true` |

### 20.2 ما نُفِّذ — **الحجم / الكفاءة**
1. CI `build-apk.yml`:
   - خطوة **OSV-Scanner** بعد `pub get` (يمنع تراجع التبعيات المعروفة).
   - **Size budget-gated**: `--analyze-size` لـ arm64 + فشل إذا > **90 MB** (المراقب ~72 MB مع offline coach).
   - يبقى `--obfuscate --split-debug-info` على الـ split build (كان موجودًا).
2. R8 + shrinkResources: مفعّل بالفعل (`build.gradle.kts`).
3. خطوط مضمّنة مسبقاً بدل google_fonts runtime (يوفّر شبكة + وميض) — موجود.
4. ملاحظة: `--analyze-size` لا يُدمج مع `--split-per-abi` (قيود Flutter) — لذا build منفصل كما في CI.

### 20.3 ما نُفِّذ — **الأمان**
| تحكّم | ملف |
|---|---|
| حظر HTTP كامل + trust system CA فقط (+ debug-overrides) | `android/.../xml/network_security_config.xml` |
| `usesCleartextTraffic=false` + `networkSecurityConfig` | `AndroidManifest.xml` |
| `allowBackup=false` + fullBackupContent + dataExtractionRules | Manifest + `backup_rules.xml` + `data_extraction_rules.xml` |
| iOS ATS `NSAllowsArbitraryLoads=false` | `ios/Runner/Info.plist` |
| مفتاح Supabase anon = publishable بتصميم (RLS) — **لا مفاتيح سرية في الـ binary** | `lib/config/supabase_config.dart` |
| OSV على `pubspec.lock` في كل PR | workflow |

**خارج النطاق مؤجّل (مشروط):** cert pinning للـ Supabase (يحتاج SPKI + backup pin + رسم report-first) · Play Integrity · flutter_secure_storage للتوكنز (التوكنز الآن managed auth).

### 20.4 UX الجدة (تكملة بعد الأمان)
- **حجم الخط داخل التطبيق**: `textScaleProvider` (1.0 / 1.15 / 1.3 / 1.5) + `MaterialApp.builder` يضربه في scale النظام (clamp 0.8–2.0) — لا يعطّل إعداد الهاتف.
- بطاقة إعدادات **4 chips كبيرة** (padding ≥48dp) + l10n ar/en.
- WOOP card: إزالة import غير مستخدم (`preferences_provider`, `motion`) — سبب أحمر CI على `6794fea`.

### 20.5 حالة PR #32
- branch: `arena/df8290d0-muslim-tracker`
- `6794fea`: CI أحمر — unused imports في `woop_card.dart` → أُزيلت.
- `03912a4`: unused imports اختفت؛ فشل جديد = **OSV install.sh محذوف من v2.8.1** (raw.githubusercontent.com 404).
- الإصلاح: `google/osv-scanner-action/osv-scanner-action@v2.8.1` بعد analyze/test + fail-closed لو `pubspec.lock` ناقص + ثنائي fallback من GitHub Releases لو احتجناه.

### 20.6 UX الجدة — تكملة هذا الدور
- **شريط التبويب**: ارتفاع 48dp غير المختار / 60dp المختار (كان 44/56) + labels موجودة أصلاً (📔 اليوم / 📊 / ⚙️).
- **زرار الكوتش (FAB)**: `minHeight/minWidth 48` + padding أكبر + نص «الكوتش» جنب الأيقونة.
- **حجم الخط**: 4 chips في الإعدادات + ضرب في scale النظام (أعلاه).

### 20.7 الخطوة التالية لـ grandmother UX
- مسار «3 taps» من الشاشة الرئيسية للخطوة اليومية (عدّ النقرات على أهم مهمة).
- undo للإجراءات المدمّرة (حذف حساب/عادات) — snackbar تراجع.
- body ≥16pt في بطاقات اليوم (مراجعة `bodySmall` المستخدم في النصوص الأساسية).

---

## 21) لهجات المغرب العربي + تعميق UX الجدة (2026-12-25)

### 21.1 Maghrebi dialects (كانت ناقصة بعد شحن 4382580)
| إضافة | تفاصيل |
|---|---|
| `Dialect.algerian/moroccan/tunisian/libyan` | 4 قيم جديدة |
| مدن | الجزائر/وهران · الدار البيضاء/الرباط/مراكش · تونس/صفاقس · طرابلس/بنغازي (9 مدن) |
| صناديق GPS | تونس 30–37.6 / 7.5–11.7 · المغرب 27.5–36.1 / −13.2–−1.0 · الجزائر 18.9–37.5 / −8.7–7.5 · ليبيا 19.5–33.5 / 11.7–24.6 |
| صوت المرشد | دارجة جزائرية/مغربية · تونسية · ليبية — لاباس/بزاف/دابا/برشا/شنوة/فمّة |
| UI دارجة | `greetingFor` + `moodAsk` في `DialectProfile` → الترحيب في HeroHeader وسؤال المزاج في MoodCard/ملخص القسم |
| CityMap | توسيع lng إلى −13.5 حتى لا تتكدّس دبابيس المغرب على الحافة |

### 21.2 UX الجدة (دفعة ثانية)
- ثيم: `FilledButton`/`OutlinedButton`/`TextButton` بارتفاع ≥48dp.
- أرضية خط: bodyLarge≥16 · bodyMedium≥15 · bodySmall≥13 · labels≥12.
- SnackBar: سطر `bodyLarge` + كلمة الإجراء بلون highlighter + مدة 6 ثوانٍ للتراجع/حفظ الخطة.

### 21.3 ملاحظة CI
- تعليق analyze صار يطبع **error/warning أولاً** ثم tail — لأن `tail -n 120` كان يخفي التحذيرات وسط معلومات deprecation.
- `actionTextStyle` غير موجود على `SnackBarThemeData` في Flutter الحالي → أُزيل، واللون عبر `SnackBarAction.textColor`.
- بعد ذلك: analyze أخضر · 199/200 tests — سقوط واحد = سطر تونسي طويل بلا «شنوة» → أُصلح النص والاختبار.

---

## 22) العناية الذاتية والدلع والتوازن للمرأة (2026-12-25)

طلب المستخدم: «عايزين في جزء الست او البنت نضيف جزء العناية الذاتيه والدلع والباديكير والمنيكير وال سكن كير والحاجات دي والتوازن لو متجوزه مع احتياجات بيتها وجوزها وولادها وشغلها لو عندها» + «دور كده وابحث ازاي نقدر نعمل ده».

### 22.1 البحث (4 محاور)
| المصدر | ما استُفيد |
|---|---|
| تطبيقات العناية (Her Routine · BasicBeauty · Beauty Rituals · Skincare Routine Tracker · tryglassskin 2026) | روتين صباحي/مسائي بعدد خطوات **قليل جدًا** · العلاجات تُسجَّل «آخر مرة + الموعد القادم» لا كـ streak · كل شيء **محلي وعلى الجهاز** بلا حساب · نبرة هادئة بلا ادعاءات طبية/جلدية |
| العناية بالأظافر (meskinail · veilofveda · lenuspa · ominailslounge · lovoirbeauty) | مانيكير كل **٢–٣ أسابيع** (طلاء عادي ١–٢، جل ٢–٣) · باديكير كل **٤–٦ أسابيع** (صيف/صنادل ٣–٤، شتا ٦–٨) · ترطيب يومي لليد والقدم · **تنبيه طبي**: السكر أو ضعف الدورة الدموية → استشارة الطبيب وعدم نقع القدمين |
| بحث الأم العاملة (CDC «الوردية الثانية» · childrenofamerica 2026 · remindher 2026) | الوردية الثانية تستهلك الوقت والطاقة → **العناية الذاتية أول ما يسقط** · ٥٠٪ من الأمهات يشعرن **بالذنب** · المطلوب: خطوات صغيرة ~١٠ دقايق **بلا ذنب** · التطبيقات الناجحة تُظهر العمل الخفي وتوزّع المسؤولية، **لا تُقيِّم** · لا توجد دراسة مضبوطة تُثبت أن تطبيقًا يعيد توزيع الحمل → لذلك التوازن هنا **مرآة لطيفة بلا درجات** |
| التأصيل الإسلامي (إلسخشي · دار الإفتاء ١٣٦٦٤٥ · إسلام سؤال وجواب ١٢١٤٢٤ · thatmuslima · salafiri) | «وإن لجسدك عليك حقًا… ولزوجك عليك حق» (البخاري) = إهمال النفس **خلل لا تقوى** · «ولهن مثل الذي عليهن بالمعروف» (البقرة ٢٢٨) · التزيّن للزوج مودّة وحق متبادل (ابن عباس، ابن قدامة) · النظافة والزينة عبادة · «لا يكلف الله نفسًا إلا وسعها» (البقرة ٢٨٦) |

### 22.2 التصميم المُنفَّذ (قرارات مبنية على البحث)
**قسم واحد جديد «دلّعي نفسك وتوازنك» — للبنات فقط**، ثلاث كتل كبيرة بضغطة واحدة:

| الكتلة | المحتوى | لماذا هكذا |
|---|---|---|
| **أ) عناية بسيطة النهارده** | ٤ بلاطات: سكين كير الصبح · سكين كير بالليل · دلّعت نفسي · راحة/نوم بدري — اختيارية تمامًا | تطبيقات البشرة الناجحة = خطوات قليلة · «وإن لجسدك عليك حقًا» داخل الكارت · سطر صريح: **مفيش ستريك بيتقطع ولا حاجة بتضيع** |
| **ب) مواعيد الدلع** | مانيكير (١٨ يوم) · باديكير (٣٢) · حمام/ماسك شعر (١٤) · ماسك وش (٧) — «عملته» بضغطة + **تراجع ٦ ثوانٍ** | من أدلة الأظافر · يُسجَّل كتاريخ «آخر مرة» لا كيوم فائت · عند التأخر تظهر «ممكن دلع خفيف النهارده؟» — **لا كلمة «فاتك/فشل/overdue»** |
| **ج) التوازن** | مفاتيح خاصة داخل الكارت: متجوزة · عندي أولاد · بشتغل → تظهر بلاطات: **نفسي** + بيتي (+ جوزي) (+ ولادي) (+ شغلي) | بحث الأم العاملة: إظهار العمل الخفي بلا تقييم · «نفسي» أولًا ودائمًا · **بلا درجات، بلا رسم دائري، بلا مقارنة بين الناس، بلا ذنب** · آية ٢٢٨ في آخر الكارت |

### 22.3 قرارات تقنية
- **لا Hive migration**: علامات `care_*` و`bal_*` داخل `DailyEntry.roleSpecificTasks` الموجود.
- **التخزين المحلي فقط** في صندوق `settings` (`careContext` · `careRhythm`) — لا صور، لا أسعار، لا رفع للسحابة، لا بيانات حساسة.
- **لا تدخل في `DayScore` إطلاقًا** (ولا حسنات ولا نقص) — العناية حق لا امتحان.
- **`isCustomTodoKey` يستبعد `care_`/`bal_`** → أهم أثر: اليوم الذي لم تدلّع فيه نفسها **لا يبدأ بقائمة مهام «لم تُنجز»** مُرحَّلة من أمس (`_checkPreviousDay`). عليها اختبار صريح.
- **لا `progress` للقسم** في شبكة اليوم — لا حلقة إنجاز ولا نسبة مئوية: العناية لا تكون «ناقصة».
- مظهر جديد `carePainter` (برطمان كريم بقلب ولمعة) + لون `CategoryColors.pamper` (0xFFB85C9E) مختلف عن hijab (0xFFD9467A) وعن household (0xFFE0558A) وselfCare (0xFF9333EA) حتى لا تختلط الأقسام الأربعة.
- `Habit.care` + هجرة `habitsSeenCare` مرة واحدة (نفس نمط `habitsSeenMoney`) · `HabitMeta.forRole` يُظهرها للبنات فقط · التأهيل للبنت يبدأ بـ household + care.
- لغة الكارت من `AppLocalizations.locale` نفسه — مصدر واحد للحقيقة، فلا تتعارض التسميات مع نبرة الأسطر المكتوبة برمجيًا.
- تنبيه صريح داخل الكارت: **تذكيرات لا نصيحة طبية** (سكر/دورة دموية → اسألي الطبيب).

### 22.4 ملفات
جديد: `lib/logic/self_care.dart` (منطق نقي) · `lib/providers/self_care_provider.dart` · `lib/widgets/selfcare/care_card.dart` · `test/self_care_test.dart` · `test/care_card_test.dart`.
معدَّل: `adult_factory.dart` (قسم + `careSummary`) · `preferences_provider.dart` · `habit_meta.dart` · `day_score.dart` · `app_tokens.dart` · `scenes.dart` · `app_localizations.dart` (٣١ مفتاحًا en+ar) · `onboarding_screen.dart`.

### 22.5 اختبارات
- منطق: الفواصل الزمنية في نطاقها (مانيكير ١٤–٢١ · باديكير ٢٨–٤٢) · `isDue`/`isDueSoon` · ذهاب وإياب JSON · JSON فاسد لا يرمي · مناطق التوازن حسب حياتها · صياغة بلا لوم لكل رقم ٠–٥ · كل مفتاح ترجمة موجود باللغتين ومترجم فعلًا.
- النتيجة: علامات العناية لا تغيّر `completed`/`total`/`hasanat` إطلاقًا · لا تُرحَّل كمهمة · لا تظهر في `HabitMeta` للرجل.
- Widgets: بناء الكارت بالعربية والإنجليزية · الضغط يسجّل ويُلغى · «عملته» + تراجع · تشغيل متجوزة/أولاد/شغل يُظهر البلاطات ويُحفظ محليًا · وجود الحديث والآية · **لا علامة `%` في أي مكان بالكارت**.

### 22.6 نتائج CI وما تعلّمناه (PR #34 — أخضر بالكامل)

| job | النتيجة |
|---|---|
| `checks` (analyze + الاختبارات + OSV-Scanner) | **SUCCESS** |
| `build` (split APK + ميزانية حجم arm64) | **SUCCESS** |
| merge state | **CLEAN** |

أربع جولات إصلاح، كلها أفادت المشروع:

| # | المشكلة | الدرس |
|---|---|---|
| 1 | `HiveError: The box "daily_entries" is already open and of type Box<DailyEntry>` | الصندوق متفتح بـ `Box<DailyEntry>`؛ استدعاء `Hive.box('daily_entries')` بلا نوع = `Box<dynamic>` فبيتخانق. الصحيح `Hive.box<DailyEntry>(...)` — وهو النمط المستخدم فعلًا في `cloud_backup_test.dart`. |
| 2 | اختبار عربي يبحث عن `دلّعي نفسك وتوازنك` | العنوان ده بتاع `CareSection` مش `CareCard`. تأكيدات الاختبار لازم تطابق **ما يرسمه الـ widget المختبَر بالضبط**، لا ما يرسمه أبوه. أُضيف اختبار مستقل لـ `CareSection`. |
| 3 | سجلات الـ job على blob host لا يُوصل من بعض الشبكات | CI صار يعلّق **أسماء الاختبارات الفاشلة** على الـ PR، بنفس فكرة `flutter analyze`. تحسين دائم لكل PR قادم. |
| 4 | لون `pamper` كنص على خلفيته = **3.2:1** < 4.5:1 WCAG AA | البلاطة المفروض تكون الأسهل للجدة كانت الأصعب قراءةً. |

**تقسيم اللون (القرار المهم):**

| التوكن | اللون | الاستخدام | التباين |
|---|---|---|---|
| `pamper` | `#B85C9E` | تعبئة · حدود · رسمة | — |
| `pamperInk` | `#8A3C74` | نص (وضع فاتح) | **5.4:1** على التنت · 6.5:1 على الورق |
| `pamperInkDark` | `#E9A6CD` | نص (وضع ليلي) | **7.5:1** على التنت الداكن |
| حبر كامل `#3B2233` | — | سطر «التوازن مش كمال…» | **11.9:1** |

وأُضيفت **٤ اختبارات تحسب نسب WCAG فعلية** (`toARGB32()` — بلا مستوصفات `Color.red/green/blue` المهجورة) من نفس الورق المستخدم في `_femaleLight`/`_femaleDark`، فلا يتكرر الكسر بصمت. أحدها يثبّت أن اللون الأصلي **يفشل** في 4.5:1 — وهذا بالضبط سبب وجود التقسيم.

> مبدأ مستخلَص: «زرار كبير» لا يكفي إن كان **غير مقروء**. سهولة الاستخدام للاختبار الحقيقي (الجدة) = حجم **+** تباين، معًا.

---

## 23) ثلاثة طلبات: الجمعة · زرار المدرب · أيام المرأة (2026-12-25)

### 23.1 الجمعة — كانت موجودة، بس مش في الأسبوع ومش بفضائلها

**الشكوى**: «ليه الجمعة مش بتتعامل معاملة خاصة في الأسبوع ومبتبينش فضائلها».

**اللي كان موجود فعلًا**: كارت صغير `FridayCard` بيظهر **يوم الجمعة بس**، وفيه ٣ حاجات تتعمل — من غير أي كلمة عن *ليه* اليوم ده مش زي باقي الأيام. وشريط الأسبوع (٧ أيام) وجدول الأسبوع كانوا بيعاملوا الجمعة زيها زي التلات بالظبط.

**اللي اتعمل**:

| المكان | قبل | بعد |
|---|---|---|
| شريط الأيام السبعة `WeekStrip` | الجمعة = يوم عادي | حلقة خضرا دايمًا + نجمة `★` + اسم اليوم بلونها + وصف لقارئ الشاشة «يوم مبارك» |
| جدول الأسبوع `_WeekGrid` | عمود عادي | العمود ملوّن ومُميَّز بنجمة وخط أتخن |
| `FridayCard` (يوم الجمعة) | ٣ أعمال بلا سبب | + **فضائل اليوم** الأربعة، كل واحدة مع مصدرها |
| عرض الأسبوع `WeekView` | لا شيء | **`FridayWeekCard`**: اسم اليوم، العدّ التنازلي بلطف، الفضائل، وسنن الأسبوع ده |

**الفضائل الأربعة بمصادرها** (`lib/logic/friday.dart`):

1. «خير يوم طلعت عليه الشمس — فيه خُلق آدم» — رواه مسلم
2. «أكثروا من الصلاة على النبي ﷺ — فإن صلاتكم معروضة عليه» — رواه أبو داود
3. «من قرأ سورة الكهف يوم الجمعة أضاء له من النور ما بين الجمعتين» — رواه الحاكم
4. «فيها ساعة لا يوافقها عبد مسلم يسأل الله شيئًا إلا أعطاه إياه» — متفق عليه

**تفصيلة لون مقصودة**: الجمعة خضرا `#0E7A62` **مش ذهبية** — لأن الذهبي `#C9A227` على ورق اليوميات الفاتح تباينه **2.2:1**: حلو ومش مقروء. والحبر الأخضر `#0B5D4A` = **7.2:1** على الورق الفاتح و`#7FD8BC` = **10.4:1** على الورق الغامق. عليه ٤ اختبارات بتحسب النسب فعلًا.

> **الاختبارات لقت خطأ حقيقي**: `fridayOf()` كانت بتحسب «أيام من السبت» غلط، فكانت بترجّع **الأحد للجمعة اللي قبله**. الصح `(weekday + 1) % 7`. اتصلحت واتأكدت على كل أيام الأسبوع.

---

### 23.2 زرار المدرب (FAB) — خمس مشاكل حقيقية

| # | المشكلة | الدليل | الحل |
|---|---|---|---|
| 1 | بيفضل يتهزّز **للأبد** | `repeat(reverse: true)` — مخالف لـ **WCAG 2.2.2**، بياكل بطارية، وبيمنع `pumpAndSettle` إنه يخلص | دخول مرة واحدة بـ `TweenAnimationBuilder` وسكون تام، وبلا أي حركة لو الجهاز طالب reduced motion |
| 2 | الخيارات السريعة **بالضغط المطوّل بس**، والتلميح كان `Tooltip` — وده محتاج ماوس، يعني **مش موجود على الموبايل** | — | زرار `⋮` ظاهر **44×44** جوّه النوتة نفسها + الضغط المطوّل فاضل شغال |
| 3 | الشريط اللاصق كان مرسوم **بره** مساحة اللمس | `PositionedDirectional(top: -2)` مع `clipBehavior: none` | جوّه المساحة، فالحافة اللي فوق بقت تتلمس فعلًا |
| 4 | قارئ الشاشة كان بيقوله **مرتين**، والتلميح **عربي ثابت** في كل اللغات | `Tooltip` + `Semantics.label` | عقدة `Semantics` واحدة بمفتاح ترجمة، و`Tooltip` اتشال |
| 5 | في الوضع الليلي كان **مربع كريمي ساطع** على صفحة غامقة | `Color(0xFFF4EBDD)` ثابت | ورق غامق `#2A2622` بحبر `#EFE3D2` = **11.9:1** |

**كمان مشكلتين في التموضع**:

- الرقم السحري `Padding(bottom: 64)` كان بيتخانق مع تموضع الـ Scaffold ومحدش فيهم عارف **شريط الإيماءات**. دلوقتي الزرار بيتحسب من `kIndexTabsHeight + MediaQuery.paddingOf(context).bottom` — نفس الرقم اللي التبويبات نفسها بتستخدمه (`lib/widgets/ui/bottom_chrome.dart`).
- كان **مغطّي آخر كارت في الصفحة على طول**. دلوقتي بيبعد وأنت بتنزل، ويرجع لما تقف أو تطلع. و`SizedBox(height: 120)` في آخر الصفحة بقى محسوب برضه مش رقم ثابت.
- **والأهم**: شيت الخيارات السريعة كان **بيفيض** على الموبايل الصغير — لأن `showModalBottomSheet` محدود بـ ٩/١٦ من الشاشة. ومع الخط مكبّر ×٢ — وده التطبيق بيدعمه صراحةً — كان بيفيض على **موبايل عادي**. بقى `isScrollControlled: true` + `SingleChildScrollView`. عليه اختبار عند ٣٠٠×٤٠٠ بكسل منطقي وخط ×٢.

> **درس**: الاختبارات كشفت إن «الزرار الكبير» لوحده مش كفاية — لازم **يتحط صح**، **يبطّل يتحرك**، **مايغطّيش المحتوى**، و**مايفيضش** لما الخط يكبر.

---

### 23.3 أيام المرأة — على طريقة Flo، بس بلطف وبخصوصية

#### البحث (٤ محاور)

**تطبيقات الدورة (Flo · Clue · Burpy)**:
- ٧٠٪ هدفهم الأساسي **معرفة الميعاد**، و**٦٣٪ بيفضلوا ألوان باستيل هادية**.
- **أكبر شكوى**: اللغة «طبية وتقيلة» (دراسة Neuron على Flo).
- **خطير**: التطبيقات بتفترض دورة «مثالية» ٢٨–٣٥ يوم وبتسمّي غيرها **«متأخرة / غير طبيعية»** — وده بالظبط اللحظة اللي الست اللي دورتها مش منتظمة (PCOS منتشر) بتبطل تتساعد وتبدأ تتحاكم. توصية البحث صريحة: **اعرضي تاريخ آخر تسجيل مش «الدورة جاية بعد ٩ أيام»**.
- «Day 10» كانت **مربكة** — الناس بتعدّ أيامها هي مش أرقام دورة.

**النفسية**: دراسة ٢٠٢٦ على **٢٦١ ست**: **الرحمة بالنفس (self-compassion) بتوسّط العلاقة** بين النظرة السلبية للحيض وشدة أعراض ما قبل الدورة — يعني القسوة على النفس بتزوّد التعب، والرفق بيقلّله.

**الزوج**: الستات اللي شركاؤهم **متفهمين** راحوا ناحية الوعاية والعناية بالنفس، واللي شركاؤهم **مش داعمين** راحوا ناحية **لوم النفس** («مجنونة»، «خارجة عن السيطرة»). العلاج الزوجي رفع العناية بالنفس من **٩٪ إلى ٥٨٪** ووعي الزوج من **١٩٪ إلى ٨٤٪**. وأزواج كتير قالوا إنهم **عايزين يساعدوا ومش عارفين إزاي**.

**التأصيل** (دار الإفتاء المصرية · شرح صحيح البخاري للراجحي):
- **الحائض ليست نجسة** — بدنها طاهر وعرقها طاهر وثيابها طاهرة، النجاسة في الدم فقط. «كنت أُرَجِّل رأس رسول الله ﷺ وأنا حائض» (البخاري)، «اصنعوا كل شيء إلا النكاح» (مسلم).
- **الصلاة مرفوعة عنها ومفيش قضاء عليها**.
- **الذكر والدعاء والاستغفار جائز بالإجماع** — «لا يزال لسانك رطبًا بذكر الله» عام في كل الأحوال، والدعاء لا يحتاج طهارة.
- **ومأجورة بامتناعها** عن العبادة امتثالًا — أجر مش نقص.

#### اللي اتبنى

**`lib/logic/cycle_care.dart`** — منطق صافي بلا Flutter وبلا ساعة:

- `CyclePhase{untracked, period, after, usual}` — من تسجيلها هي بس.
- **`isLate` مش موجودة أصلًا.** ولا `isAbnormal`. ولا حالة حمرا. وعليه اختبار بيثبت إن بعد ما الميعاد المتوقع يعدّي **التطبيق بيسكت تمامًا** — وده بالظبط المكان اللي التطبيقات التانية بتبدأ تقول «متأخرة».
- `maybeNearStart` بتبص **للأمام بس**، وبس لو هي فاتحة التنبيه اللطيف.

**٣ كتل في `CycleCard`** (قسم مستقل `cycle`، للبنات بس، مربوط بنفس عادة `care` فمفيش migration جديد):

1. **النهارده** — زرار كبير «النهارده من أيامي» + **رسالة حانية** بتتغير كل يوم وثابتة طول اليوم + مفتاق «فكّريني بلطف لو قرب» + «🔒 كله على الموبايل ده بس». والضغطة بتشغّل **`rukhsahActive`** الموجود أصلًا، فسماح السلسلة وإعادة صياغة العبادة بيشتغلوا من غير مفتاح تاني تدوّر عليه.
2. **جسمك له حق + عبادتك مفتوحة** — ٦ خطوات صغيرة **بلا علامات صح** (مفيش حاجة اسمها «معملتيهاش»)، و٣ طمأنينات صريحة: **«إنتِ مش نجسة»** · **«الصلاة مرفوعة عنك ومفيش قضاء»** · **«وامتناعك ليه أجر»**، و٥ أبواب عبادة مفتوحة، و«دي تذكيرات مش نصيحة طبية».
3. **البيت والشغل** — سطر واحد عن الحمل، و**لو متجوزة أو مخطوبة**: ٣ جمل جاهزة تقولها له + ٣ حاجات صغيرة يعملها هو. وآخرها «لا يكلف الله نفسًا إلا وسعها».

**`CycleGentleNote`** — الرسالة الحانية بتظهر **فوق صفحة اليوم لوحدها**، من غير ما تفتح حاجة، وبس في أيامها أو اللي بعدها أو لو قرب — لأن الكارت اللي بيظهر كل يوم بيبقى رَنّان مش حنّان.

#### ضمانات عليها اختبارات

- **ممنوعات**: `usesForbiddenWord()` بيمسح **كل** نص عربي وإنجليزي ممكن يوصلها على كلمات زي «هرمونات / متعصبة / مجنونة / متأخرة / نجسة» — **إلا لو منفيّة**. لأن «إنتِ مش نجسة» و«إنتِ مش متأخرة» **هما** المواساة، والنفي هو المقصود. وعليه اختبار للاتجاهين: بيمسك «إنتِ متأخرة» وبيسمح بـ«إنتِ مش متأخرة».
- **بلا ادعاءات طبية** — مسح على «يعالج / علاج / تشخيص / دواء».
- **بلا `%` في أي مكان** — مش درجات.
- **خصوصية**: `CloudBackup.isBackedUp('cycleLog') == false`، ومعاها `careContext` و`careRhythm` و`rukhsahActive`. وفيه اختبار إن قائمة النسخ **allowlist مش denylist**، فمفتاح خاص جديد مايتسربش بالغلط.
- **مخطوبة**: `CareContext.engaged` اتضافت كحقل بقيمة افتراضية، فالسجلات القديمة بتشتغل من غير migration.

---

### 23.4 ملفات

**جديدة**: `lib/logic/friday.dart` · `lib/logic/cycle_care.dart` · `lib/providers/cycle_provider.dart` · `lib/providers/ui_chrome_provider.dart` · `lib/widgets/selfcare/cycle_card.dart` · `lib/widgets/dashboard/friday_cards.dart` · `lib/widgets/ui/bottom_chrome.dart` · ٤ ملفات اختبار.

**معدّلة**: `week_strip` · `period_views` · `worship_extras` · `ai_widgets` · `home_shell` · `dashboard_screen` · `adult_factory` · `self_care.dart` (+`engaged`) · `self_care_provider` · `care_card` (+مفتاح مخطوبة) · `scenes.dart` (+`cyclePainter`) · `app_tokens` (+`friday`/`fridayInk`/`fridayInkDark`) · `app_localizations` (٨٦ مفتاح × لغتين).

### 23.5 أخطاء لقيتها الاختبارات (مش التوقعات)

1. **`fridayOf()` كانت غلط** — بترجّع الأحد للجمعة اللي قبله. **خطأ حقيقي في الكود.**
2. **شيت المدرب كان بيفيض** على الموبايل الصغير ومع الخط ×٢ — **خطأ حقيقي** عند بالظبط المستخدم اللي بنعمل له اختبار الجدة.
3. **`ListTile` مرسوم فوق خلفية مصمتة** → `FlutterError` في مكانين.
4. الزرار كان **لسه بيتحرك** بعد ما يوصل بـ ٢٦ بكسل — يعني إصلاح «بيتحرك للأبد» ماكانش كامل.

> **الخلاصة**: الاختبارات هنا ماكانتش بتزنق الشيفرة — لقت تلات مشاكل حقيقية ماكانتش هتبان على موبايل المطوّر.

### 23.6 جولة مراجعة تانية — خمس مشاكل كمان لقيتها وأنا مستني الـ CI

الـ CI بياخد ~٤ دقايق في كل تشغيلة، فبدل ما أستنى ببلاش قريت الكود تاني بعين جديدة. لقيت خمش مشاكل حقيقية كمان، كلهم اتصلحوا:

| # | المشكلة | ليه كانت مهمة |
|---|---|---|
| ١ | **الزرار المخفي كان لسه مسموع وممكن يتفعّل** | `IgnorePointer` بيمنع صباعك، **بس بيسيب الزرار في شجرة الـ semantics**. يعني TalkBack وVoiceOver كانوا بيقولوا «افتحي المدرب» على حاجة مش ظاهرة أصلًا — **وإيماءة التفعيل بتاعة قارئ الشاشة بتعدّي `IgnorePointer` خالص**. يعني زرار مخشي كان ممكن يتفتح. اتحل بـ `ExcludeSemantics`. |
| ٢ | **كارت الجمعة في الأسبوع كان بيعدّ للجمعة الغلط** | `daysUntilFriday` كانت محسوبة من **النهارده** مش من **الجمعة اللي الكارت بيتكلم عنها**. يعني لو رجعتي لأسبوع فات، كان بيقول «باقي ٣ أيام» على جمعة عدّت خلاص. دلوقتي بيعدّ من التاريخ المعروض، والجمعة اللي فاتت بتقول «جمعة فاتت» بصراحة. |
| ٣ | **خانة صح مبتتعلّمش** | لما اليوم المفتوح مش هو الجمعة الموصوفة، الضغط بينقلك ليها — **بس الصف كان لسه راسم خانة صح فاضية**. وده **وعد كدّاب للصباع**. بقى شارة صغيرة مكتوب عليها «افتحي» + SnackBar يأكد. وكلمة مش سهم: السهم لازم يتقري في الاتجاه الصح على المنصة الصح. |
| ٤ | **القسم الإسلامي كان بيختفي بالإنجليزي** | ٣ نصوص شرعية كانت ملفوفة في `if (lang == 'ar')`. اقري التطبيق بالإنجليزي — مسلمة جديدة مثلًا، أو موبايلها مضبوط إنجليزي — **التلاتة مش موجودين**. وكل هدف الكتلة دي إن الدين هنا رفيق. دلوقتي **النص الشرعي مبيتبدّلش أبدًا، بيتصاحب بس**: العربي دايمًا ظاهر، وتحته معناه ومصدره. |
| ٥ | **٥ نصوص في الإعدادات كانت ناقصة من الإنجليزي** | `get()` بترجّع **المفتاح نفسه** لو مفيش ترجمة، **ومحدش بيشتكي** — لا التحليل ولا أي اختبار. فكانت شاشة الإعدادات الإنجليزية فيها `rewardTermTitle` و`seasonSub` مكتوبين حرفيًا. اتكتبوا، **واتعمل اختبار يمنعها للأبد**. |

**وكمان تصويب لفظ حديث**: كان مكتوب «لا يزال لسانك رطبًا **بذكر** الله» والرواية «رطبًا **من** ذكر الله» — رواه الترمذي عن عبد الله بن بسر.

**الاختبار الجديد `test/l10n_keys_test.dart`** بيقرا ملف الترجمة نفسه، ويقارن الخريطتين، ويطلع رسالة بتسمّي **كل** مفتاح ناقص وفي أنهي لغة. وكمان بيثبت ٥٧ نص بعينهم في اللغتين، وبيتأكد إن العربي عربي والإنجليزي إنجليزي، وإن مفيش نص فاضي.

> **النمط اللي اتكرر**: تلاتة من الخمسة دول **ماكانوش هيبانوا على موبايل بالمطور بيتكلم عربي على شاشة كبيرة**. الخلل كان في الإتاحة، وفي الإنجليزي، وفي تصفّح أسبوع فات. وده بالظبط اللي بيحصل لما تراجع شغلك بدل ما تستنى.

---

## 24) تصحيح «نجسة» · بحث اللهجات والثقافات · hill climb للـ onboarding

### 24.0 التصحيح — «مبنقولش نجسة خالص»

> «مبنقولش نجسه خالص، دي كلمة عيب في العرف»

كان التطبيق بيقول «إنتِ مش نجسة — بدنك طاهر»، بحسن نية: الستات بيجوا شايلين الخوف ده بالظبط، فالنفي كان مقصود يطمّن. **بس الكلمة نفسها هي الإهانة في العرف**، وتكرارها عشان تنفيها بيحطّها قدام عينيها وفي بقها، والنفي مابيرجّعهاش.

**اتشالت خالص، في اللغتين**، والسطر بقى إثبات مش نفي:

- عربي: **«بدنك طاهر — والحمد لله. والعبادة مفتوحة ليكي.»**
- إنجليزي: **"Your body is pure — praise be to Allah. Worship stays open to you."**

**والقاعدة في الكود اتغيرت** — بقى فيه قائمتين:

| القائمة | القاعدة | مثال |
|---|---|---|
| ممنوعة **إلا لو منفية** | النفي هنا هو المواساة فعلًا | «إنتِ مش متأخرة» ✓ |
| ممنوعة **خالص** — ولا النفي ينفع | الكلمة نفسها هي الإهانة | نجس · نجسة · نجاسة · قذر · وسخ · رجس — و impure/unclean/filthy |

الاختبارات كانت بتثبّت السلوك القديم، فاتقلبت: النفي بقى **متوقع إنه يفشل** المسح، وفيه اختبار جديد بيقرا **جدول الترجمة كله** — مش قسم الستات بس — وبيفشل لو الكلمة ظهرت في أي مكان في التطبيق بأي لغة.

---

### 24.1 البحث — عادات وثقافات ولهجات

#### (أ) المخاطبة في العربي نظام علاقات، مش لغة واحدة

- **الكنية** («أم فلان») هي **أرقّ ما تُنادى به المرأة** في العرف العربي — أكرم من اسمها الشخصي. «في المجتمعات العربية المرأة مُصانة ونفيسة، فنداؤها باسمها فيه قلّة أدب».
- **الأكبر سنًا** بيتنادوا بصيغة القرابة حتى لو غرباء: ياخالة · ياعمّو · ياحاجّة · ياطنط · يا جدّتي. والجدّ والجدّة بيتنادوا «جدّي/جدّتي» **من غير اسم**.
- **حاجّة** و**أستاذة** و**سِت** (في الأردن) ألقاب احترام.
- **العربي لغة مذكّر ومؤنث في المخاطبة** — والنهاية بتتغير: مصري «عاملة إيه؟»، خليجي «شلونِش؟»، شامي «كيفِك؟»، مغاربي «لاباس عليكِ؟».
- **صيغ المجاملة بتختلف تمامًا**: مصر «ميرسي / العفو» · الشام «يسلمو» · الخليج «مشكور / الله يعطيك العافية» · المغرب «بارك الله فيك / بلا جميل» · الجزائر «صحيت» · تونس «يعيشك».
- **الترحيب**: مصر «نوّرت/نوّرتي» · الحجاز «حيّاك الله» · الخليج «يا هلا والله» · الشام «يا أهلا وسهلا» · المغرب «مرحبا بيك».

#### (ب) الـ onboarding — الأبحاث كانت هتمنعني من الغلطة

ده أهم سطر في البحث كله:

> **«Cut to three screens or fewer before value. Each additional screen before value typically drops completion by 10–15%.»**
> **«Ask a question only if the answer changes the first screen. Otherwise it is a step, and steps multiply.»**
> **«Questions that vanish into a database read as a survey, and surveys get abandoned.»**
> **«The ideal onboarding flow takes 30–60 seconds and consists of 2–4 screens maximum.»**
> **«Tell people what to expect before you ask them for anything.»**

يعني **الطلب بتاعك لو اتعمل بالطريقة البديهية (شاشات جديدة) كان هيضر**. فاتعمل بالطريقة اللي البحث بيقول عليها:

1. **مفيش شاشة جديدة** — السؤالين جوّه خطوة الترحيب الموجودة أصلًا. نفس عدد الشاشات، معنى أكتر.
2. **لمس مش كتابة** — مفيش كيبورد بينها وبين التطبيق.
3. **الإجابة بتعمل حاجة قدام عينيها** — كارت معاينة بيغيّر الجملة بلهجتها وبالصيغة اللي اختارتها **وهي لسه بتضغط**. ده الفرق بين سؤال بيستاهل وسؤال استبيان.
4. **التخطي مبيكسرش حاجة** — فيه اختيار افتراضي صح متعلّم عليه من الأول، وسطر «خليه دلوقتي — أغيّره بعدين».
5. **المدة معلنة من الأول** — «٣ خطوات صغيرة، حوالي نص دقيقة». البحث لقى إن السطر ده لوحده بيرفع الإكمال من غير ما يشيل سؤال واحد.
6. **الخيارات بكلامها هي** — «زي صاحبك» · «زي أخوك الكبير» · «زي أبوك أو أمك» · «زي جدّتك» · «زي معلّمك» — مش كلام المنتج زي «نبرة الصوت» و«الشخصية».
7. **الكنية مش في الـ onboarding** — دي الحاجة الوحيدة اللي محتاجة كيبورد، والبحث بيقول إن «كل خانة كتابة بوابة رسوم». فاتحطت في الإعدادات، وده بالظبط نمط «اطلب أكتر لما المستخدم يبقى جوّه».

#### (ج) البحث — الشكل واللبس

> **«Don't add a single "muslim" preset and call it done. Provide multiple styles and let players make choices.»**
> **«Hijab is not monolithic. Design multiple options to represent age, region, religious practice, and personal taste.»**
> **«A single hijab asset used for every character»** = خطر · **«Create multiple styles and regional variants»** = الحل.

فاللي اتبني:
- **مفيش غطا للرأس خيار دائم** — لأن إجبار واحدة عليه قلّة أدب زي بالظبط إنك ماتعرضهوش خالص.
- **لبس إقليمي فعلًا**: الخليج عباية وثوب وشماغ · الحجاز ثوب وغترة · مصر جلابية · المغرب جلابة وقفطان · الجزائر بلوزة وقندورة · تونس جبّة · ليبيا لبس ليبي · الشام شال وشماغ.
- **امرأة جدة مابتتشافلهاش جلابة، ومغربية مابتتشافلهاش عباية** — وعليه اختبار.
- **كل خيار بيغيّر الرسمة فعلًا** (طرحة/خمار/أميرة/من غير غطا · شماغ/غترة/عمامة/طاقية/شعر) — واللي مش هيختلف شكله **مااتعرضش كخيار أصلًا**، لأن اختيار مابيغيّرش حاجة أوحش من مفيش اختيار.

---

### 24.2 اللي كان غلط واتكشف بالبحث

| # | المشكلة | الدليل |
|---|---|---|
| ١ | **التطبيق كان بيكلم الست بصيغة المذكر** | كل سؤال المزاج كان مكتوب مذكر وبيتعرض للكل. ست مصرية كانت بتقرا «عامل إيه؟» وكلامها هي «عاملة إيه؟». خليجية كانت بتقرا «شلونك؟» و«شلونِش؟» هي كلامها. **وفيه اختبار لكل لهجة دلوقتي.** |
| ٢ | **صوت المرشد كان «أخ كبير» لكل الناس** | `coachVoiceAr()` كانت مكتوب فيها «بأسلوب أخ كبير طيب» **ثابتة**. غلط للست، وغلط لكبير السن، وغلط لأي حد عايز صاحب. بقت حسب اختيارها. |
| ٣ | **٥ لهجات من ٩ كانت بتقول نفس «صباح الخير»** | أبسع طريقة تقول لحد «إحنا مابصّينّاش إنت فين». بقوا ٨ تحيات مختلفة: «صباح الفل» · «صباح الله بالخير» · «صباح النور» · «لاباس عليك؟» · «لاباس؟» · «عالسلامة؟» · «شن حالك؟». |
| ٤ | **الترحيب والشكر كانوا مكتوبين وماحدش بيستخدمهم** | كود ميت. دلوقتي بيظهروا في أول جملة المرشد بيقولها. |

---

### 24.3 اللي اتبنى

**ملفات جديدة**: `lib/logic/coach_persona.dart` (مين المرشد + شكله + المخاطبة بكل لهجة) · `lib/providers/coach_persona_provider.dart` · `lib/widgets/onboarding/persona_picker.dart` · `test/coach_persona_test.dart` · `test/persona_picker_test.dart` · `test/dialect_culture_test.dart`.

**الإعدادات**: قسم جديد «المرشد ده يبقى مين بالنسبالك» + خانة الكنية.

**الخصوصية**: `coachPerson` · `coachLook` · `coachKunya` · `coachPersonaAsked` **مش في قائمة النسخ السحابي**، وعليه اختبار.

**المعاينة الحيّة** — الجملة اللي بتتغير وهي بتضغط:
- القاهرة: «يا صاحبتي — نوّرتي، عاملة إيه النهارده؟»
- جدة: «يا بنتي — يا هلا والله، شلونِش اليوم؟»
- الدار البيضاء: «يا أم محمد — مرحبا بيك، لاباس عليكِ اليوم؟»

---

### 24.4 ملاحظة على الاختبارات

الاختبار الجديد `dialect_culture_test.dart` كان **هيفشل** لأنه بيتأكد إن تحية الصبح مختلفة بين اللهجات — و٥ من ٩ كانوا لسه بيتشاركوا «صباح الخير»، والجزائري والمغربي كانوا متطابقين. **ماخفّفتش الاختبار — صلّحت الكلام.** بقى فيه ٨ تحيات مختلفة بدل ٥.

> **ده بالظبط شغل الـ hill climb**: الاختبار مش بيقيس الكود، بيقيس **البحث**. لو البحث قال «اللهجات لازم تختلف»، الاختبار بيفشل لو مااختلفتش.

---

## 25) تدقيق الـ UX من أوله لآخره — هل الـ UI كله متناسق؟

الجواب المختصر: **لأ، ماكانش. وفيه ٦ حاجات اتقاست بالأرقام مش بالانطباع.**

الطريقة: مسح مصدري على كل ملفات `lib/` (١٢٠ ملف) + حساب تباين WCAG لكل تركيبة لون فعلية + مقارنة كل عنصر بنفسه عبر الشاشات.

---

### ٢٥.1 ألسنة التنقل التلاتة كانت **غير مقروءة بالليل**

ده أسوأ عيب لقيته في الجلسة كلها، وموجود من قبل أي شغل عملته.

خلفية اللسان = `Color.alphaBlend(tape, card)` — لون شريط واشي مخلوط بلون الكارت — والكلمات كانت **لون ثابت أسود تقريبًا**.

| اللوحة | اللسان | السطح الفعلي | التباين |
|---|---|---|---|
| راجع فاتح | ١ / ٢ / ٣ | `#D7B3DA` `#E3F7DD` `#D1BFCB` | ٧.٦٥ · ١٢.٥٥ · ٨.١١ ✓ |
| **راجع غامق** | ١ / ٢ / ٣ | `#664464` `#4C5242` `#72565E` | **١.٧٤ · ١.٧٥ · ٢.١٦** ✗ |
| **ست غامق** | ١ / ٢ / ٣ | `#616447` `#72675C` `#50534B` | **٢.٣١ · ٢.٥٧ · ١.٨١** ✗ |

المطلوب في WCAG AA **٤.٥:١**. يعني «اليوم» و«الإحصائيات» و«الإعدادات» — تلات كلمات بتتنقل بيها في التطبيق كله — كانوا **مش خافتين، كانوا مختفيين**.

**الحل**: `AppInk.on(Color)` — بيختار الحبر **من السطح نفسه** مش من الثيم. اتحسب على كل الـ ١٥ سطح اللي الخمس لوحات بتنتجها: **أسوأ حالة دلوقتي ٥.٥١:١**.

---

### ٢٥.2 رسالة المرشد اليومية كانت **فاضية بعد المغرب**

نفس شكل الغلطة: ورقة كريمية ثابتة، والكلام متلوّن بـ`context.palette.ink` — وده غامق بالنهار و**كريمي بالليل**.

> حبر كريمي `#EDE4D0` على ورق كريمي `#F1E5D2` → **١.٠٢:١**

واحد وصحر من واحد. الكلمة مش موجودة. نفس الكلام على كارت الموديل المحلي، وعلى **٦ مواضع في كارت الجمعة** حيث السطر الرمادي كان معمول للصفحة الغامق ومطبوع على ورقة خضرا فاتحة: ٢.٩٨:١ نهارًا و١.٩٥:١ ليلًا.

**والسبب الأعمق**: البدائية نفسها كانت بتحلّها صح من الأول — `StickyNote` بتدمج `DefaultTextStyle` غامق على كل ورقة — **والمواضع كانت بتلغيها**.

**الحل**: `NoteInk` — **حبر الورقة بتاع الورقة، بيتحسب من سطوع الورقة نفسها، مش من الثيم المحيط**، لأن الورقة الصفرا بتفضل صفرا بالليل حتى لو الصفحة حواليها غامت.

---

### ٢٥.3 البدائية نفسها كانت بتحارب اللي بيستخدمها

`StickyNote` كانت بتخلط **كل لون ورقة ٣٢٪ ناحية البيج** عشان تبان زي ورق الكشكولة المعتّق. حلو — بس كانت بتطبقها **من غير شرط**، فأي موضع اختار بعناية أخضر غامق لليل كان بياخد `#22322C` راجع `#62675A` — أخضر عكر ماينتميش لأي ثيم.

دلوقتي الغسل بيتطبق على الورق الفاتح بس.

---

### ٢٥.4 «حبر على ورق» كان مكتوب بـ **٨ ألوان مختلفة**

| اللون | الدور | عدد المواضع |
|---|---|---|
| `0xFF3B3320` | الافتراضي · الحالة الفاضية · المكتبة | ٥ |
| `0xFF2E2614` | اللياقة · الأطفال · الإحصائيات | ١١ |
| `0xFF2B2B2B` | التذكيرات المرحة | ١٤ |
| `0xFF2E3446` | زرار المرشد العائم | ٢ |
| `0xFF6B5A2E` | الرمادي التاني | ٢ |
| `0xFF6A5C38` | رمادي اللياقة | ٣ |
| `0xFF5A5A5A` / `0xFF4A4A4A` | رماديين في نفس الملف | ٤+١ |

**٤٠ موضع، ٨ قيم، لدور واحد.** دلوقتي كلهم `NoteInk.onPaper` / `NoteInk.mutedOnPaper` — والزوج ده متحقق منه على كل ورق التطبيق: **أسوأ حالة ٨.٩٩:١ و٤.٨٣:١**.

*(وملحوظة أمانة: سكريبت التوحيد بتاعي غيّر كمان لون الأيقونات الافتراضي في `doodle_icons.dart` — ودي مش حبر ورق دي حبر عام. اتراجعت عنها وحطيت لها ثابت باسمها.)*

---

### ٢٥.5 **١٨ نصف قطر مختلف**، والكلاس المسؤول عنها متستخدم مرتين

القيم الموجودة: `2,3,4,5,6,7,8,10,12,14,16,18,20,22,24,30`.
و`AppRadius` — الكلاس المفروض يجاوب على السؤال ده — **متستخدم مرتين** في ٣٥٬٠٠٠ سطر.

المقياس ماتفرضش من برّه؛ **اتقرا من اللي التطبيق بيعمله فعلًا وبعدين اتلمّ**:

| كان | الدور | بقى |
|---|---|---|
| ١٢ · ١٤ · ١٦ | كروت وبلاطات | `AppRadius.md` |
| ١٨ · ٢٠ · ٢٢ | رقايق شيت وكروت كبيرة | `AppRadius.lg` |
| ٢٤ · ٣٠ | أقراص (pills) | `AppRadius.pill` |
| ٨ | صناديق جوّه كارت | `AppRadius.xs` |
| ≤٧ | تفاصيل مرسومة بالإيد — نقطة، شريط | **سايبينها زي ما هي** |

**من استخدامين لـ ٧٠ استخدام.**

---

### ٢٥.٦ مفيش حاجة في الصفحة بتبدأ عند نفس الحرف

الخط الأحمر في الورق بيت رسمه عند **س = ٣٤**. والمفروض الكلام المكتوب يبدأ بعده، زي ما بتكتب في كراسة. التطبيق كان بيختار الرقم ده **بالإيد في كل موضع، وبيختار مختلف**:

| العنصر | بيبدأ عند |
|---|---|
| العناوين | ٤٦ |
| النتي اللاصقة | ٤٢ |
| شريط الأسبوع والإحصائيات | ٤٢ |
| عناوين جوّه الكروت | ٣٢ |
| **الـ onboarding — ٣ خطوات ورا بعض** | **٤٨ · ٥٦ · ٥٦** |

**ست أرقام لقرار واحد.** وأول تجربة للمستخدم كانت بتنطط يمين وشمال بين خطواتها.

دلوقتي `AppSpace.gutter` و`AppSpace.gutterTight` في ٢٦ موضع.

**واستثناء واحد مقصود ومكتوب**: `JournalNote` — الكارت الملزوق — بيعدّي على الخط الأحمر **عن قصد**، زي صورة ملزوقة في كراسة حقيقية. كان صح من الأول، بس كان شكله غلط عشان مفيش حاجة بتقول إنه مقصود.

---

### ٢٥.7 الخط المتعرج تحت العنوان كان بـ **٤ عروض**

| المكان | العرض |
|---|---|
| onboarding خطوة ١ | ١٤٠ |
| onboarding خطوة ٢ | ١١٠ |
| onboarding خطوة ٣ | ١٠٠ |
| التبويبات | ١٢٠ |

وكمان ٣ مسافات مختلفة بينه وبين السطر اللي تحته. دلوقتي `PageHeading` — ودجت واحدة بتملك العنوان والخط والمسافة، مستخدمة في الخمس مواضع.

---

### ٢٥.8 ٦ صفوف كانت هوامشها على **الناحية الغلط في العربي**

كلهم نفس الشكل: إيموجي في أول السطر وبعده كلام، بـ`fromLTRB(12, 10, 8, 10)` — وده بيحط المساحة الأكبر على **الشمال الفيزيائي** مهما كانت القراءة. في العربي الإيموجي بيروح يمين والمساحة مابتروحش معاه. بقى `EdgeInsetsDirectional.fromSTEB`. باقي التطبيق كان صح — دول كانوا الاستثناء، وده نوع تاني من عدم التناسق.

---

### ٢٥.9 والحاجة اللي بتخلّي ده مايتكررش

`test/ui_consistency_test.dart`:

- كل الـ ١٥ سطح لسان تبويب في الخمس لوحات مقابل WCAG AA
- الحبر الأساسي **والسطر التاني الأهدى** على كل ورقة من الـ ١١ ورقة اللي التطبيق بيستخدمها
- إن الورقة الغامقة بتفضل غامقة ومابتتغسلش ناحية البيج
- **٦ حراس مصدر**: مفيش `p.ink`/`p.muted` جوّه `StickyNote` تاني · مفيش هوامش شمال/يمين غير متماثلة · مفيش نصف قطر سطح من غير اسم · مفيش هامش مكتوب بالإيد · مفيش خط متعرج عنوان برّه `PageHeading` · ومفيش الكلمة العيب في أي نص منشور

ومساعد التباين نفسه متحقق منه ضد ٢١:١ و١:١، عشان الاختبارات كلها ماتوافقش على مسطرة مكسورة.

---

### ٢٥.10 اللي **كان متناسق أصلًا** — والإنصاف يقتضي ذكره

- **نظام الألوان**: ٥ لوحات (راجل فاتح/غامق · ست فاتح/غامق · طفل) مبنية على نفس البنية، والوضع الليلي **كراسة غامقة حقيقية** مش مجرد عكس ألوان (`paper #1C1A16` · `card #26231D` · `ink #EDE4D0`).
- **الخطوط**: ٤٧٥ استخدام لـ`context.text.*` مقابل ٥٩ `fontSize` مكتوب بالإيد — نسبة ٨٩٪ ملتزمة.
- **الألوان الدلالية**: `CategoryColors` موثّقة وبتفضل ثابتة عبر الأدوار، والمكتوب فيها **سبب** كل قرار تباين.
- **الحالة الفاضية**: `EmptyState` واحدة مستخدمة في كل مكان.
- **اللمسات**: كل التبويبات ≥٤٨dp، والزرار العائم ≥٤٨dp بتباين ١٠.٤٨:١.

يعني المشكلة ماكانتش «مفيش نظام تصميم» — **كان فيه نظام تصميم كويس، والتطبيق مش ملتزم بيه في كل حتة.** وده بالظبط اللي التدقيق كشفه والتدقيق لوحده كان هيكشفه.

---

## 26) تدقيق الـ UX — الجولة التانية: الأيقونات، الحركة، الوصول

الجولة الأولى (§25) غطّت الألوان والحواف والمحاذاة. دي الطبقات اللي تحتها.

---

### ٢٦.1 التطبيق كان بيرسم أيقوناته **بإيدين مختلفتين**

أيقونات الكراسة **مرسومة بالإيد عن قصد** — خطوط مهزوزة، أطراف مدوّرة، زيادة بسيطة عن آخر الخط. و`Doodle` بيرجع لـ`Icon` عادي بتاع Material لو مالقش رسمة — **من غير أي تحذير، من غير اختبار بيفشل، من غير ما يبان في الكود**.

فالتطبيق كان بيطلب ٢٦ أيقونة، وبياخد ٢٢ بقلم الكراسة و**٤ بأيقونات Material هندسية حادة**، جنب بعض على نفس الشاشة.

**واتنين من الأربعة كانوا أيقونات موجودة أصلًا، متطلّبة باسم نسخة مختلفة**:

| المطلوب | الموجود |
|---|---|
| `Icons.close` | `Icons.close_rounded` ✓ |
| `Icons.delete_outline` | `Icons.delete_outline_rounded` ✓ |

> **زرار قفل واحد في تطبيق واحد، مرسوم بإيدين مختلفتين، من غير ما حد يختار كده.**

**الحل**: ١٠ استخدامات `Icon(Icons.…)` خام بقت `Doodle`، و**٧ أيقونات ناقصة اترسمت بنفس القلم** — دبوس الخريطة، علامة الموقع، القفل، المنزلقات، الزائد والناقص جوّه دايرة، والنقطة. دلوقتي **نظام أيقونات واحد: ٣٠ أيقونة، كلهم مرسومين بالإيد، صفر أيقونات خام.**

---

### ٢٦.2 التطبيق كان عارف WCAG 2.2.2 ومطبّقها في **٥ مواضع من ١٠**

الملاحظة على زرار المرشد العائم فيها **خمس سطور بتستشهد بالقاعدة**: «مفيش حاجة تتحرك لوحدها أكتر من خمس ثواني من غير طريقة توقفها» — ومطبّقاها بعناية.

**وفي نفس التطبيق**:

| الحاجة | كانت بتعمل إيه |
|---|---|
| **حلقة الإنجاز على الشاشة الرئيسية** | بتلف يمين وشمال **للأبد** كل ٩٠٠ms من ساعة ما اليوم يكمل، طول ما التطبيق مفتوح |
| رسمة الصلاة الجاية | بتطلع وتنزل **للأبد**، دورة ١.٣ ثانية |
| عدّاد التهاني الجديدة | بينبض **للأبد**، دورة ٦٠٠ms |
| سطر «بفكّر» في شات المرشد | بيروح وييجي **للأبد** |
| سطح الميّه في الكوباية | بيتموّج **للأبد** |

> ودي **مش مسألة ذوق**. الحركة المستمرة فعلًا مزعجة لأي حد عنده دوار دهليزي (vestibular)، وإعداد إيقافها موجود في كل موبايل.

**الحل**: الحلقة بتحتفل **مرة واحدة** وبعدين بتسكت. والباقي بيقف لما النظام يطلب تقليل الحركة.

**وكمان**: سؤال «هل تم تقليل الحركة؟» نفسه كان بيتجاوب بـ**٥ صيغ مختلفة** في الكود. دلوقتي واحد: `AppMotion.reduced(context)`.

---

### ٢٦.3 **٨ زراير أيقونة من غير `tooltip`** — يعني من غير اسم مسموع

في فلاتر، الـ`tooltip` بتاع `IconButton` **هو كمان اسمه عند قارئ الشاشة**. من غيره الزرار **ساكت خالص** لما حد يقراه بصوت، و**مابيقولش حاجة** لما حد يضغط مطوّل — وده مهم في تطبيق شرطه إن ست كبيرة تستعمله.

وواحد فيهم كان `tooltip: '↪'` — **صورة سهم**، قارئ الشاشة بيقراها «سهم ناحية اليمين بخطّاف» أو مابيقولش حاجة.

كلهم دلوقتي بيقولوا هما بيعملوا إيه، باللغتين (٤ مفاتيح جديدة · **٩٢٦ مفتاح في كل خريطة، والمجموعتين متطابقتين**).

---

### ٢٦.4 مؤشر التحميل جوّه الزرار كان بـ **٣ أحجام**

١٨ · ٢٠ · ٢٢ — مكتوب بالإيد كل مرة، بنفس السُمك كل مرة. نفس الحاجة، نفس الشغلانة، ٣ أحجام. دلوقتي `ButtonSpinner` واحد.

*(وتصحيح أمانة: كنت هقول إن المؤشرات اللون الافتراضي بتاعها أزرق Material جوّه كراسة — **مش صحيح**. الثيم معمول `useMaterial3: true` و`colorScheme` مزروع من `p.pen`، فالمؤشر بياخد لون القلم صح. التناقض كان في الحجم بس.)*

---

### ٢٦.5 والحراس

٥ قواعد جديدة في `test/ui_consistency_test.dart`:

1. **نظام أيقونات واحد** — مفيش `Icon(Icons.…)` خام، وكل `Doodle(Icons.X)` لازم يكون له رسمة فعلًا
2. **كل زرار أيقونة ليه اسم مسموع**
3. **مفيش حاجة بتتحرك للأبد** من غير احترام تقليل الحركة
4. **جواب «تقليل الحركة» بيتقري بطريقة واحدة بس**
5. **مؤشر الزرار ودجت واحدة**

وحارس الحركة **مكتوب فيه بصراحة إنه على مستوى الملف مش السطر** — لأن ٣ مواضع محروسة صح بعيد عن سطر `repeat()` نفسه، وقاعدة على مستوى السطر كانت هتفشل ظلمًا. **الاختبار الكذاب أوحش من مفيش اختبار.**

---

### ٢٦.6 الحصيلة — ١١ تناقض في جولتين

| # | التناقض | القياس |
|---|---|---|
| ١ | ألسنة التنقل بالليل | **١.٧٤:١** بدل ٤.٥ |
| ٢ | رسالة المرشد اليومية | **١.٠٢:١** |
| ٣ | حبر الورقة | ٨ ألوان لدور واحد |
| ٤ | أنصاف الأقطار | ١٨ قيمة · التوكنز مستخدمة **مرتين** |
| ٥ | بداية المحتوى | ٦ أرقام · الـonboarding **٤٨/٥٦/٥٦** |
| ٦ | الخط المتعرج تحت العنوان | ٤ عروض · ٣ مسافات |
| ٧ | هوامش RTL | ٦ صفوف مقلوبة |
| ٨ | **الأيقونات** | **نظامين · ٤ أيقونات بإيد غريبة** |
| ٩ | **الحركة** | **٥ حاجات بتتحرك للأبد · ٥ صيغ لنفس السؤال** |
| ١٠ | **أسماء الزراير** | **٨ زراير ساكتة** |
| ١١ | مؤشر الزرار | ٣ أحجام |

**واللي كان متناسق أصلًا ومحتاجش إصلاح**: نظام الألوان (٥ لوحات، والليلي كراسة حقيقية) · الخطوط (٨٩٪ على التوكنز) · `CategoryColors` الموثّقة · `EmptyState` واحدة · كل اللمسات ≥٤٨dp · ألوان مؤشرات التحميل.
