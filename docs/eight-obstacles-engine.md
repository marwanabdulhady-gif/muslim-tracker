# محرك العوائق الثمانية — Eight Obstacles Engine

## التصنيف

`lib/logic/recovery_engine.dart` يعرّف ثمانية tags:

`future_worry`، `past_grief`، `incapacity`، `inertia_lazy`، `fear_judgment`، `scarcity_hold`، `burden_debt`، `pressure_oppression`.

كل `PropheticObstacle` له `labelKey` و`interventionKey` في الل localization، لا نص مخفي في المنطق.

## القاعدة المهمة

التصنيف أداة لاختيار كلمة من المستخدم، وليس تشخيصًا. التطبيق لا يستنتج العائق من الصلاة أو العادة أو المزاج، ولا يصنف شخصًا. HALT (جوع/غضب/وحشة/تعب) يُعرض أولًا كحاجة رعاية فورية، ولا يُحوّل قسريًا إلى أحد العوائق الثمانية.

## الاستجابة

- `replacementActionKey` يختار أول action مطابق للاختيارات الظاهرة، بترتيب deterministic.
- يمكن `clearInterpretation` إلغاء التفسير دون إغلاق التعافي.
- `RecoveryDraft` قابل للرجوع والتعديل.
- `RecoveryEvent` يحفظ التسميات والإجراء فقط، بلا ملاحظة حرة.

## الخصوصية

`RecoveryLog` محلي، الحد 20 حدثًا، و`private` دائمًا true. لا AI، ولا موقع، ولا مشاركة مع الدوائر. `recoveryLog` غير موجود في allowlist النسخة السحابية.

## الاختبارات

`test/recovery_engine_test.dart` و`test/recovery_sheet_test.dart` يغطيان ids، idempotency، الحد، الخصوصية، الرجوع، وعدم إرسال بيانات.
