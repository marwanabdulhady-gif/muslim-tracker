# حديقة الأعمال — Garden System

## الرسم

`GardenPlot` شبكة 7×N من الأيام. كل خلية `GardenPlotData(day, state)` بأحد حالات:

- `full`: يوم كامل، شجرة/نمو.
- `light`: يوم خفيف، بادرة.
- `empty`: أرض فاضية، لا موت ولا لوم.
- `future`: outline خفيف، يوم لم يأتِ.

`buildGarden(today, progressByDay, days: 28)` يبني آخر 28 يومًا: `p >= 0.5` full، `p > 0` light، وإلا empty.

## القرار التصميمي

الفكرة مستلهمة من إظهار النمو في Forest، لكن بدون آلية قتل الشجرة. اليوم الفاقد أرض فاضية، والمسار يستمر. هذا يتسق مع الرحمة بالذات بعد الخطأ ولا يخلق effect «ما دمت سقطت فأكمل».

## الحدود

الحديقة عرض، وليست database مستقلة ولا reward جديد. `progressByDay` يأتي من ملخص اليوم. لا تستخدمها لإظهار تفاصيل خاصة أو مقارنة بين users.

## الاختبارات

 `test/deed_metaphor_test.dart` و`test/tone_garden_rukhsah_test.dart` تغطي اللغة والاستعارة وفصل الرخصة. أي تغيير في thresholds يجب أن يضيف اختبارًا حدوديًا عند 0 و0.5.
