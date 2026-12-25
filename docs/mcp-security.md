# أمان MCP

## النقل والمصادقة

`supabase/functions/mcp/index.ts` يخدم JSON-RPC عبر Streamable HTTP stateless. GET Discovery بلا auth، لكن `tools/call` يمر عبر `getUser` ويطلب Bearer Supabase JWT. أدوات البيانات تستخدم client بمستخدم وRLS.

## الأدوات الحالية

| الأداة | الحالة بعد المراجعة |
|---|---|
| `get_today_summary` | قراءة صف المستخدم عبر RLS؛ تبقى مراجعة حقول mood/main task للحد الأدنى مفتوحة |
| `get_streak` | قراءة streak؛ قرار فلسفي معلق: هل يبقى external read-only أم يُزال؟ لا نغيره silently |
| `get_last7` | قراءة محدودة؛ الوصف لا يعني حساب كل المؤشرات في التطبيق |
| `log_reflection` | **غير متاح عبر MCP**: يعيد `isError:true` بدل saved زائف، والتأمل يبقى على الجهاز |
| `ask_coach` | **مُصلح**: يرسل `action: chat` و`messages` و`lang` و`dialect: formal`، ويقرأ `data.reply` |

## القواعد المطبقة

- لا نعيد saved:true ما لم ينجح الإدخال؛ في هذه Version لا كتابة reflection سحابية أصلًا.
- لا نكتب ملاحظة خاصة إلى cloud عبر MCP بدون تصميم وموافقة صريحة.
- `ask_coach` uses the same JWT, access check and daily limit as the app.
- نقرأ الرد من `data.data.reply` أو `data.reply`، ونعيد خطأ واضحًا عند HTTP error أو response غير صالح.
- نراجع كل أداة: هل تحتاج write؟ هل تعرض private data؟ هل لها scope أدنى؟
- rate limit وأudit بلا محتوى prompt raw.

## النشر

`verify_jwt=false` مبرر لـ discovery فقط. CORS `*` أو public GET ليس إذنًا لقراءة البيانات. Deployment نفسه وRLS يحتاجان verify منفصل؛ هذا المستودع لا يثبت حالة المشروع المنشور.
