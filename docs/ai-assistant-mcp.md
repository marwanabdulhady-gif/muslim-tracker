# ربط المرشد بمساعدين AI (Muse · Claude Duet · Instinct · Dots)

جسر **MCP** (Model Context Protocol) يخلّي مساعدك الخارجي يقرأ ملخّص يومك ويسأل المرشد — بنفس بيانات التطبيق وبنفس الحماية (RLS + JWT). التأملات الخاصة تبقى على الجهاز ولا تُكتب عبر MCP.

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
| `get_today_summary` | صلوات اليوم + مياه + قرآن + مهمة (من `daily_entries.content`؛ التأمل لا يخرج أبدًا؛ يقبل `day` اختياريًا لأن ساعة الخادم UTC ويوم التطبيق محلي) |
| `get_streak` | السلسلة الحالية: أيام متتالية كاملة الفروض (يقبل `day` كمرساة) |
| `get_last7` | آخر ٧ أيام: فروض/قرآن كل يوم والأيام الغائبة معلنة |
| `log_reflection` | غير متاح عبر MCP؛ يعيد خطأ صريحًا لأن التأمل يبقى على الجهاز |
| `get_expenses_summary` | ملخّص مصاريف شهر: إجمالي وتصنيفات وباقي الميزانية وآخر بنود، من غير بصمات بنكية (قراءة فقط) |
| `propose_expense` | يقترح مصروفًا ويرجع رابط `muslimtracker://add-expense` — لا يكتب شيئًا، المستخدم يؤكد داخل التطبيق |
| `ask_coach` | يرسل `action: chat` و`messages` إلى `ai-coach` ويعيد `data.reply` |

## اكتشاف OAuth (RFC 9728 + RFC 8414)

العميل يقدر يكتشف خادم التفويض من غير ما حد يلصق endpoints بإيده:

```bash
# RFC 9728 — المورد المحمي: مين خادم التفويض وإيه الـ scopes
curl -s "$SUPABASE_URL/functions/v1/mcp/.well-known/oauth-protected-resource"
# → {"resource":".../functions/v1/mcp","authorization_servers":["$SUPABASE_URL/auth/v1"],
#    "scopes_supported":["today:read","expenses:read","expenses:propose",
#    "tasks:propose","health:propose","coach:chat"],...}

# RFC 8414 — خادم التفويض نفسه (Supabase Auth)
curl -s "$SUPABASE_URL/functions/v1/mcp/.well-known/oauth-authorization-server"
# → {"issuer":"$SUPABASE_URL/auth/v1",
#    "authorization_endpoint":"$SUPABASE_URL/auth/v1/oauth/authorize",
#    "token_endpoint":"$SUPABASE_URL/auth/v1/oauth/token",
#    "registration_endpoint":"$SUPABASE_URL/auth/v1/oauth/clients/register",
#    "jwks_uri":"$SUPABASE_URL/auth/v1/.well-known/jwks.json",
#    "scopes_supported":[...], "response_types_supported":["code"],
#    "grant_types_supported":["authorization_code","refresh_token"],
#    "code_challenge_methods_supported":["S256"], ...}
```

- الاكتشافين GET من غير توكن، وبيانات عامة بس (URLs وscopes) — مفيش مفاتيح ولا أسرار.
- Supabase بيقدّم نفس بيانات RFC 8414 أصلًا على أصل المشروع: `/.well-known/oauth-authorization-server/auth/v1`؛ النسخة اللي هنا مرآة تحت عنوان الـ MCP للعملاء اللي بيفحصوا عنوان الخادم نفسه.
- **الإعلان مش تفعيل:** عشان عميل يسجّل نفسه (RFC 7591) ويتصل بضغطة واحدة، لازم من لوحة Supabase (**Authentication → OAuth Server**) تفعيل OAuth 2.1 server وdynamic client registration، وتجهيز شاشة موافقة (consent) على Site URL. ده لسه ما اتعملش ولا اتنشر — الـ metadata لوحدها مش بتفتح التسجيل.
- الـ auth الحالي زي ما هو: كل `tools/call` بيتحقق من Supabase JWT داخل الدالة، والـ 401 بيرجع `WWW-Authenticate: Bearer resource_metadata="..."`.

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
3. اسأل ChatGPT: *«اسأل مرشدي…»* — أما التأمل فيُكتب داخل التطبيق فقط.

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
- `log_reflection` لا يكتب إلى `coach_notes` ولا يعيد `saved:true`؛ هذه كانت فجوة أمان واتصال زائف بالنتيجة.
- حدّ يومي `ai_access` يبقى كما هو على `ask_coach`، مع payload مطابق لعقد `ai-coach`.
- `ask_coach` يختار `ar` أو `en` من نص الرسالة ويرسل `dialect: formal`؛ لا نستنتج لهجة المدينة من MCP.
