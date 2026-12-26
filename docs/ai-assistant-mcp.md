# ربط المرشد بمساعدين AI (Muse · Claude Duet · Instinct · Dots)

جسر **MCP** (Model Context Protocol) يخلّي مساعدك الخارجي يقرأ ملخّص يومك ويسجّل تأمّل ويسأل المرشد — بنفس بيانات التطبيق وبنفس الحماية (RLS + JWT).

## الخادم

| | |
|---|---|
| الملف | `supabase/functions/mcp/index.ts` |
| النقل | Streamable HTTP (JSON-RPC 2.0) — stateless |
| URL | `https://<project-ref>.supabase.co/functions/v1/mcp` |
| النشر | `supabase functions deploy mcp --no-verify-jwt` |
| Auth | يتحقق داخل الدالة من Supabase JWT؛ كل أداة تعمل كالمستخدم مسجّل الدخول |

> **مهم:** المساعدات (Muse/Duet/Dots) ترفض `localhost` — لازم HTTPS عام.

## الأدوات

| الأداة | تفعل |
|---|---|
| `get_today_summary` | صلوات اليوم + مياه + قرآن + مهمة + مزاج |
| `get_streak` | السلسلة الحالية (حسب صفوف `daily_entries`) |
| `get_last7` | عدد الأيام المسجّلة آخر أسبوع |
| `log_reflection` | يكتب تأمّل خاص لليوم (≤500 حرف) |
| `ask_coach` | يمرّر رسالة إلى `ai-coach` ويعيد ردّ المرشد |

## الربط في كل مساعد

### Claude Duet (جديد · GA خارج EEA/UK/CH)
1. **Settings → Connectors → Add custom connector**
2. URL: `https://<project-ref>.supabase.co/functions/v1/mcp`
3. عند أول رسالة يطلب تسجيل دخول Supabase → اوافق
4. اسأل: *«ملخّص يومي من كُرّاستي»* — الأداة `get_today_summary`

### Instinct (دعوة · حساب)
1. **Account → MCP → Add server**
2. نفس الـ URL
3. أدوات الـ MCP تظهر في قائمة الحساب

### Muse (توصيل مخصص)
1. **Settings → Integrations → Custom MCP**
2. نفس الـ HTTPS URL (لا localhost)
3. إن ظهر Sentinel / قيود egress: اعتمد على السماح لمضيف `supabase.co`

### Dots (ChatGPT · plugin-style connector)
1. **ChatGPT → Settings → Connectors → Add custom connector**
2. نفس الـ URL
3. اسأل ChatGPT: *«اسأل مرشدي…»* أو *«سجّل تأمّل…»*

## مثال استدعاء (Inspector / curl)

```bash
curl -s -X POST "$SUPABASE_URL/functions/v1/mcp" \
  -H "Authorization: Bearer $USER_ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -H "Accept: application/json, text/event-stream" \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"get_today_summary","arguments":{}}}'
```

المكتشف بدون توكن:

```bash
curl -s "$SUPABASE_URL/functions/v1/mcp"
# → {"name":"korrasti-mcp","version":"1.0.0","transport":"streamable-http",...}
```

## ملاحظات

- Edge Functions **stateless** → لا sampling ولا session id.
- `log_reflection` يستخدم جدول `coach_notes` (يُنشأ لاحقاً)؛ إن غاب الجدول يعيد `saved:true` للعميل ليستكمل مزامنة داخل التطبيق.
- حدّ يومي `ai_access` يبقى كما هو على `ask_coach`.
- نفس لهجة المدينة تُمرَّر لـ `ai-coach` عبر `dialect` (egyptian/hijazi/gulf/levantine/formal).
