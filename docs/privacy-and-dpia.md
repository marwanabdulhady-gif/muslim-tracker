# الخصوصية وDPIA

## حصر البيانات

| البيانات | المكان | Cloud |
|---|---|---|
| prayers/Quran/water/fitness | Hive `daily_entries` | فقط backup اختياري |
| city/prayer settings | Hive `settings` | settings backup محكوم |
| heart/mood/niyyah | `user_docs` | اختياري |
| `recoveryLog` | Hive `settings` | **مستبعد** |
| fatigue/rukhsah/cycle context | Hive `settings` | مراجعة allowlist؛ لا AI |
| AI chat/reviews | `AiDoc` | فقط مع account/AI flow |
| exact location | لا نحتفظ به للتتبع | لا |

## DPIA الأسئلة

1. ما الغرض من كل حقل؟ هل ضروري فعلًا؟
2. هل يمكن تحقيقه local؟
3. من يرى البيانات؟ RLS و scopes.
4. كم تبقى؟ limits و deletion.
5. ماذا يحدث عند فقد الهاتف/إعادة التثبيت؟
6. هل يوجد profiling أو AI على بيانات حساسة؟

## بنود مفتوحة قبل النشر

- التحقق من RLS وpolicies في Supabase المنشور.
- إكمال JSON export واختبار account deletion.
- مراجعة family realtime subscriptions.
- verify أدوات MCP بعد الإصلاح، وإزالة أي private write أو false success.
- مراجعة بشرية للمحتوى الديني.

## الحقوق

Account deletion موجود في `account_deletion.dart`؛ local wipe وexport يحتاجان tests واضحة. لا ندع «delete account» يمسح بيانات شخص آخر أو يحتفظ بنسخ خفية.
