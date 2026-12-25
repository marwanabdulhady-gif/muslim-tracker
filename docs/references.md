# المراجع — References

> **قاعدة هذه الوثيقة:** كل مرجع هنا **اتفتح فعلًا** في هذه الجلسة، ومكتوب جنبه **اللي اتاخد منه**.
> **المراجع التي لم يمكن الوصول إليها مكتوبة في قسم منفصل، ولم يُبنَ عليها أي قرار.**

---

## 1. مصادر فُتحت فعلًا

### بيانات ومجموعات

| المرجع | اللي اتاخد منه |
|---|---|
| [`alconost/arabic-speech-5dialects-9emotions-demo`](https://huggingface.co/datasets/alconost/arabic-speech-5dialects-9emotions-demo) — HuggingFace | **الترخيص CC BY-NC 4.0** · ١٠٠ تسجيل / ~٧ دقائق / ٤٠٫١ ميجا · **الكاملة ٧٠٫١ ساعة / ٦٥٬٦٣١ تسجيل / ~٢٤ جيجا** · **٥ لهجات: أردني، مصري، حجازي، مغربي، نجدي** · **٩ مشاعر** · ٢٠ متحدّثًا في العيّنة و٦١ في الكاملة · WAV 48 kHz mono 16-bit، −٢٣ LUFS ±٢ · **اتفاق المشاعر ٨٠٪** · **حظر الأفاتار والديب فيك** · **تجربة TTS الخاصة بهم: ~٦٠٪ وضوح فقط** ⇒ **مرفوضة لكرّاستي، بستة أسباب** |
| [«Alconost Releases Arabic Emotional Speech Dataset» — MultiLingual، ٢٣ نوفمبر ٢٠٢٦](https://multilingual.com/alconost-releases-arabic-emotional-speech-dataset/) | تأكيد مستقل للأرقام · **٦٣٬٧٩٩ تسجيل اجتازوا QA من ٦٥٬٦٣١ (١٬٨٣٢ = ٢٫٨٪ معلَّمة كغير صالحة ومُبقاة عمدًا)** · **٧٬٥٠٥ جملة عربية فريدة** · مجالات: رعاية صحية، خدمة عملاء، مال |
| [«New Arabic emotional speech dataset» — Middle East AI News، ٣ ديسمبر ٢٠٢٦](https://www.middleeastainews.com/p/new-arabic-emotional-speech-dataset) | تأكيد · **متوسط طول التسجيل ٣٫٨ ثانية** · **٧٬٢٣٧–٧٬٣٣٦ تسجيلًا لكل نمط (متوازن خلال ١٪)** · **٦١ متحدّثًا: ٣٥ أنثى/٢٦ ذكر** · **٩١٪ من المجموعات المتوازية يقرأها متحدّث واحد في التسعة** · تفاصيل تجربة الـ TTS (١٣٫٧٢م مُعامِل، ٤٠٫٤ ساعة، ١٦ ساعة GPU على L40S) |
| [`datahiveai/arabic-multidialect-emotional-speech-demo`](https://huggingface.co/datasets/datahiveai/arabic-multidialect-emotional-speech-demo) | بديل مفحوص — **CC-BY-NC-4.0 أيضًا**، حجازي فقط، غاضب/سعيد فقط، ٤٩٦ تسجيلًا ⇒ **مرفوض لنفس السبب** |

### حزم ومكتبات

| المرجع | اللي اتاخد منه |
|---|---|
| [`llamadart` على pub.dev](https://pub.dev/packages/llamadart) | **الترخيص MIT** · **ناشر موثَّق `leehack.com`** · «Prompts stay on the device: **there is no inference server and no API key**, and native targets need no network once the model is downloaded» · متطلبات Dart ≥3.10.7 / Flutter ≥3.38.0 في النسخ الحديثة ⇒ **التثبيت بالضبط `0.26.2` ضروري** |
| [`iamriajul/adhan-dart`](https://github.com/iamriajul/adhan-dart) — **الشجرة والملفات عبر GitHub API** | **قراءة مباشرة للمصدر:** `high_latitude_rule.dart` (`middle_of_the_night`, `seventh_of_the_night`, `twilight_angle`) · `madhab.dart` (`shafi`, `hanafi`؛ shafi = ظل واحد، hanafi = ظلّان) · `calculation_parameters.dart` (**الافتراضي `highLatitudeRule = middle_of_the_night`** ودالة `nightPortions()`) · `prayer_times.dart` (**الحدّ الآمن يُطبَّق دائمًا، مش مشروطًا بخط العرض**) ⇒ **صحّحت ادّعاءً كنت هكتبه غلط** |
| [`adhan_dart` على pub.dev](https://pub.dev/packages/adhan_dart) | `HighLatitudeRule.recommended(coordinates)` — **فوق ٤٨° ⇒ سُبع الليل، غير كده ⇒ منتصف الليل** · `Madhab.shafi` أبكر، `Madhab.hanafi` متأخر |
| [`halsab/adhan-dart`](https://github.com/halsab/adhan-dart) و[`abdulwahed-s/prayer_time_plus`](https://github.com/abdulwahed-s/prayer_time_plus) | **مسح بدائل** — «These conventions are not a determination of the religiously correct rule for every location. **The caller selects suitable parameters**» ⇒ **أيوه، القرار قرار المتصلّي** |
| [`flutter_llama` — pub.dev docs](https://pub.dev/documentation/flutter_llama/latest/) | **ترخيصه «NativeMindNONC License» — غير تجاري** ⇒ **مرفوض** |

### مستودعات المستخدم

| المرجع | اللي اتاخد منه |
|---|---|
| [`marwanabdulhady-gif/tilawa`](https://github.com/marwanabdulhady-gif/tilawa) — README + شجرة | **MIT** · «Offline, streaming Quran recitation engine… **entirely on-device**» · `@tilawa/core` **TypeScript بلا اعتماديات تشغيل** + ONNX Runtime · **النماذج: ٦٨ ميجا `full` / ٢٥ ميجا `lite`** · **٩١٫٩٪ من تحذيرات `full` أخطاء حقيقية، واكتشف ٨١٫٤٪ منها** على ٣٨٨ مقطعًا محجوزًا · «no tajweed or pronunciation grading yet, and **fast hadr or kids' voices aren't supported**» · «React Native (soon)» ⇒ **مفيش ربط Flutter ⇒ مرفوض الآن** |
| [`marwanabdulhady-gif/Roamies`](https://github.com/marwanabdulhady-gif/Roamies) | **AGPL-3.0** · «Desktop creatures with an AI sidekick that lives on your screen. Talk to it, **it remembers what you said you'd do, reminds you** and points at things. Your choice of AI.» ⇒ **نمط «الرفيق الاستباقي» موجود عند المستخدم بالفعل** — **لكن AGPL لا يُدمَج في تطبيق مغلق** |
| [`marwanabdulhady-gif/Bakeeza-Voice-Assistant`](https://github.com/marwanabdulhady-gif/Bakeeza-Voice-Assistant) | **بلا وصف ولا لغة ولا ترخيص، ١٠٠ كيلوبايت** ⇒ **لم يُفحص محتواه؛ لا يُبنى عليه شيء** |

### تصميم

| المرجع | اللي اتاخد منه |
|---|---|
| [«Date Picker UI Design» — Mobbin](https://mobbin.com/glossary/date-picker) | «درسنا **أكتر من ١٠٠٠ مكوّن** date picker من تطبيقات حقيقية» · التقويمات الأكثر شيوعًا لأن الناس تعرفها · **عجلة التاريخ هي النمط المحمول الأصلي** · «Rows of calendar dates may be used to organise content (**e.g in journalling**)… **As they do not serve as a form input, we do not consider them as date pickers**» ⇒ **يؤكّد إن `week_strip.dart` عندنا صحيح** |
| [GitHub topic `hijri-calendar`](https://github.com/topics/hijri-calendar?o=desc&s=updated) | مسح تطبيقات إسلامية مفتوحة المصدر — نمط متكرر: عدّ تنازلي + تاريخ هجري + ٦ صلوات + M3. **ومثال «Barakah»: «prayer times, Hijri calendar, Qibla and widgets, all offline with **no account and no network permission**»** ⇒ **يؤكّد اتجاه `fef3f64`** |
| [PR #7 — `rejwanprofessional-web/Digital-Muslim`](https://github.com/rejwanprofessional-web/Digital-Muslim/pull/7) | نظام رموز دلالي مشتق من ٥ ثيمات · مكوّنات قابلة لإعادة الاستخدام · «Verified Daily Hadith… **honest error fallback (zero fabricated Hadith)**» · **«Local moon-sighting day adjustment (-2 to +2)»** ⇒ **مصدر مباشر لتوصية الإزاحة الهجرية في `seasonal-themes.md`** |
| [`rejwanprofessional-web/Digital-Muslim`](https://github.com/rejwanprofessional-web/Digital-Muslim) | «semantic theme tokens derived from all 5 existing themes… DmCard, DmIconBadge, DmStatusPill» |

### المشروع نفسه (مصادر أولية)

| المرجع | اللي اتاخد منه |
|---|---|
| `git log 54baa4a..HEAD` — **٣٣ commit وقت الفحص** | تاريخ الفرع كاملًا |
| `gh pr diff 33 --patch` — **قُرئ كاملًا** | ١٦ ملفًا؛ **تلاوة القرآن موجودة بالفعل ⇒ لا تُعاد** |
| `gh pr view 21` و`gh pr view 24` | **تاريخ النسختين**: `com.marwanabdulhady.korrasti.local`، «The two apps stay separate and install side by side»، «Brings the offline coach and its model downloads from local-coach into the main app» |
| `pubspec.yaml` · `pubspec.lock` · `AndroidManifest.xml` · `.github/workflows/*.yml` · **١٢٨ ملف Dart** · **٢٦ ملف اختبار** | كل رقم في `benchmarks.md` |

---

## 2. مصادر **لم يمكن الوصول إليها** — ولم يُبنَ عليها شيء

| الموقع | السبب |
|---|---|
| **Pinterest · Dribbble · Behance · Figma Community · Page Flows** | **الوصول الشبكي محصور في github.com / pypi.org / npmjs.org** |
| **`pub.dev` مباشرة عبر `curl`** | **رجع استجابة فارغة** — استُخدمت أداة البحث بدلًا منها |
| **سجلات GitHub Actions** | **رجعت `EOF` عند كل محاولة** — فحجم APK الدقيق **لم يُقرأ** |
| **قياسات أداء على جهاز** | **لا يوجد Flutter/Dart في البيئة** |
| **مشروع Supabase (RLS)** | **خارج المستودع — لم يُفحص** |

---

## 3. مراجع من جلسات سابقة (مسجَّلة في تعليقات الكود)

| المرجع | الاستخدام |
|---|---|
| **Lally et al. 2010** — ~٦٦ يومًا حتى الأتمتة | `gamification_stats.dart` — «Never miss twice» |
| **Breines & Chen 2012** — الرحمة بالذات بعد الزلّة | `gamification_stats.dart` |
| **overjustification، d ≈ −0.40** | قرار إبقاء المكافآت غير بارزة |
| **البقرة ٢٦١** · **الأدب المفرد (فسيلة)** · **البخاري ٥٦٤٣** · **صحيح الجامع ٥٨٤٤** · **البقرة ١٩٥** | `deed_metaphor.dart` — بمصادرها داخل الكود |

---

## 4. قاعدة

> **كل رقم وكل ادّعاء في `docs/*.md` مصدره واحد من الثلاثة:**
> **(أ)** أمر اتنفّذ على الشجرة · **(ب)** صفحة اتفتحت فعلًا · **(ج)** مكتوب صراحةً إنه **غير متحقق منه**.
> **مفيش رابع.**
