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
