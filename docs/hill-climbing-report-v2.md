# تقرير Hill Climbing v2 — مسلم ديلي تراكر / كراستي (Flutter)

**التاريخ:** 2026-12-24 · **النطاق:** `main` (نسخة Muslim Leader / Korrasti الأساسية) + مقارنة مع فرع `local-coach` + رؤى للتطبيق الفعلي على Supabase

**المنهجية:** ٤ دورات Hill Climbing — كل اقتراح بيتنقح حسب: الحجم 35% + الأداء/زمن البدء 35% + التجربة 20% + الصيانة 10% − مخاطر. كل مكسب مقترح بمرجع repo/توثيق، وكل تغيير منفَّذ مُعلَّم بـ ✅.

---

## 0) صورة سريعة: النسختين وآخر PR

| | النسخة الأساسية (`main`) | النسخة المحلية (`local-coach`) |
|---|---|---|
| آخر commit | `dd35b55` — دمج PR **#24** (Offline Coach) | `55d6971` — متقدمة 12، متأخرة 21 عن main |
| المعرّف | `com.marwanabdulhady.korrasti` | معرّد مختلف (فرع `claude/local-coach-application-id`) |
| الحالة | فيها Offline Coach بعد الدمج | تفرعت قبل بعض مميزات main |

**آخر PR المدمج (#24) — "Download offline coach models inside Korrasti":**
- جاب الموديلات وتحميلها من `local-coach` إلى main: اختيارات Nile-Chat 4B/3B وGemma 4 (2.1–5.0 GB) من Hugging Face.
- النماذج في مجلد `no-backup`، التحميل يكمل بعد إغلاق الشاشة، يستأنف بعد الإيقاف.
- الرسائل المحلية ما بتبعتش للـ cloud coach، والمحادثة بتترتب بالتناوب زي ما Gemma محتاج.
- **الحجم:** أول build كان **146.3 MB** (main قبله ≈ 71 MB). التاني ضغط المكتبات_NATIVE وشال GPU backends من x64.
- مكالمات PRs المفتوحة بعدده: #25 (هوية الدفتر + أصوات + next-step — **100 ملف!**) و #26–#31 مكدّسة فوقها (صوت، مشاريع، بحث، إنفاق، مراقبة استخدام الهاتف).

**الخلاصة:** النسختين اتوحدت فعليًا في main بعد #24. `local-coach` بقت أرشيف مفيد للمقارنة مش مصدر حي.

---

## 1) خط الأساس قبل تعديلات هذه الجولة (Baseline v2)

| المقياس | القيمة |
|---|---|
| ملفات Dart في `lib/` | 99 ملف — **26,994 سطر** |
| ملفات `test/` | 2,142 سطر (269+ اختبار) |
| إجمالي | **~29,136 سطر** |
| شاشات / ودجات | 9 شاشات / 37 ملف ودجات |
| APK (fat، كل الـ ABIs) | **~146 MB** بعد #24 |
| أصول | أيقونات فقط (116KB) — مفيش صور |
| خطوط | google_fonts وقت التشغيل (5 عائلات handwriting) |
| `ref.watch` vs `.select` | 119 مقابل **16 فقط** |
| `RepaintBoundary` | 4 مواقع |
| `compute`/`Isolate.run` | **صفر** في `lib/` |
| `minifyEnabled`/`shrinkResources` | **غير مفعّل** |
| `shared_preferences` | في `dependencies` ولا يُستخدم في `lib/` إطلاقًا (اختبارات فقط) |
| فتح Hive في `main()` | 4 صناديق + Supabase + إشعارات **قبل أول إطار** |

**ملاحظة مهمة عن التقرير السابق:** تغييرات الجولة الأولى (copyWith، مصنع موحّد، ListView كسول، حذف google_fonts) **لم تصل إلى هذا الفرع** — إما ما اتعملتش أو اتعملت على شجرة تانية. `copyWith` موجود فعلاً في `DailyEntry` والـ Notifier بيستخدمه، لكن `google_fonts` و`shared_preferences` كانوا لسه في pubspec، و`main()` كان بيفتح كل الصناديق قبل أول إطار.

---

## 2) خريطة الـ Repos (تحديث جوهري)

### 2.1 مهارات رسمية ومجتمعية (الأهم في هذه الجولة)

| Repo | ★ | القيمة لنا |
|---|---|---|
| **[flutter/skills](https://github.com/flutter/skills)** | 3,276 | **مهارات رسمية من فريق Flutter**: `flutter-reducing-app-size`، `flutter-apply-architecture-best-practices`، `flutter-add-widget-test`… كلها بصيغة SKILL.md تصلح كـ CI gate |
| **[zakariaf/Flutter-Skills](https://github.com/zakariaf/Flutter-Skills)** | — | **20 مهارة عملية**: `flutter-performance` (const، select، RepaintBoundary، Isolate)، `app-startup-and-bootstrap` (ترتيب main() و deferred warm-up)، `dependency-hygiene` (بوابة رفض الحزم)، `design-system-structure` (**ممنوع google_fonts وقت التشغيل**)، `i18n-rtl-l10n`… |
| **[leehack/llamadart → skills/llamadart-flutter-app](https://github.com/leehack/llamadart)** | — | مهارة مخصصة لـ Flutter+llamadart: إدارة الـ Engine، dispose، streaming بدون setState لكل token، **تقليل الحزم عبر `hooks.user_defines`** |
| [Solido/awesome-flutter](https://github.com/Solido/awesome-flutter) | 62,313 | كتالوج الماستر (لا يتغير) |
| [erluxman/awesomefluttertips](https://github.com/erluxman/awesomefluttertips) | 2,925 | نصائح قصيرة للمراجعة السريعة |
| [bamlab/flashlight](https://github.com/bamlab/flashlight) | 1,623 | Lighthouse للأندرويد — audit للأداء على جهاز حقيقي |
| [VeryGoodOpenSource/very_good_performance](https://github.com/VeryGoodOpenSource/very_good_performance) | 79 | قياس أداء آلي فوق Flutter Driver |

**الحكم:** نضيف `zakariaf` skills كمرجع لـ CI review، ونستخدم مهارة `flutter-reducing-app-size` من `flutter/skills` كقائمة تحقق بعد كل PR يلمس `pubspec` أو الأصول.

### 2.2 حزم UI — الحكم يتأكد

| الحزمة | ★ | الحكم |
|---|---|---|
| Forui / flutter-shadcn-ui | 2,868 | ❌ لا نستوردهما (حجم + قفل تصميمي) — نفضل Material 3 + Tokens |
| flutter_animate | 1,123 | ⚠️ موجود أصلًا في pubspec — نقيّم حجم contributionه في `--analyze-size` |
| fl_chart | 7,598 | 🟡 مرشح للتحليلات لاحقًا؛ لقطة Streak بـ CustomPainter أرخص |
| Rive (rive-flutter) | 1,550 | 🟡 لو احتجنا حركات معقدة للأيقونات المرسومة يدويًا (PR #25) |

### 2.3 مهارات الحجم والتشغيل (من الوثائق الرسمية)

- **`flutter/skills` → flutter-reducing-app-size**: قياس بـ `--analyze-size` → DevTools App Size → baseline في الـ repo → فشل CI لو الحجم زاد فوق حد.
- **zakariaf → app-startup-and-bootstrap**: ترتيب `main()` = crash handlers → قراءة الإعدادات → `bootstrap()` → `runApp` → warm-up في `addPostFrameCallback`. **ممنوع** أي `await` ثقيل قبل أول إطار عدا فتح الـ DB.
- **zakariaf → dependency-hygiene**: caret ranges، lock ملتزم، بوابة حزم (network/telemetry/أثقل من لزومها)، فحص الشجرة العابرة.

---

## 3) أنماط التطبيقات والتصميم (Pinterest / Dribbble / متاجر)

### 3.1 من Pins ولقطات فعلية

| النمط | المصدر | عندنا | الاقتراح |
|---|---|---|---|
| **Hero صلاة واحدة** + عدّاد قوسي + تاريخ هجري/ميلادي | Muslim Minder | `NextPrayerCard` موجود | ✅ نثبّته كأول شيء في الهوم بعد #25 |
| **Streak Card** "1/3 Days — 33%" | Salah Tracker Notion | `gamification_stats` جاهز | ✅ نضيف بطاقة Streak بصرية أعلى الـ Dashboard |
| **شبكة الأسبوع** (أيام × صلوات ✓/فارغة) | Everyday Muslim | `WeekStrip` موجود | ✅ نوسّعها لتشمل صلوات + صيام + ورد |
| **تقويم شهري Heatmap** ملوّن | Gapsy (Pinterest) | جزئي في MonthView | 🟡 نضيف heatmap للالتزام اليومي (ألوان من palette الدفتر) |
| **Onboarding ≤ 3 شاشات** بإطارات أقواس | Quronía / رمضان Dark | `onboarding_screen` موجود | ✅ نراجع عدد الخطوات — PR #25 قصّر البدء لسؤال واحد في كل صفحة |
| **Bottom Nav ثابت** | Muslim Minder / Gapsy | `home_shell` موجود | ✅ |
| **وضع ليلي هادئ** (فوانيس/نجوم) | قرآن Onboarding | Dark theme موجود | ✅ PR #25 بيطوّره ليلًا حسب مواقيت الصلاة |
| **Lantern تضيء بالأعمال** + نجوم لليلة | **BetterMuslim** (App Store) | ❌ | 🟡 **اقتراح قوي:** فانوس أعلى اليوم يضيء مع كل عمل + "أنهِ يومك" يحوّل الأعمال لنجوم. متوافق مع مشهد السطح في #25 |
| **Prayer Lock** — يقفل التطبيقات وقت الصلاة | Everyday Muslim | ❌ | 🟡 ميزة قوية للخصوصية/التركيز — تحتاج `PACKAGE_USAGE_STATS` زي PR #31 |
| **Women Mode** توقف الأهداف أيام الدورة وتحمي الـ streak | Muslim Habits | جزئيًا (الظروف في #30) | ✅ نتأكد إن "عندي ظروف" بيحمي الـ streak فعلًا |
| **Qada tracker** للصيام المؤجلة | Muslim Habits / BetterMuslim | ❌ | 🟡 ميزة رمضانية عالية القيمة |
| **Fajr alarm بصورة سجادة الصلاة** | BetterMuslim | ❌ | 🟡 ميزة مميزة — كاميرا بدون إذن، تحفيز عملي |

### 3.2 هوية بصرية — القرار

نركّب الأنماط السبعة (Hero، Streak، شبكة أسبوع، Heatmap، Onboarding قصير، Bottom Nav، وضع ليلي) على **هوية النوت-بوك الورقية** بتاعة كراستي — مش نقلد الألوان البنفسجية السائدة. PR #25 بيذهب في الاتجاه الصح (قلم ورق، أصوات، مشهد سطح بالفوانيس).

---

## 4) Hermes — الحكم النهائي (محدَّث)

**Hermes** (meta/hermes، 11,497★): محرك JS من Meta — ترجمة AOT إلى Bytecode مضغوطة وقت البناء، mmap وقت الإطلاق، GC متزامن (Hades).

**لا يُزرع في Flutter أبدًا:**
- Flutter بيترجم Dart → Native AOT (`libapp.so`) — ميزة Hermes الأساسية موجودة عندنا **وأقوى** (مش bytecode بس، machine code).
- زرع محرك JS كامل = +حجم +تعقيد +ذاكرة بلا مقابل.
- مقارنة 2026: Flutter cold-start ~250ms مقابل RN+Hermes ~350ms؛ Flutter أسرع في الحركات الثقيلة (Impeller).

**الدروس المنقولة (وهي اللي نطبقها):**

| درس Hermes | التطبيق عندنا |
|---|---|
| التحويل وقت البناء مش وقت الإطلاق | ✅ خطوط handwriting مُجمّعة ومُقطّعة وقت البناء (نفّذناها)؛ R8/obfuscate وقت البناء |
| Whole-Program Optimization / حذف الكود الميت | ✅ `minifyEnabled` + `shrinkResources` (نفّذناها)؛ مراجعة `flutter_animate` في `--analyze-size` |
| تحميل ما تحتاجه فقط | ✅ `--split-per-abi` + Play AAB (نفّذناها)؛ `ListView.builder` و `.select` (توصية) |
| Bytecode صغير + GC ما يجمّدش التطبيق | Flutter: `Isolate.run` للعمليات الثقيلة، `RepaintBoundary` للطلاء |

**الصلة الوحيدة المباشرة:** لو نسخة الويب/Capacitor بقيت أساسية — فلسفة Hermes تنعكس هناك كـ Code-Splitting وLazy Routes في Vite — لا كمحرك نفسه.

---

## 5) OpenClaw — من Gateway لـ Skills إلى نمط كراستي

**OpenClaw** (396,730★ — نمو مذهل): Gateway ذاتي الاستضافة بيربط نماذج AI بقنوات مراسلة، بنظام **Skills** من ملفات `SKILL.md` + Memory + Cron.

### 5.1 لا نزرعه داخل الـ APK
Node Gateway لا يدخل في تطبيق موبايل، وأذوناته الواسعة وقابليته لحقن الأوامر مخاطر موثقة.

### 5.2 نمط Skills — التصميم المعماري المقترح

```
OpenClaw SKILL.md          →      كراستي Skills (Edge Functions)
─────────────────                  ─────────────────────────────
YAML frontmatter: name,      →    Supabase RPC / Edge Function:
  description, metadata            - prayer_times (حساب محلي أصلًا)
Markdown body: متى وكيف      →    - streak_check
  تُستخدم الأدوات                - family_digest (أسبوعي)
Allowlist لكل agent          →    - verse_and_dua (مصادر موثقة + إسناد)
                                 - fasting_reminder
                                 - bank_message_parse
```

**قواعد النقل:**
1. **الحساب محلي** (مواقيت الصلاة عبر `adhan` المدمج) — صفر تكلفة سيرفر.
2. **السيرفر للإيقاع العائلي فقط** (digest أسبوعي، تشجيع) عبر Cron.
3. **Allowlist صارمة** + مفاتيح على السيرفر + لا إجراء مالي/حساس بدون تأكيد بشري.
4. **جداول `ai_access`/`ai_usage`** تفرض الحصص (بند OpenClaw نفسه: حدود للملفات والحجم لكل turn).
5. **تنبيهات الصلاة تبقى محلية** على الجهاز.

### 5.3 تجربة قرار مقترحة
تشغيل OpenClaw الحقيقي على جهاز/سيرفر تجريبي منفصل أسبوعًا بحسابين (حسابك + عيلة تجريبية) — لو التفاعل حقيقي ننقل منطق الـ Skills لنسخة Edge خفيفة، ولو لا نوقف بلا خسارة.

### 5.4 ما نأخذه من مهارات OpenClaw لأنفسنا
- **ملفات SKILL.md قابلة للتحميل والترقية** — نستخدم نفس الصيغة لتوثيق مهارات المدرب المحلي (offline coach) والـ prompts.
- **`disable-model-invocation`** — بعض الأدوات تظهر في القائمة بدون ما تُنفَّذ تلقائيًا (مناسب لـ "تسجيل ما فعلته").
- **حدود الحجم لكل turn** — نطبقها على الرسائل اللي بتبعت للـ cloud coach.

---

## 6) جولات Hill Climbing (4 دورات)

### الجولة 1 — الحجم (35% من الوزن) 🔴 أولوية قصوى

**المشكلة:** APK fat ≈ 146 MB بعد إضافة llama.cpp. حد Play الأقصى 500MB لكن التنافسي الحقيقي < 20–30 MB.

**تشخيص مبني على أبحاث حقيقية (llamadart issues #463/#609):**

| البند | تقدير الحجم | الحل |
|---|---|---|
| 3 ABIs في ملف واحد | arm64≈72 + armv7≈41 + x64≈69 من الـ native libs | `--split-per-abi` أو Play AAB |
| ggml-cpu ×7 نسخ | ~11 MB لكل ABI | `cpu_profile: compact` ✅ نفّذناه |
| Vulkan + LiteRT + WebGPU | ~77 MB لو مش مقصوصة | `llamadart_native_runtimes: [llama_cpp]` + `backends: [cpu]` ✅ موجود + `cpu_profile` ✅ |
| R8 مطفأ | 2–5 MB | `minifyEnabled` + `shrinkResources` ✅ نفّذناه |
| رموز debug داخل الملف | مئات KB–MB | `--split-debug-info` + `--obfuscate` ✅ نفّذناه |
| google_fonts وقت التشغيل | لا يزيد الحجم لكن يفشل offline + FOUT | خطوط مُجمّعة ومُقطّعة ~970KB ✅ نفّذناه |
| `shared_preferences` غير مستخدم في الإنتاج | صفر تقريبًا (يأتي transitive أصلًا) | نقله لـ `dev_dependencies` ✅ نفّذناه |

**المستهدف بعد هذه الجولة:**

| القناة | قبل | مستهدف |
|---|---|---|
| تنزيل GitHub (arm64 فقط) | 146 MB fat | **~65–75 MB** split |
| تنزيل Play (arm64 AAB slice) | ~70–80 MB | **~60–70 MB** مع R8 + compact |
| هدف تنافسي طويل المدى | — | **< 30 MB** لو أخرجنا llama.cpp من الـ base install ونزّلناه كـ on-demand asset |

**⚠️ خيار استراتيجي (قرار مفتوح):** فصل الـ Offline Coach عن الـ base APK — إما Play Asset Delivery أو CDN خاص عند الطلب (نفّذنا منطق التحميل أصلًا!). ده هيرجّع الـ base install لحدود ~20–25MB. Deferred Components مش مستحسن الآن (Play Core bug مع targetSdk 34+ — flutter/flutter#195160).

**التنفيذ الآمن (✅ تم):**
```yaml
# pubspec.yaml — llamadart hooks
llamadart_native_backends:
  platforms:
    android-arm64: { backends: [cpu], cpu_profile: compact }
    android-x64:   { backends: [cpu], cpu_profile: compact }
```
```kotlin
// build.gradle.kts
isMinifyEnabled = true
isShrinkResources = true
```
```yaml
# CI: split-per-abi + obfuscate + split-debug-info + analyze-size
flutter build apk --release --split-per-abi \
  --obfuscate --split-debug-info=build/symbols --analyze-size
```

---

### الجولة 2 — الأداء وزمن البدء (35%)

**2.1 ترتيب `main()` — حسب مهارة `app-startup-and-bootstrap`**

الحالي:
```
Supabase.initialize → Hive×4 → NotificationService.init → runApp
```
المقترح:
```
FlutterError.onError + PlatformDispatcher.onError  (جديد — شبكة أمان)
Hive.openBox('settings') فقط                     (الحد الأدنى للإطار الأول)
runApp
  └─ addPostFrameCallback: open daily_entries/user_docs/gamification_stats
  └─ addPostFrameCallback: NotificationService.init
  └─ Supabase.initialize (لو AuthWrapper محتاجها — ممكن تبدأ مبكرًا متوازية)
```
**التكلفة/المخاطر:** منخفضة–متوسطة. `_init` في Notifier بيستخدم `Hive.box(...)` — لازم نتأكد إن الصناديق مفتوحة قبل أول `put`. نستخدم نمط "صندوق كسول + Future جاهزية" زي التقرير الأول.

**2.2 ضبط نطاق إعادة البناء — `.select`**

| | الآن | مستهدف |
|---|---|---|
| `ref.watch(provider)` كامل | 119 | أقل بكتير |
| `.select((s) => s.field)` | **16** | كل ما يتغيّر حقل واحد |

مثال أولوية:
```dart
// بدل:
final data = ref.watch(dailyEntryProvider);
// في الودجات اللي مهتمة بحقل واحد:
final water = ref.watch(dailyEntryProvider.select((s) => s.waterIntake));
```
**الخطوة:** فحص `dashboard/` و `prayer_widgets` و `worship_extras` — أعلى3 شاشات إعادة بناء.

**2.3 قوائم وحدود الطلاء**

- `ListView(` بدون builder في 4 مواضع (ai_widgets، fitness، money، adult_factory) — نفحص عددها ونحوّلها لـ `builder` لو > 20 عنصر.
- `RepaintBoundary` حول عدّاد الصلاة القوسي ومشهد السطح (اللي بيتحرك في #25) — كل حدود بـ layer memory، فـ جراحي.
- `Opacity`/`ClipRRect` = 18 مقابل `FadeTransition`/`AnimatedOpacity` = 7 — نستبدل `Opacity` في المسارات الساخنة.

**2.4 عزلات للعمليات الثقيلة**

صفر `compute`/`Isolate.run` في `lib/` — مرشحات:
- بحث القرآن (`quran_data.dart`)
- `insights.dart` / `period_summary.dart`
- فحص الرسائل البنكية القواعدية (`bank_sms.dart`)
- تحميل/فك تشفير أي JSON كبير

**2.5 البدء — GoogleFonts كان السبب الرئيسي لـ FOUT**

✅ **نفّذنا:** 5 عائلات handwriting (Caveat, Kalam, Marhey, Patrick Hand, Aref Ruqaa) مُنزّلة من `google/fonts`، مُقطّعة لـ Latin+Arabic+علامات ترقيم بـ fontTools:
- إجمالي **970 KB** (كانت هتنزل وقت التشغيل أو تفشل offline)
- ArefRuqaa: 111 حرف عربي · Marhey: 118 حرف عربي · Caveat/Kalam/PatrickHand: 58 حرف لاتيني
- تراخيص SIL OFL محفوظة في `assets/fonts/SIL-OFL-*.txt`
- `GoogleFonts.config.allowRuntimeFetching` اتشال من الاختبارات

---

### الجولة 3 — التجربة (20%)

**نفّذنا جزئيًا:** الخطوط المضمّنة = لا وميض خط + يعمل offline.

**توصيات PR #25 (مكدّسة — تُراجَع عند الدمج):**
1. مشهد السطح + فوانيس الصلاة = Hero بصري ممتاز — نثبّته.
2. أصوات الورق — تجربة حسّية قوية (لسه ما اتجربتش على موبايل).
3. "الخطوة التالية" بدل كروت الرؤى القديمة — أبسط وأسرع.

**نقاط UX من مراجعة الكود:**
- `TextEditingController` في بعض bottom sheets بيتعمل داخل builder — الـ `StatefulTextField` موجود ومستخدم جزئيًا؛ نطبّقه على `money_widgets` و `relatives_widgets` و `library_widgets` (اللي لسه بتعمل controllers يدويًا).
- Debounce للحفظ — نتأكد إن السلايدرز ما بتكتبش Hive مع كل تكة (الـ Notifier الحالي بيحفظ في كل `update*`).

---

### الجولة 4 — الصيانة والبنية (10%)

| البند | الحالة | التوصية |
|---|---|---|
| Hive vs Hive CE vs Drift | Hive 2.2.3 أصلي (توقّف 2022) | لا مهاجر الآن — قرار بعد رؤية حجم مزامنة Korrasti. Drift للـ Outbox لو المزامنة أعمقت |
| Shorebird | — | **اتّفق:** يُبنى عليه من أول Release إنتاجي. مجاني 5,000 patch install/شهر (خطة جديدة 14 ديسمبر 2026: Pro $20/25k). قيمة إصلاحات عاجلة بلا مراجعة المتجر |
| `flutter_lints` | موجود `analysis_options.yaml` | ✅ |
| بوابة الحزم | — | نضيف checklist من مهارة `dependency-hygiene` قبل أي `pub add` |
| قياس الحجم في CI | — | ✅ `--analyze-size` في البناءين. الخطوة التالية: أرشفة الـ JSON ومقارنة baseline |
| Deprecated APIs | `withOpacity`/`CardTheme` غير موجودة في العد | ✅ نظيف نسبيًا — نثبّت Flutter SDK وننظّف أي infos |

---

## 7) ما تم تنفيذه فعليًا في هذه الجولة ✅

| # | التغيير | الملفات | المكسب المتوقع |
|---|---|---|---|
| 1 | **خطوط handwriting مُضمّنة ومُقطّعة** (Caveat/Kalam/Marhey/PatrickHand/ArefRuqaa + OFL) | `assets/fonts/*` (14 ملف)، `pubspec.yaml` | offline أول طبقة، لا FOUT، −اعتماد الشبكة، ~970KB معروفة |
| 2 | **إزالة `google_fonts`** من الاعتماديات + تحديث الثيم والطباعة | `app_themes.dart`، `offscreen.dart`، `pubspec.yaml` | حذف HTTP code path، أخطاء أقل |
| 3 | **تنظيف الاختبارات** من google_fonts | 5 ملفات `test/*` | تطابق مع البنية الجديدة |
| 4 | **`shared_preferences` → `dev_dependencies`** | `pubspec.yaml` | صفر تأثير على الإنتاج (لم يكن يُستخدم في `lib/`) |
| 5 | **`cpu_profile: compact`** لـ llamadart | `pubspec.yaml` | ~5–11 MB لكل ABI (نسخ ggml-cpu الأثقل) |
| 6 | **R8 + shrinkResources** + قواعد keep | `build.gradle.kts`، `proguard-rules.pro` | 2–5 MB |
| 7 | **CI: `--split-per-abi` + `--obfuscate` + `--split-debug-info` + `--analyze-size`** | `build-apk.yml` | تنزيل arm64 ≈ 72MB بدل 146MB؛ رموز كراش منفصلة |
| 8 | **Play bundle: نفس العلامات** | `build-play-bundle.yml` | أرشفة رموز + تقرير حجم لكل build |

**التحقق:** بيئة العمل بلا Flutter/Dart SDK — التحقق تم بـ:
- فحص YAML وصحة مسارات الخطوط
- فحص وجود الحروف العربية/اللاتينية بـ fontTools (101+ حرف عربي)
- فحص عدم بقاء أي مرجع `GoogleFonts` في `lib/` و`test/`
- مطابقة أوامر البناء مع توثيق Flutter الرسمي

**الخطوة الأولى على جهازك:**
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release --split-per-abi --analyze-size
# افتح التقرير في DevTools → App Size واحفظ الرقم baseline
```

---

## 8) خطة المراحل القادمة (بالأوامر)

### المرحلة 0 — قياس خط الأساس (جهاز فيه Flutter)
```bash
cd .
flutter pub get && flutter analyze && flutter test
flutter build apk --release --split-per-abi --analyze-size
# DevTools → App Size: احفظ arm64 MB و زمن البدء البارد
flutter run --profile   # موبايل ضعيف حقيقي + Performance (ميزانية 16ms)
```

### المرحلة 1 — إغلاق مكاسب الحجم المتبقية
1. مراجعة `--analyze-size` — هل `flutter_animate` و `pdf`/`printing` يستحقان حجمهم في الـ base؟
2. قرار **فصل Offline Coach** عن الـ base (Asset Delivery أو CDN) — يرجّع التنزيل لـ ~20–25MB.
3. أرشفة `build/symbols` + تقرير الحجم كـ baseline في الـ repo.
4. أرشفة `*-code-size-analysis_*.json` لكل release ومقارنة تلقائية.

### المرحلة 2 — نظافة أداء
1. ترتيب `main()` حسب مهارة `app-startup-and-bootstrap` (crash handlers + `settings` فقط قبل أول إطار + باقي الصناديق كسولة).
2. مراجعة `.select` في أعلى3 شاشات (هدف: ≥50% من `ref.watch`).
3. `RepaintBoundary` حول عدّاد الصلاة ومشهد السطح.
4. `Isolate.run` لبحث القرآن والرؤى.
5. تطبيق `StatefulTextField` على الـ sheets المتبقية.

### المرحلة 3 — هوم كراستي (مع دمج #25)
1. Hero صلاة قوسية + Streak Card + شبكة أسبوع موسّعة + Heatmap شهري.
2. فانوس الأعمال + "أنهِ يومك" → نجوم (نمط BetterMuslim).
3. وضع ليلي حسب مواقيت الصلاة (يوجد جزئيًا في #25).
4. مراجعة Onboarding — سؤال واحد لكل صفحة.

### المرحلة 4 — مواقيت دقيقة + ميزة رمضانية
1. إعدادات `adhan` (طريقة مصرية افتراضيًا، مذهب، تعديل دقائق).
2. Qada tracker للصيام + White Days + الاثنين/الخميس.
3. حزم المصحف/الصوتيات تُنزَّل عند الطلب (CDN — لا deferred components الآن).

### المرحلة 5 — Korrasti-Lite (OpenClaw pattern)
1. تجربة أسبوعية موصوفة في القسم 5.3.
2. Skills كـ Edge Functions: `streak_check`، `family_digest`، `verse_and_dua`.
3. قرار بياناتي بعد التفاعل.

### Shorebird (متوازٍ من أول Release)
```bash
# بعد أول release على المتجر:
shorebird release android
# إصلاح عاجل:
shorebird patch android --release-version=1.0.0+1
```

---

## 9) أسئلة مفتوحة قبل المرحلة التالية

1. **فصل Offline Coach عن الـ base؟** — لو أغلب المستخدمين مش هينزلوا موديل 2.5GB، فصله هيرجّع التنزيل لحدود الـ 20MB. هل نجربه كـ asset on-demand في المرحلة 1؟
2. **أي نسخة محلية تتبع main؟** — `local-coach` متأخرة 21 commit. هل نُغلقها بعد تأكيد إن كل الميزات اتحطت في main؟
3. **مستهدف الحجم النهائي:** 30MB أم 70MB (مع llama.cpp)؟ القرار بيوجّه كل ما سبق.
4. **Shorebird من أول Release؟** — التوصية نعم (5k patch installs مجانًا تكفي للبداية).
5. **هل ندمج PRs #25–#31 بالترتيب أم نعيد بناء الـ UI branch من جديد بعد قياس الحجم؟**
6. **Hive CE / Drift:** نؤجل حتى نرى حجم بيانات المزامنة الفعلية في Korrasti (قاعدة).

---

## 10) المصادر

**مهارات ومستودعات:**
- flutter/skills: https://github.com/flutter/skills
- zakariaf/Flutter-Skills (performance, startup, dependency-hygiene, design-system): https://github.com/zakariaf/Flutter-Skills
- llamadart skill + native build hooks: https://github.com/leehack/llamadart (`skills/llamadart-flutter-app`, `website/docs/platforms/native-build-hooks.md`)
- Awesome Flutter: https://github.com/Solido/awesome-flutter
- awesomefluttertips: https://github.com/erluxman/awesomefluttertips
- Flashlight (Android perf audit): https://github.com/bamlab/flashlight

**حجم وأداء Flutter:**
- Official size skill: https://github.com/flutter/skills/blob/main/skills/flutter-reducing-app-size/SKILL.md
- Deferred components + Play Core bug: https://docs.flutter.dev/perf/deferred-components · https://github.com/flutter/flutter/issues/195160
- Optimise Flutter 2026 (Impeller): https://foresightmobile.com/blog/how-to-optimise-your-flutter-app
- Split-per-ABI / tree-shake / fonts: https://devshakib.jumyn.com/blog/what-actually-shrinks-a-flutter-app
- google_fonts bundling: https://pub.dev/packages/google_fonts
- حدود Play: https://support.google.com/googleplay/android-developer/answer/9859372

**llamadart / llama.cpp الحجم:**
- CPU-only cuts 159→72 MB: https://github.com/MdRahmatUllah/DeutschPlan/pull/536 (issue #463)
- Dead llamadart 72→51 MB: https://github.com/MdRahmatUllah/DeutschPlan/issues/609
- Native hooks docs: https://github.com/leehack/llamadart/blob/main/website/docs/platforms/native-build-hooks.md

**Hermes:**
- https://github.com/meta/hermes · https://engineering.fb.com/2019/07/12/android/hermes/
- Flutter vs RN 2026 benchmarks: https://idealogic.io/blog/react-native-vs-flutter

**OpenClaw:**
- https://github.com/openclaw/openclaw · https://docs.openclaw.ai/tools/skills

**Shorebird (تحديث أسعار 14 ديسمبر 2026):**
- https://shorebird.dev/ · https://shorebird.dev/pricing/
- ممارسة فعلية: https://nerdzlab.com/shorebird-in-practice-what-you-can-update-in-a-flutter-app-without-the-store-and-what-you-cannot/

**تطبيقات وتصميم:**
- BetterMuslim: https://apps.apple.com/us/app/bettermuslim-prayer-tracker/id6751051661
- Muslim Habits: https://apps.apple.com/qa/app/muslim-habits-tracker/id6741549316
- Everyday Muslim: https://everydaymuslim.net/
- Muslim Minder (Pinterest): https://www.pinterest.com/pin/islamic-app-design--663788432611393598/
- Gapsy (Pinterest): https://in.pinterest.com/pin/blog--588353138820966265/
- Dribbble Muslim apps: https://dribbble.com/search/muslim-prayer-app

---

---

# الجزء الثاني — دورة بحث معمّقة (ثيمات موسمية · حسنات · أذان · ريبوهاتك)

## 11) ريبوهاتك الثلاثة — ماذا تضيف لكراستي

### 11.1 `tilawa` — تلاوة Quran offline (الأهم)

| | |
|---|---|
| الوصف | محرك تلاوة يعمل على الجهاز: يتبع القارئ كلمة بكلمة ويلقط أخطاء الحفظ (غلط / ناقص / زايد / تخطي) |
| الحجم | **25 MB** (lite) / **68 MB** (full) — ONNX models تُنزَّل عند الطلب |
| الدقة | 91.9% من تحذيرات `full` أخطاء حقيقية · التقط 81.4% منها (388 عيّنة) |
| المنصات | متصفح، Node، **React Native (تجريبي)** — Dart/Flutter ليس بعد |

**التطبيق على كراستي:**
1. **وضع "محسبة" / مراجعة حفظ** — المستخدم يقرأ صفحة، tilawa تقول أين أخطأ. ميزة تنافسية قوية (Tarteel مدفوعة).
2. **الحجم:** نفّذه كـ **on-demand model** زي Offline Coach بالظبط (نفس نمط `llamadart` hooks + CDN). الـ base install لا يزيد.
3. **التكامل الأخف:** أول خطوة = عرض "هل أخطأت؟" في شاشة قراءة موجودة — لا نبني محرّك من الصفر.
4. **تحذير:** `@tilawa/core/react-native` تجريبي ومحوّلات ONNX محتاجة build fixes — على Flutter نحتاج مسارًا مختلفًا (Dart FFI أو WebView bridge) أو نؤجل لنسخة الويب.

**القرار المقترح:** تجربة أسبوع على الويب أولاً (tilawa.dev شغّال) — لو التفاعل حقيقي نفكّر في مسار Flutter.

### 11.2 `Bakeeza-Voice-Assistant` — نمط المدرب الصوتي

- مساعد مصري بالصوت الحقيقي: Gemini Live + PCM full-duplex + barge-in.
- **مفاتيح API على السيرفر فقط** (token مؤقت) — نفس قاعدة Korrasti-Lite.
- أداة قراءة Gmail/Calendar بـ OAuth قراءة فقط.

**التطبيق:**
1. **صوت المرشد (Offline Coach):** صوت قصير محلي (TTS) للتحفيز — لا يحتاج نت. نمط Bakeeza للـ barge-in يبقى لاحقًا مع cloud coach.
2. **"قلّي عملت إيه":** إدخال صوتي يملأ صفحة اليوم — نفس فكرة PR #27 (voice notes) بس بسيرفر مؤقت بدل مفتاح دائم.

### 11.3 `Roamies` — زميل الشاشة

- كائن صغير على سطح المكتب يتذكر ما وعدت به وينبّهك.
- تحفظ تذكيرات "كل يوم الساعة 9" + تتذكر الوعود.
- **تطابق مباشر مع PR #30** (المرشد فوق التطبيقات) و #26 (التخطيط والأهداف).

**التطبيق:**
1. نمط **"تذكير بالوعد"**: لو المستخدم كتب "هقرا جزء اليوم" — المرشد يسأله مساءً هل قرأ (بنبرة لطيفة أولًا).
2. **Drawing on screen** (الحلقة على الزر) = نفس لغة المشهد المرسوم في #25.

---

## 12) الثيمات الموسمية — بحث + تنفيذ ✅

### 12.1 ما وجدناه (أعمق مرجع: `if12is/islamic-app` PR #24)

| الموسم | النافذة (هجري) | الهوية |
|---|---|---|
| رمضان | 1–20 (من مغرب 29/30 شعبان) | ليل نيلي + ذهب الفوانيس |
| العشر الأواخر | 21–30 (من مغرب 20) | نفس رمضان + توهّج أقوى، قمر يمتلئ |
| عيد الفطر | 1–3 شوال (من مغرب آخر يوم رمضان) | أخضر عيد + هلال |
| أول ذي الحجة | 1–9 (عرفة يوم 9) | ترابي ذهبي + علامة عرفة |
| عيد الأضحى + التشريق | 10–13 | ذهبي دافئ + علامات التشريق |

**قواعد إنتاج مثبتة:**
1. **اليوم يبدأ بالمغرب** مش منتصف الليل — ليلة 21 رمضان "متلبدة" من مغرب 20.
2. **الإعدادات:** تلقائي (افتراضي) / ثابت / إيقاف — الأولوية: إيقاف > زائر > ثابت > تلقائي.
3. **الزخارف مرسومة بالكود** (لا أصول صور) — هلال، فوانيس، نجوم، حدود هندسية.
4. **تباين مقاس:** كل نص ≥4.5:1 على خلفيته في النهاري والليلي.
5. **القمر يتبع الطور الحقيقي** وسماء البانر تتبع الساعة (فجر/يوم/مغرب/ليل).
6. `SeasonalResolver` يُختبر بتواريخ هجرية محاكاة — لا يعتمد على نت.

### 12.2 ما نفّذناه ✅

| الملف | الدور |
|---|---|
| `lib/logic/seasonal_resolver.dart` | `SeasonalEvent` + `SeasonalPhase` + `SeasonalResolver` (يوم يبدأ بالمغرب، تعديل رؤية الهلال ± أيام، تحية لكل موسم) |
| `lib/theme/seasonal_palettes.dart` | `SeasonalDress` (ورق/حبر/ذهب لكل موسم نهاري+ليلي) + `SeasonalDecor` ThemeExtension |
| `lib/providers/seasonal_provider.dart` | `seasonalProvider` + `seasonalModeProvider` (تلقائي/ثابت/إيقاف) معزول في Hive |
| `lib/widgets/ui/seasonal_ornament.dart` | رسام زخرفة: هلال+نجوم، فوانيس (تضيء مع التقدم)، حدود هندسية، علامة عرفة — **صفر أصول** |
| `lib/theme/app_themes.dart` | يمرّر `season:` ويطبّق لون الورق الموسمي + يضيف `SeasonalDecor` للـ extensions |
| `lib/main.dart` | يشاهد `seasonalProvider` ويبني الثيمين به |
| `lib/l10n/app_localizations.dart` | مفاتيح الموسم بالعربي والإنجليزي |
| `test/seasonal_resolver_test.dart` | اختبارات: نوافذ المواسم، الالتفاف على المغرب، تعديل الهلال، التحيات |

**الخطوة التالية للثيم:** شريط بانر في `HeroHeader` يستخدم `SeasonalOrnamentLayer` + عدّاد ليالي العشر (نجمة مضيئة لكل ليلة).

---

## 13) بدائل كلمة "حسنات" في الـ Gamification

### 13.1 الوضع الحالي

| الطبقة | الاسم |
|---|---|
| الداخلي (Hive/Sync) | `totalXP`, `addXP`, `XPAwards` |
| عرض اليوم | `DayScore.hasanat` → l10n `hasanat` / `goodDeeds` |
| العرض | "حسنات" (عربي) · "Hasanat" (إنجليزي) · المستوى · نقطة للمستوى التالي |

### 13.2 خريطة البدائل (بحث لغوي + تطبيقات فعلية)

| البديل | المعنى | من يستخدمه | الحكم |
|---|---|---|---|
| **حسنات** (الحالي) | جمع حسنة — الأجر الصالح | حسنات-app، أغلب تطبيقات الأذكار | ✅ **الافتراضي** — أشهر كلمة يفهمها الجمهور العربي فورًا |
| **أجر** (Ajr) | الأجر من الله — أوسع من "حسنة" | تطبيقات القرآن (حاسبة الحسنات: "الأجر") | ✅ بديل قوي للسياق القرآني — "أجرك كبير" |
| **ثواب** (Thawab) | المكافأة الروحية — شائعة في جنوب شرق آسيا والباكستان | تطبيقات باكستانية/إندونيسية | 🟡 جيد للتصدير، أقل شيوعًا في الخليج/مصر |
| **أعمال** (A'mal) | الأعمال الصالحة — جمع أوسع | تطبيقات "أعمال يومية" | ✅ محايد ومحترم — مناسب لو نريد تجنب أي خلاف فقهي |
| **نقاط** (Points) | محايد رياضي | تطبيقات الجيم | ⚠️ يفقد الهوية الإسلامية — يصلح كترجمة إنجليزية بديلة |
| **درجات** | مستويات/تقدير | تطبيقات التعليم | ❌ يخلط مع المستوى (Level) الموجود أصلًا |
| **نجوم** | للأطفال فقط | BetterMuslim، كراستي للأطفال | ✅ **موجود بالفعل** للـ child role |

### 13.3 التوصية

1. **الافتراضي يبقى "حسنات"** — به تُبنى العلامة (hasanat-app كامل مبني عليها).
2. **إضافة اختيار الاسم** من الإعدادات (مفاتيح `termHasanat/Ajr/Thawab/Amal/Points` أُضيفت في l10n ✅).
3. **الإنجليزية:** "Hasanat" للجمهور المسلم، "Good Deeds" كخيار أوسع.
4. **مصدر الإسناد:** كل حسنة تُعرض مع سببها (مثل حسنات-app: "الحسنة بعشر أمثالها — الترمذي") — يرفع الثقة ويمنع شعور "نقاط لعبة".
5. **تحذير فقهي لطيف** اختياري: "الأجر وحده عند الله — هذا العدّاد للتذكير لا للحساب" — نفس روح حسنات-app.

---

## 14) الأذان والتلاوة — أخف طريقة ممكنة

### 14.1 الأذان (Adhan)

| الخيار | الحجم | الموثوقية | الحكم |
|---|---|---|---|
| **قناة إشعار بصوت مضمّن** (أول 30 ثانية MP3 mono 64kbps) | **~150 KB** | عالية — يعمل والتطبيق مغلق | ✅ **الأفضل** |
| Chime مُولَّد برمجيًا (مثل MITHAN `make_chime.py`) | ~20 KB | عالية | ✅ بديل إن أردنا صفر ملفات |
| تشغيل adhan داخل التطبيق بـ just_audio | 0 إضافي لكن يحتاج التطبيق مفتوحًا أو foreground | متوسطة | 🟡 لمعاينة فقط |
| 15 صوت أذان (مثل MITHAN) | ~3–11 MB | عالية | ❌ للإصدار الأول |

**التنفيذ (تم الهيكل ✅):**
- `adhan_channel` بـ `Importance.max` في `NotificationService` — الصوت يعيش على القناة (Android 8+)، ولا يتغير بعد إنشائها.
- `playSound: false` مؤقتًا → نضيف `res/raw/adhan_short.mp3` ونقلبها `true`.
- **iOS:** ملف `.caf/.wav` ≤30 ثانية في Runner + `DarwinNotificationDetails(sound:)`.
- مرجع تطبيق فعلي: `flutter-knights/quran_app` قلّص الأذان من 10.9MB → **3.6MB** بتحويل mono/64kbps بدون فقد سمعي (القناة الجانبية 45dB تحت).

### 14.2 تلاوة القرآن (Quran recitation)

| الخيار | حجم التثبيت | يحتاج نت؟ | الحكم |
|---|---|---|---|
| **بث من mp3quran.net / cdn.islamic.network** + `just_audio` | **0** | نعم (أو كاش) | ✅ **الأخف للإصدار الأول** — 241 قارئًا مجانًا |
| تحميل السور عند الطلب + كاش | 0 أساسي | أول مرة فقط | ✅ المرحلة التالية |
| مصحف كامل + صوت مضمّن | 50–361MB | لا | ❌ لحد ما نفصل المحتوى الكبير |
| **tilawa** (ريبوهاتك) للحفظ | 25–68MB on-demand | مرة | 🟡 وضع محاسبة حفظ — قرار لاحق |

**الحزم الأخف للصوت:** `just_audio` + `audio_service` (نفس ما يستخدمه helalxp/quran_app و Marwan-Saif/Islami). لا نضيف `audioplayers` أيضًا — واحد يكفي.

**خطة تنفيذ مقترحة:**
1. إضافة `just_audio` + `audio_service` (~0 حجم تقريبًا بعد tree-shake).
2. شاشة "استماع" بقائمة قرّاء mp3quran (نفس نمطIslami PR #1: بحث عربي، mini player، تشغيل بالخلفية).
3. تنزيل عند الطلب لسور مختارة (خاصة في رمضان — "شهر القرآن").
4. معاينة أذان من الإعدادات (زر Play على القناة نفسها).

---

## 15) UX — ما نغيّره ونعمله (جولة ثالثة)

### 15.1 من مراجعة الكود + Pinterest/Dribbble

| # | التغيير | الأثر | الصعوبة |
|---|---|---|---|
| 1 | **بانر موسمي في HeroHeader** مع `SeasonalOrnamentLayer` | الموسم يشعر به من أول نظرة | سهل — الملفات جاهزة |
| 2 | **عدّاد ليالي العشر**: صف نجوم 1–10 تضيء كل ليلة | تفاعل يومي في العشر | سهل |
| 3 | **فانوس الأعمال** (نمط BetterMuslim): يضيء مع كل عمل، "أنهِ يومك" يحوّله نجومًا | حافز بصري قوي | متوسط |
| 4 | **Streak Card** أعلى الـ Dashboard ("7/30 يوم — 23%") | الـ streak موجود داخليًا لكنه مخفي في hero صغير | سهل |
| 5 | **Heatmap شهري** (Gapsy) في تبويب الأسبوع/الشهر | فهم فوري للالتزام | متوسط |
| 6 | **تطبيق StatefulTextField** على money/relatives/library sheets | إصلاح تسريب كنترولر + مسح كرсор | سهل |
| 7 | **`.select`** في أعلى 3 شاشات (119 watch مقابل 16 select) | أداء — عدّاد لا يعيد بناء الصفحة | متوسط |
| 8 | **تنبيه "هل صلّيت؟" من الإشعار** بزر نعم/ليس بعد (نمط Muslim Habits) | تسجيل بنقرة من الإشعار | متوسط |
| 9 | **صوت تشجيع قصير** عند إتمام الصلوات الخمس (نغمة مولّدة ~20KB) | مكافأة حسّية | سهل |
| 10 | **وضع الطفل:** نجمة + صندوق كنز موجودان — نضيف صوت "برافو" فقط لاحقًا | تكملة | مؤجل |

### 15.2 ما نرفضه

- ❌ استيراد Forui/shadcn كنظام كامل (قفل تصميمي + حجم).
- ❌ deferred components الآن (Play Core bug #195160).
- ❌ 15 صوت أذان في الإصدار الأول.
- ❌ حقن Hermes/محرك JS.
- ❌ OpenClaw جوه الـ APK.

---

## 16) ملخص ما نُفِّذ في الدورة الثانية ✅

| # | التغيير | ملفات |
|---|---|---|
| 1 | **نظام ثيمات موسمية كامل** (resolver + palettes + provider + ornament + theme wiring) | 5 ملفات جديدة + `app_themes.dart` + `main.dart` |
| 2 | **اختبارات الموسم** (نوافذ، مغرب، هلال، تحيات) | `test/seasonal_resolver_test.dart` |
| 3 | **مفاتيح l10n** للمواسم + بدائل "حسنات" | `app_localizations.dart` |
| 4 | **قناة أذان** جاهزة للصوت (`adhan_channel` + قنوات أخرى) | `notification_service.dart` |
| 5 | (من الدورة الأولى) خطوط مضمّنة، R8، split-per-abi، إزالة google_fonts | كما في القسم 7 |

**التحقق:** فحص توازن أقواس لـ 104 ملف Dart (3 ملفات قديمة فيها أقواس في strings — ليست من تعديلاتنا)، YAML صحيح، مسارات خطوط موجودة.

**الخطوة على جهازك:**
```bash
flutter pub get
flutter analyze
flutter test test/seasonal_resolver_test.dart
flutter test
# جرّب موسم رمضان: غيّر تاريخ الجهاز لـ فبراير 2027 أو pin الموسم من الإعدادات (قريبًا)
```

---

## 17) خطة المراحل المحدّثة

### المرحلة 1 — إغلاق الحجم (مستمرة)
1. `--analyze-size` → baseline → فصل Offline Coach عن base install.
2. قرار: هل tilawa/الأذان يدخلان base أم on-demand فقط؟ (**on-demand موصى به**)

### المرحلة 2 — أداء (مستمرة)
1. ترتيب `main()` + `.select` + `Isolate.run`.
2. StatefulTextField على sheets المتبقية.

### المرحلة 3 — هوم كراستي + الموسم (الآن جاهز جزئيًا)
1. ربط `SeasonalOrnamentLayer` بـ HeroHeader + عدّاد ليالي العشر.
2. دمج PR #25 (الدفتر) فوق نظام الموسم — الموسم يعيش في `ThemeExtension` فلا يكسره.
3. Streak Card + فانوس الأعمال.

### المرحلة 4 — صوت (الأذان + التلاوة)
1. `just_audio` + شاشة استماع mp3quran.
2. `adhan_short.mp3` (~150KB) + `playSound: true`.
3. معاينة من الإعدادات.

### المرحلة 5 — tilawa + Korrasti-Lite
1. تجربة tilawa.dev أسبوعًا (محاسبة حفظ).
2. تجربة OpenClaw أسبوعًا.
3. Skills كـ Edge Functions.

---

## 18) مصادر إضافية (الدورة الثانية)

**ثيمات موسمية:**
- if12is/islamic-app PR #24 (SeasonalResolver + design_seasons): https://github.com/if12is/islamic-app/pull/24
- wolof_quran Ramadan theme (remote config + moon phase): https://github.com/saliouseck2009/wolof_quran/pull/29
- babymo-app auto Ramadan/Eid: https://github.com/roisa/babymo-app/pull/351
- ramadan-overlay (HTML، للفكرة فقط): https://github.com/3mr-5aled/ramadan-overlay
- ramadan.design (نظام تصميم رمضان): https://ramadan.design

**أذان وتلاوة (تطبيقات Flutter فعلية):**
- Marwan-Saif/Islami (قنوات أذان منفصلة + 30 ثانية iOS): https://github.com/Marwan-Saif/Islami/pull/1
- flutter-knights/quran_app (تقليص أذان 10.9→3.6MB): https://github.com/flutter-knights/quran_app/pull/24
- MITHAN (15 أذان + سكربت جلب): https://github.com/bouslashabab-ui/mithan
- islamic_habits (8 أصوات + "تكميل فقط"): https://github.com/Malborne2/islamic_habits
- helalxp/quran_app (just_audio + 30 قارئ): https://github.com/helalxp/quran_app

**حسنات وgamification:**
- hasanat-app (61 ذكرًا + إسناد مصادر): https://github.com/AhmedYoussefRezq/hasanat-app
- حاسبة الحسنات (كل حرف ×10): https://hasanattracker.com/
- Thawab/Hasanat/Ajr — Wikipedia: https://en.wikipedia.org/wiki/Thawab
- بحث أكاديمي: culturally responsive Islamic gamification (Targhib wa Tarhib)

**ريبوهاتك:**
- tilawa: https://github.com/marwanabdulhady-gif/tilawa
- Bakeeza: https://github.com/marwanabdulhady-gif/Bakeeza-Voice-Assistant
- Roamies: https://github.com/marwanabdulhady-gif/Roamies

---

*الدورة الثانية اكتملت: بحث في الريبوهات الثلاثة، تنفيذ نظام المواسم، خريطة بدائل الحسنات، خطة الأذان/التلاوة الأخف، و10 تحسينات UX مرتّبة بالأولوية.*
