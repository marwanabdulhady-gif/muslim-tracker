# محرك التعافي الخصوصي

## المسار

`RecoveryStep`: `containment → cause → action → done`.

1. احتواء هادئ بلا وصم.
2. سبب اختياري: تعب / ضغط / قلق / أخرى، مع skipping.
3. تسميات اختيارية من HALT أو العوائق الثمانية.
4. خطوة بديلة واحدة قابلة للتغيير.
5. تأكيد صغير، ولا reset للسجل أو السلسلة.

## البنية

- `RecoveryDraft`: state machine قابلة للرجوع.
- `RecoveryEvent`: سجل محلي لا يحتوي note/location/AI payload.
- `RecoveryLog`: تعالج الأحداث المكررة مرة واحدة فقط، وحد 20، و`clear` و`remove` متاحان.
- `RecoveryEvent.isPrivate` و`RecoveryLog.isPrivate` دائمًا true.

## الواجهة

`lib/widgets/recovery/recovery_sheet.dart` وزر سريع من الرئيسية والمدرّب. لا يحتاج حسابًا ولا network. سجل التعافي في `recovery_history.dart` يعرض التواريخ والتسميات والخطوة المختارة فقط، مع حذف حدث أو مسح السجل بعد تأكيد؛ لا يوجد نص حر أو مشاركة سحابية.

## النسخة الاحتياطية

`recoveryStorageKey = 'recoveryLog'` غير موجود في `CloudBackup.isBackedUp` allowlist. الاختبار `test/recovery_sheet_test.dart` يثبّت ذلك.

## الحدود

لا تشخيص سريري، ولا درجة دينية، ولا سلسلة، ولا ملاحظة حرة. أي إضافة ملاحظة أو مزامنة سحابية تحتاج مراجعة خصوصية جديدة وليست تعديلًا تفصيليًا.
