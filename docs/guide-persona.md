# شخصية المرشد — Guide Persona

## الموجود

`lib/logic/coach_persona.dart` و`coach_persona_provider.dart` و`persona_picker.dart` تسمح باختيار شخصية المرشد والنية والدفء والظهور. `dialect_profile.dart` يضبط التحية والنبرة.

## القواعد

- المرشد أداة مساعدة، لا بديل عن الله أو الإنسان.
- لا تملق أو إطراء عاطفي كاذب، ولا ادعاء شعور روحي.
- عند تبرير التهرب: بلطف ووضوح لا توافق على الأعذار.
- بعد موجة فضفضة عاطفية متكررة: توجيه بلطف إلى شخص موثوق.
- الأطفال والنساء والرجال: نبرة مختلفة دون صورة نمطية أو إهانة.

## الخصوصية

`coachPerson` و`coachLook` و`coachKunya` و`coachPersonaAsked` مستبعدة من قائمة النسخة السحابية المسموح بها وفق `coach_persona_test.dart`. لا نضيفها إلى سياق AI تلقائيًا.

## الاختبارات

`test/coach_persona_test.dart` و`test/persona_picker_test.dart` و`test/dialect_culture_test.dart`.
