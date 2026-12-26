# قراءة الصحة الأصلية (backlog بند ٣) — الحالة وخطوات التوصيل

## اللي اتعمل (طبقة جاهزة للربط، من غير dependency جديد)

- `lib/logic/health_source.dart` — واجهة `HealthSource` مجردة،
  `HealthDayReading` (null = غير معروف، مش صفر؛ حدود تحقق نفس حدود
  رابط add-health)، و`proposeHealthReading`: availability ← permission
  ← read، والقراءة ما بتحصلش إلا لو المتجر متاح والإذن اتمنح.
  الناتج `AssistantHealthDraft` بنفس شكل رابط add-health، فبيعدي على
  نفس شيت التأكيد البشري (`AssistantHealthSheet`) — مفيش حفظ صامت.
- `lib/services/platform_health_source.dart` — تنفيذ MethodChannel
  (`muslim_leader/health`): `availability` / `requestPermission` /
  `readToday({startMs, endMs})` بنافذة منتصف الليل المحلي ← دلوقتي.
  كل خطأ بيتحول لقيمة availability/false/null، ما بيرميش في الواجهة.
- `lib/providers/health_source_provider.dart` — نقطة حقن واحدة
  (الاختبارات بتستبدلها بـ fake).
- الحفظ: `VitalityController.saveConfirmed` بيدمج فوق قيم اليوم
  (الصيام محفوظ، الحقل الفاضي ما بيمسحش قيمة موجودة) وبيسجل المصدر:
  `platform` لقراءة أصلية مؤكدة، `manual` للإدخال اليدوي وروابط
  add-health. القيم لسه على التليفون بس (`vitalityDay` مش في النسخ
  الاحتياطي السحابي).
- الواجهة: زر «اقرأ من صحة التليفون» في كارت الحيوية (الحالتين:
  فاضي/فيه قيم). ضغطة ← اقتراح ← تأكيد. لو مش متاح/مرفوض/فاضي:
  رسالة صريحة وما بيتحفظش حاجة.
- إصلاح جانبي: رابط `muslimtracker://add-health` ماكانش مسجل في
  `AndroidManifest.xml` (hosts كانت add-expense/add-task/bank-message
  بس)، فالرابط ماكانش بيفتح التطبيق أصلًا على أندرويد. اتضاف.

## الناتيف: صادق لحد ما يتوصل

- **iOS**: كود HealthKit حقيقي في `AppDelegate.swift` (خطوات/تمرين
  مجموع اليوم، نوم الليلة اللي انتهت جوه نافذة اليوم، قراءة فقط).
  مقفول بعلم `KorrastiHealthKitEntitled=false` في `Info.plist`:
  HealthKit محتاج capability/entitlement من Xcode وده بيغير التوقيع،
  فقبل ما يضاف الكود ما بيلمسش `HKHealthStore` وبيرد `notWired`.
  `NSHealthShareUsageDescription` موجود جاهز.
  التوصيل: Xcode ← Runner ← Signing & Capabilities ← + HealthKit،
  ثم قلب العلم لـ true، وتجربة على جهاز (الإذن، الرفض، يوم فاضي).
  ملحوظة iOS: رفض إذن القراءة مش بيبان للتطبيق؛ بيظهر كقراءة فاضية.
- **أندرويد**: Health Connect محتاج مكتبة Jetpack
  (`androidx.health.connect:connect-client`) — dependency جديد محتاج
  موافقة مروان، فما اتضافش. الهاندلر في `MainActivity.kt` بيرد
  `providerMissing` لو مفيش مزود Health Connect و`notWired` لو موجود،
  ومفيش إذن صحة معلن في المانيفست لحد ما القارئ يشحن فعلًا (نفس درس
  `SCHEDULE_EXACT_ALARM`: إذن معلن من غير استخدام = مراجعة Play أصعب).
  التوصيل عند الموافقة: إضافة connect-client، أذونات
  `android.permission.health.READ_STEPS/READ_SLEEP/READ_EXERCISE`
  ونشاط rationale، ثم تنفيذ نفس عقد القناة بـ `HealthConnectClient`
  (aggregate StepsRecord/ExerciseSessionRecord وSleepSessionRecord
  على نفس النافذة) واختبار على جهاز + تصريح Play Health Apps.

## ما لم يتحقق

- مفيش بناء أندرويد/iOS اتشغل هنا (لا Android SDK ولا Xcode في
  البيئة)، فكود Kotlin/Swift مراجع يدويًا بس ولسه محتاج بناء + جهاز.
- القراءة الفعلية لسه مش شغالة على أي منصة لحد خطوات التوصيل فوق؛
  اللي شغال دلوقتي: العقد، البوابة، التأكيد، والحفظ بالمصدر.

## جولة 2026-12-25 (مسار conn): حرّاس ومنع تكرار وحالة ربط واضحة

بحث خارجي (أفكار بس، كود أصلي): حزمة `health` (carp-dk، MIT على
pub.dev) عندها `removeDuplicates` على نقاط خام بـ uuid/مصدر/فترة، و
Health Connect نفسه بيدمج Activity/Sleep في Aggregate API حسب أولوية
المصادر اللي المستخدم بيظبطها (توثيق Android). إحنا بنقرأ aggregate
يومي واحد مش نقاط خام، فمنع التكرار عندنا على مستوى الاقتراح مش
النقطة، والدمج بين المصادر مسؤولية المنصة لما القارئ يتوصل.

- **منع تكرار الاقتراح** (`health_source.dart`): ضغطتين متزامنتين على
  نفس المصدر بيشاركوا تشغيلة واحدة (availability ← permission ← read)
  بدل prompt إذن وقراءة مرتين. ولو القراءة مطابقة للي اتحفظ النهاردة
  من قراءة منصة مؤكدة، الاقتراح بيرجع `isDuplicate=true` (الحالة
  ready والمسودة موجودة عشان المستدعين الحاليين ما يتكسروش) —
  المستدعي يقدر يقول «محدّث أصلًا» بدل ما يعيد شيت التأكيد.
  **توصيلة باقية بره ملفات المسار**: `vitality_card.dart` يمرر
  `alreadySaved: ref.read(vitalityProvider)` ويتعامل مع `isDuplicate`.
- **حارس قديم/مستقبلي**: الرد الناتيف يقدر يبعت `dayStartMs` و
  `readAtMs` اختياريين. لو اتبعتوا بيتحقق: اليوم هو النهاردة محليًا،
  القراءة مش في المستقبل (سماحية انحراف ٥ دقايق) ومش قبل بداية
  اليوم. الرد من غير طوابع بيعدي زي قبل كده (الهاندلرز الحاليين).
  و`proposeHealthReading` بيرفض كمان قراءة مسمّية يوم تاني أو
  مستقبلية مهما كانت قيمها.
- **حدود معقولة**: أرقام غير منتهية (NaN/Infinity) بتترفض بدل ما
  ترمي في `round()`؛ نوم صفر = غير معروف (مش قيمة تقترح مسح قيمة
  حقيقية)؛ aggregate كله أصفار = فاضي (رفض إذن iOS بيظهر كده)؛
  ولما نافذة اليوم معروفة: تمرين أطول من اليوم لحد دلوقتي أو خطوات
  أسرع من ٣٠٠/دقيقة من نص الليل بتترفض كبيانات مش بتاعة النهاردة.
  السقوف المطلقة زي ما هي (نفس حدود add-health).
- **حالة الربط في ConnectedCard**: صف الصحة ما بقاش نص ثابت. بيقرأ
  availability (من غير prompt ومن غير قراءة بيانات) وبيعرض حالة
  صادقة وخطوة تالية واحدة: مش متوصل/مفيش مزود/غير مدعوم ← النص
  الحالي والبديل الشغال (add-health/يدوي) من غير زر «شغّلها» ميت؛
  متاح ← شرح قبل الـprompt (مفيش قراءة من غير ضغطة، مفيش حفظ من
  غير تأكيد) وزر واحد للإذن مرة واحدة؛ اتمنح من الكارت ← «شغالة»
  والزر بيختفي؛ اترفض ← «ما اتقراش حاجة» ونفس الزر طريق رجوع.
  availability لوحدها ما بتتقالش «شغالة» (iOS بيخفي رفض القراءة).
  كل صفوف الكارت بقت نقطة حالة + semantics بالكلام (الـ`on` كان
  بيتبعت وما بيستخدمش). مفاتيح l10n موجودة أصلًا، مفيش مفاتيح جديدة.
- لسه مفيش قراءة أصلية حية على أي منصة: HealthKit مقفول بعلم
  entitlement وHealth Connect بيرد بصدق لحد خطوات التوصيل فوق.
