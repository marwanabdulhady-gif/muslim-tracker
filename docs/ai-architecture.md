# معمارية AI — AI Architecture

## المساران الموجودان

1. **على الجهاز:** `services/local_coach.dart` + `llamadart`/GGUF. لا API key ولا inference server.
2. **Edge اختياري:** `supabase/functions/ai-coach/` يستخدم `ANTHROPIC_API_KEY` خادمًا فقط، مع `ai_access` و`ai_usage` وحد يومي.

`services/ai_coach.dart` يعرّف `AiCoachClient` و`SupabaseAiCoach`، ويبني السياق من أرقام اليوميات لا من التعافي أو الملاحظات الحرة.

## الحدود

- لا API provider secret في Flutter.
- `anonKey` عام بالتصميم؛ `service_role` لا يوجد في العميل.
- RLS migrations موجودة، لكن حالة Deployment/RLS الفعلية غير مُتحقق منها من repo.
- لا router/deep links مكتمل؛ لا ندّعي MCP/OAuth شاملين.
- `AiProvider` المجرّد الشامل يبقى مقترحًا.

## قواعد المحتوى

النموذج لا يفتِي، ولا يشخّص، ولا يستعمل بيانات التعافي الخاصة. `SOURCES` في Edge Function قائمة مغلقة. أي action يعود للـ UI لا ينفذ قبل tap المستخدم.

## الأولويات

1. التحقق من RLS في المشروع المنشور.
2. verify عقد MCP request/response بعد النشر.
3. شاشة شفافة «ماذا يُرسل؟».
4. استخراج provider-neutral `CoachEngine` فقط مع tests.
