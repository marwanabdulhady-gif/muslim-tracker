# معمارية قاعدة البيانات — Database Architecture (Phase 14)

**التخزين:** Hive (محلي، ملفات، بلا خادم) · **البعيد:** Supabase (اختياري تمامًا بعد `fef3f64`)
**المبدأ الحاكم من الـ prompt:** «Prioritize: Offline-first functionality, Local data ownership,
Minimal data collection, Clear deletion and export behavior, **Migration safety**»

---

## 1. مخطط الكيانات — ER Diagram

```
                         ┌──────────────────────────────┐
                         │   Hive box: settings         │  (untyped, key → value)
                         │──────────────────────────────│
                         │ locale              : String  │
                         │ themeMode           : String  │
                         │ rewardTerm          : String  │
                         │ guestMode           : bool    │  ← جديد (fef3f64)
                         │ onboarded           : bool    │
                         │ userRole            : enum    │
                         │ habits              : List    │
                         │ city                : City    │
                         │ reminders / khatma / woop / cycle / textScale … │
                         └───────────────┬──────────────┘
                                         │ 1
                                         │ يضبط
                                         │ ∞
┌────────────────────────────────────────▼───────────────────────────────────────┐
│                    Hive box: daily_entries   (Box<DailyEntry>)                 │
│────────────────────────────────────────────────────────────────────────────────│
│ PK  id            : String   "YYYY-MM-DD"                                       │
│     quranRead     : bool                                                        │
│     quranPages    : int                                                         │
│     prayerStatus  : Map<String,bool>                                            │
│     azkar         : bool                                                        │
│     knowledgeTask / knowledgeCompleted                                          │
│     waterIntake / fitnessDuration / silatRahim …                                │
│                                                                                 │
│     ┌──────────────────────────────┐                                            │
│     │ PrayerDetails  (typeId 1)    │  1..6 لكل يوم                              │
│     │  sunnahBefore : bool         │  ← FAJR · DHUHR · ASR · MAGHRIB · ISHA   │
│     │  fard         : bool         │     (+ sunrise)                            │
│     │  sunnahAfter  : bool         │                                            │
│     │  onTime       : bool         │                                            │
│     └──────────────────────────────┘                                            │
└───────────────┬─────────────────────────────────────────────────────────────────┘
                │ 1 يوم ≈ 0..1
                ▼
┌───────────────────────────────────────────┐   ┌──────────────────────────────────┐
│ Hive box: gamification_stats              │   │ Hive box: user_docs  (untyped)   │
│ (Box<GamificationStats>, typeId 3)        │   │──────────────────────────────────│
│───────────────────────────────────────────│   │ مفتاح لكل مستند:               │
│ totalXP        : int   ← الحقل ثابت عمدًا │   │  heart · library · fitness ·     │
│ currentStreak  : int   ← «never miss twice»│  │  relatives · expenses · family ·  │
│ longestStreak  : int                       │   │  aiDoc · periods …               │
│ badges         : List<String>              │   └───────────────┬──────────────────┘
│ lastActiveDate : DateTime?                 │                   │
└───────────────────────────────────────────┘                   │
                                                                │
        ╔═══════════════════════════════════════════════════════▼═══════════════╗
        ║                  اختياري تمامًا — Supabase (بعيد)                     ║
        ║  auth.users ──1:1──> user_docs(user_id, key, value)                   ║
        ║  auth.users ──1:∞──> daily_entries / gamification_stats (نسخة احتياطية)║
        ║  family(user_id) ──∞──>成员 · members · cheers                        ║
        ║  ★ كل صف مفتاحه user_id، وكل قراءة محروسة بـ if (uid == null) return  ║
        ║  ★ من غير جلسة: مفيش أي نداء شبكة خالص                                ║
        ╚═══════════════════════════════════════════════════════════════════════╝
```

### العلاقات

| العلاقة | النوع | ملاحظة |
|---|---|---|
| `settings` → `daily_entries` | ١ إلى ∞ | الإعدادات بتشكّل اليوم، اليوم ما بيقرأش الإعدادات وقت القراءة |
| `DailyEntry` → `PrayerDetails` | ١ إلى ٦ | **مضمَّنة** جوّه نفس السجل (`typeId 1` جوّه `typeId 2`) — **بلا مفتاح خارجي** |
| `daily_entries` → `gamification_stats` | ١ إلى ١ | اليوم بيزوّد الإحصاء؛ الإحصاء **مشتقّ وقابل لإعادة البناء** |
| `settings` → `user_docs` | ١ إلى ∞ | مستند واحد لكل مجال |
| كل ما سبق → Supabase | ٠ أو ١ | **البعيد اختياري بالكامل** |

---

## 2. سلامة الـ Migrations — أخطر بند

### قواعد Hive المُطبَّقة هنا

| القاعدة | الحالة | الدليل |
|---|---|---|
| **typeIds فريدة وثابتة** | ✅ | `UserRole=0` · `PrayerDetails=1` · `DailyEntry=2` · `GamificationStats=3` — مسجَّلة في `main.dart` |
| **لا يُعاد استخدام typeId أبدًا** | ✅ | الأربعة مسجَّلة بـ `if (!Hive.isAdapterRegistered(n))` |
| **إضافة حقل جديد = كسر توافق؟** | ❌ **لأ — Hive بيتعامل** | الحقل الناقص بياخد قيمة افتراضية؛ **بشرط عدم تغيير ترتيب/نوع الحقول الموجودة** |
| **حقل التسمية تجميلي لا تخزيني** | ✅ **قرار ممتاز** | `rewardTermProvider`: «الحقل الداخلي فاضل `totalXP` فمفيش migration ولا تغيير في صيغة النسخة الاحتياطية» |
| **قيمة enum غير معروفة لا تكسر الإقلاع** | ✅ **مُصلَح في `fd1337f`** | `firstWhere(orElse: () => RewardTerm.hasanat)` — **قبلها كانت `orElse` موجودة أصلًا** |

### ⚠️ الخطر الحقيقي غير المُعالَج

**مفيش أي اختبار migration في `test/`.**

يعني: مفيش حاجة بتمنع إن حد يضيف حقل لـ `DailyEntry` بترتيب غلط، أو يغيّر `typeId`، أو يشيل حقل —
**وده هيبوّظ بيانات مستخدمة حقيقية بعد التحديث، بصمت.**

**التوصية (مسجَّلة في `roadmap.md` كأولوية ٢):**
اختبار ذهبي (golden migration test) يثبّت **بايتات** `DailyEntry` و`GamificationStats` بصيغة v1
ويتأكد إنها لسه بتتقري بعد أي تعديل. **ده أهم اختبار ناقص في المشروع كله.**

---

## 3. الخصوصية وجمع البيانات

| البيانات | المكان | بتتبعت لفين |
|---|---|---|
| الصلوات · القرآن · الأذكار · الماء · اللياقة | Hive على الجهاز | **لا شيء** |
| الحيض / الرخصة | Hive على الجهاز | **لا شيء — ولا تُحسب خسارة** |
| المزاج · اليوميات · القلب | `user_docs` | **لا شيء** |
| الموقع (المدينة) | `settings` | **لا شيء** — والحساب **محلي** بمكتبة `adhan` |
| ملف المدرّب (GGUF) | مجلّد **no-backup** | **لا شيء** — استدلال على الجهاز |
| نسخة احتياطية | Supabase | **فقط لو عملت حساب بنفسها** |
| رسائل SMS البنكية | قراءة على الجهاز | **مفيش صلاحية SMS** — مشاركة يدوية (PR #30/#31) |

**بعد `fef3f64`: من غير حساب، التطبيق لا يُجري أي اتصال شبكي إطلاقًا** عدا تنزيل نموذج المدرّب
لو طلبته صراحةً.

---

## 4. الحذف والتصدير

| العملية | الحالة | الملف |
|---|---|---|
| حذف الحساب | ✅ موجود | `services/account_deletion.dart` + `widgets/delete_account_sheet.dart` |
| مسح بيانات الجهاز | ✅ موجود | `wipePhoneData(uid)` — بيمسح مفاتيح Hive **عدا** `locale` و`themeMode` |
| سياسة خصوصية منشورة | ✅ | `docs/privacy.html` |
| **تصدير البيانات** | 🟡 **جزئي** | PDF لليوميات موجود (`journal_pdf.dart`, `print_pages.dart`)؛ **تصدير JSON كامل غير موجود** |

**مقترح مسجَّل:** «نزّلي نسخة من كل بياناتي» كملف JSON — تحت بند «Clear deletion and export behavior».

---

## 5. قرار معماري مُسجَّل: ليه Hive مش SQLite/Drift

| | Hive (الحالي) | SQLite/Drift |
|---|---|---|
| حجم الإضافة | **صغير** (موجود أصلًا) | +~٢ ميجا |
| استعلامات مركّبة | ضعيفة — ومش مطلوبة | قوية |
| **شرط الـ prompt** | «lightweight», «minimal dependencies», «do not add dependencies just because they are popular» | |
| **الحكم** | **الإبقاء على Hive** | **مرفوض — لا مبرّر** |

التطبيق بيقرا **يومًا واحدًا في المرة** بمفتاح نصي `YYYY-MM-DD`. ده **بالظبط** نمط Hive.
مفيش استعلام واحد في المشروع محتاج `JOIN`. **إضافة Drift كانت هتكون dependency لمجرد إنها مشهورة** — والـ prompt نهى عنها صراحةً.
