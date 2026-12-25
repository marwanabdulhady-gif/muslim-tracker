# خارطة الإطلاق — Release Roadmap

## P0 قبل النشر

1. التحقق من deployed Supabase RLS على كل table واختبارات سلبية لمستخدم آخر.
2. verify عقد MCP `ask_coach` بعد Deployment؛ `log_reflection` الآن يفشل بصدق بدل ادعاء كتابة cloud.
3. مراجعة بشرية لكل نص ديني معروض.
4. Golden migration tests لـ `DailyEntry` و`GamificationStats`.
5. إكمال JSON export/deletion tests.

## P1 — استقرار هذا الفرع

- اجعل `checks` أخضر على exact latest SHA للمحرك الأسبوعي ومراسي الصلاة.
- ابنِ APK حقيقيًا وافحص artifacts؛ `build` SKIPPED ليس نجاحًا.
- شغّل معاينة widget/جهاز لdashboard وArabic RTL وrecovery وweekly sheet.
- أعد فحص l10n والتوازن والكلمات الممنوعة وقائمة النسخة الاحتياطية بعد التعديلات.

## P2 — المنتج

- شاشة Digital wellbeing باستخدام بيانات self-measured فقط.
- Provider-neutral `CoachEngine` وشاشة شفافة لبيانات AI.
- Memory HITL فقط بعد تصميم الخصوصية.
- Full content registry مع source IDs.

## P3 — مشروط

- PR #33 للتلاوة بعد قرار دمج صريح.
- الحضور العالمي للقرآن فقط مع `k≥3` ومراجعة خصوصية backend.
- الصوت فقط بأصول مرخّصة وتنزيل اختياري.

## قاعدة الإصدارات

لا merge إلى main دون إذن. كل release يذكر SHA ونتيجة checks ونتيجة build والاختبارات اليدوية. لا نعتبر المنتظر أو المتخطى نجاحًا.
