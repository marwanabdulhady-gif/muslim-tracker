# نظام التصميم — Design System

**المزاج المطلوب:** هادئ · دافئ · عضوي. **ممنوع:** تدرّجات زايدة، زجاجية (glassmorphism)، ازدحام بصري.
**الفلسفة المُنفَّذة:** كراسة — ورق مسطّر، هامش أحمر، ملاحظات ملصوقة بخط اليد.

---

## 1. الرموز (Tokens) — `lib/theme/app_tokens.dart`

### المسافات — `AppSpace`
`xs=4` · `sm=8` · `md=12` · `lg=16` · `xl=20` · `xxl=24` · `page=16` · **`marginRule=34`** · **`gutter=46`** · **`gutterTight=42`** · **`gutterEnd=26`**

> **قاعدة الهامش:** المحتوى **المكتوب** يبدأ بعد الهامش الأحمر عند x=34 → `gutter=46` أو `gutterTight=42`.
> **الاستثناء المقصود:** `JournalNote` الملصوق **بيتخطى الهامش** عن قصد — ده شكل الملاحظة الملصوقة على الكراسة.

### الحركة — `AppMotion`
`fast=180ms` · `medium=320ms` · `slow=650ms` · `ring=900ms` · `stagger=70ms` · `emphasized` · `bounce`

```dart
static bool reduced(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

static Duration perhaps(BuildContext context, Duration d) =>
    reduced(context) ? Duration.zero : d;
```

> **قاعدة الحركة الواحدة:** أي حركة **بتتكرّر** لازم تعدّي من `AppMotion.reduced(context)`.
> ده تطبيق WCAG 2.2.2 (Pause, Stop, Hide). **محروس باختبار.**

### أنصاف الأقطر — `AppRadius`
`detail=4` · `xs=8` · `sm=10` · `md=14` · `lg=20` · `pill=24` · `xl=28`

> القيم دي **مقروءة من الاستعمال الفعلي** (مسح ٦٥ نصف قطر خام في ٢٥ ملف)، مش متخيَّلة.

### ألوان الفئات — `CategoryColors`
صلاة `#0E7A62` · قرآن `#0F766E` · أذكار الصباح `#E59A12` · أذكار المساء `#5B5FD6` · علم `#2563EB` ·
لياقة `#16A34A` · حجاب `#D9467A` · ماء `#0EA5E9` · أسرة `#7C3AED` · مهام `#0D9488` · بيت `#E0558A` ·
تدلّع `#B85C9E` / حبره `#8A3C74` / ليلي `#E9A6CD` · ذهب `#C9A227` · جمعة `#0E7A62` / حبرها `#0B5D4A` / ليلي `#7FD8BC` · مال `#B7791F`

---

## 2. لوحة الألوان — `AppPalette` (`ThemeExtension`)

`paper` · `ruled` · `margin` · `ink` · `muted` · `pen` · `highlighter` · `card` · `cardAlt` · `border` ·
`kraft` · `accent` · `success` · `shadow` · `tapes` · `heroGradient` · `isKid`

**٥ لوحات** في `app_themes.dart`: `_maleLight` · `_maleDark` · `_femaleLight` · `_femaleDark` · `_kid`
**Material 3 مُفعَّل**، `ColorScheme.fromSeed(seedColor: p.pen, primary: p.pen)` — فدوّار التحميل العادي
لونه `p.pen`، **مش أزرق Material**.

---

## 3. قاعدة الحبر — أهم قاعدة في النظام

### `NoteInk` — `lib/widgets/journal/decor.dart`

```dart
static const Color onPaper          = Color(0xFF3B3320);
static const Color mutedOnPaper     = Color(0xFF6B5A2E);
static const Color onDarkPaper      = Color(0xFFEFE3D2);
static const Color mutedOnDarkPaper = Color(0xFFB9AC98);
static bool isDarkPaper(Color paper) => luminance(paper) > 0.35;
static Color forPaper(Color paper)  => isDarkPaper(paper) ? onDarkPaper      : onPaper;
static Color mutedForPaper(Color p) => isDarkPaper(p)     ? mutedOnDarkPaper : mutedOnPaper;
```

> **القاعدة: حبر الورقة ملك الورقة.** بيتختار من **إضاءة الورقة نفسها**، مش من `context.isDark`.
> السبب: ملاحظة بخلفية فاتحة على صفحة ليلية محتاجة حبر غامق — مش فاتح. استخدام `context.isDark` هنا كان **غلط** وهو سبب ٣ مشاكل تباين حقيقية.

### `AppInk` — `lib/theme/app_palette.dart`

```dart
static const Color dark  = Color(0xFF1A1A1A);
static const Color light = Color(0xFFFFFFFF);
static Color on(Color surface) => luminance(surface) > 0.32 ? dark : light;
static double contrastRatio(Color a, Color b) { /* WCAG 2.x */ }
```

**العتبتان مختلفتان عن قصد:** `0.35` للورق (سطح كبير ثابت)، `0.32` للسطوح المحسوبة (ألسنة، أشرطة).
`0.32` اتجرّبت على **١٥ سطح لسان** وطلّعت **صفر فشل AA**، أسوأها ٥٫٥١:١.

---

## 4. الأيقونات — نظام واحد

**القاعدة:** الأيقونات **مرسومة بالإيد** بخط مهزوز وأطراف مدوّرة (`Doodle` في `doodle_icons.dart`).

> **الرجوع الصامت لأيقونة Material عيب، مش سلوك مقبول.**
> قبل الإصلاح: ٢٦ أيقونة مطلوبة، ٢٢ مرسومة، **٤ Material حادة جنبها على نفس الشاشة** — واتنين منهم كانوا **نفس الأيقونة** مطلوبة باسم Material مختلف (`close` مقابل `close_rounded`، `delete_outline` مقابل `delete_outline_rounded`).

**الوضع بعد الإصلاح:** ~٤٤ رسمة في `_glyphs` · **٠ `Icon(Icons.…)` خام في `lib/`** · **٣٠/٣٠ استدعاء `Doodle` بيوصل لرسمة بالقلم**.
`EmojiGlyph` (٢٢ موضع) نظام منفصل مقصود للمشاعر والرموز التعبيرية.
`_mirrored = {send_rounded, undo_rounded, redo_rounded}` — الأيقونات اللي بتنعكس في RTL.

---

## 5. المكوّنات المشتركة

| المكوّن | الملف | القاعدة |
|---|---|---|
| `PageHeading` | `journal/decor.dart` | عنوان + `Squiggle(width: 120)` + عنوان فرعي اختياري + `bottomGap` + `centered`. **عرض الزخرفة ١٢٠ دائمًا** |
| `Squiggle` | `journal/sketch.dart` | زخرفة خط يد، `width=80, height=8, seed=2` |
| `StickyNote` | `journal/decor.dart` | ملاحظة ملصوقة — **بتغسل الورق الفاتح فقط** (`NoteInk.surfaceOf`) |
| `JournalNote` | `journal/decor.dart` | **بيتخطى الهامش الأحمر عن قصد** |
| `PaperBackground` | `journal/paper.dart` | `kind` + `margin=true` + `spacing=28`؛ الهامش الأحمر عند x=34، **واعٍ بـ RTL** |
| `ButtonSpinner` | `ui/motion.dart` | `color?, size=20, strokeWidth=2`. **اللون من الثيم، مش أزرق** |
| `InkButton` | `journal/cover.dart` | زر الحبر — حد مرسوم + تعبئة `p.ink` + نص `p.paper` |
| `Doodle` / `EmojiGlyph` | `journal/doodle_icons.dart` | نظاما الأيقونات |
| `GardenPlot` | `ui/garden_plot.dart` | ٧×N — «اليوم الفاضي قطعة فاضية مش شجرة ماتت» |
| `SectionCard` | `ui/cards.dart` | بطاقة قسم بفهرس |

---

## 6. الطباعة

**٦ خطوط OFL مدمجة** (بلا شبكة): Caveat · Kalam · Marhey · Patrick Hand · Aref Ruqaa (وزنان).
السبب المسجّل في `pubspec.yaml`: **أول رسم بلا اتصال**، بدل تحميل `google_fonts`.

`composeTextScaler(context, appScale)` — بيحترم **حجم خط النظام** + خيار «أكبر» جوّه التطبيق.
`context.text.*` مُستخدم **٤٧٥ مرة** مقابل `fontSize:` خام **٥٩** — نسبة كويسة، والـ ٥٩ هم المتبقّي في الـ backlog.

---

## 7. ما هو ممنوع صراحةً

| ممنوع | السبب |
|---|---|
| تدرّجات زايدة | الطلب الصريح: هادئ ودافئ وعضوي |
| Glassmorphism | نفس السبب + تباين غير مضمون |
| حركة بتتكرّر للأبد | WCAG 2.2.2 + إزعاج |
| أيقونة Material خام | نظام واحد |
| `context.isDark` لاختيار حبر ورقة | غلط مُثبَت — الحبر ملك الورقة |
| نصف قطر مكتوب بالإيد | `AppRadius` |
| `EdgeInsets.only(left:/right:)` | RTL — استخدم `EdgeInsetsDirectional` |
| لون خام بدل `NoteInk`/`AppInk` | ٤١ لون خام اتشالوا بالفعل |

---

## 8. الانحرافات المقيسة المتبقّية (Phase 16/17 backlog)

| البند | القياس | الأولوية |
|---|---|---|
| مدد حركة مكتوبة بالإيد | ~٥٠ فوق ~٢٠ قيمة (١٦٠…١٨٠٠)؛ `AppMotion` ٩٧ استخدام | ٢ |
| منحنى مشترك | لا يوجد — `easeOutBack` ٢٢، `elasticOut` ١١، `easeOutCubic` ٩ | ٣ |
| `EdgeInsets.*(` خام | ~٢٦٨ مقابل `AppSpace` ~٥٦ | ٤ |
| `fontSize:` خام | ٥٩ | ٥ |
| أحجام أيقونات بلا رمز | ١٥/١٦/١٨/٢٢/٤٤ | ٦ |

**قاعدة الإصلاح:** أي مسح شامل لازم (أ) يستثني الملف المُعرِّف نفسه، (ب) يتفحص `static const X y = X.y;`،
(ج) يقرأ كل موضع `??`-fallback بالإيد. التلاتة دول وقعوا فعلًا — مسجّلين في `hill-climbing-log.md`.
