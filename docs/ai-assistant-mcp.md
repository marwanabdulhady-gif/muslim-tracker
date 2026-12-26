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
| `propose_task` | يقترح مهمة اليوم ويرجع رابط `muslimtracker://add-task` — لا يكتب شيئًا |
| `propose_health` | يقترح أرقام الصحة ويرجع رابط `muslimtracker://add-health` — لا يكتب شيئًا ولا يقرأ HealthKit/Health Connect |
| `get_access_log` | آخر استدعاءات MCP لهذا المستخدم (اسم الأداة + نجاح/فشل + الوقت) — بلا arguments أو محتوى أبدًا |
| `ask_coach` | يرسل `action: chat` و`messages` إلى `ai-coach` ويعيد `data.reply` |

## Scopes لكل أداة — وما يستطيع Supabase منحه اليوم

كل أداة لها scope خاص بها، والفحص يحدث **قبل** تنفيذ الأداة:

| Scope | الأدوات |
|---|---|
| `today:read` | `get_today_summary` · `get_streak` · `get_last7` |
| `expenses:read` | `get_expenses_summary` |
| `expenses:propose` | `propose_expense` |
| `tasks:propose` | `propose_task` |
| `health:propose` | `propose_health` |
| `access:read` | `get_access_log` |
| `coach:chat` | `ask_coach` |
| — (لا scope يمنحها) | `log_reflection` غير متاح عبر MCP أصلًا |

**حدّ صريح:** Supabase Auth (OAuth 2.1 server) يمنح اليوم scopes الهوية القياسية فقط — `openid` و`email` و`profile` و`phone` — و**custom scopes غير مدعومة حاليًا** حسب وثائق Supabase نفسها، وتوكن OAuth له نفس وصول توكن الجلسة مع claim إضافي `client_id` يُستخدم في RLS. لذلك:

- الـ metadata والـ 401 challenge يعلنان فقط ما يستطيع Auth منحه فعلًا (`email` كحد أدنى للمورد) — إعلان scopes مخترعة كان سيُفشل خطوة الـ authorize.
- أي توكن يحمل أي scope من جدول الأدوات أعلاه (حين يدعم Auth custom scopes، أو من خادم تفويض آخر) يُحبس داخل scopesه فورًا: أداة خارجها ترجع **403** مع `WWW-Authenticate: Bearer error="insufficient_scope", scope="<المطلوب>", resource_metadata="..."` (RFC 6750)، و`tools/list` يعرض له فقط ما يستطيع استدعاءه.
- توكن OAuth الحالي (هوية فقط) أو جلسة التطبيق: الموافقة all-or-nothing، فيعمل بكل الأدوات — **شاشة الموافقة لازم تقول ده صراحة** للمستخدم قبل التفعيل.
- عند دعم custom scopes: فعّل `MCP_REQUIRE_TOOL_SCOPES=true` في بيئة الدالة فيُرفض أي توكن بلا scope الأداة (fail-closed).
- التصريح لا يقرأ `user_metadata`/`app_metadata` أبدًا (قابلة لتعديل المستخدم)؛ فقط claims التوكن المتحقق منه (`scope`/`client_id`) + RLS.
- يُرفض التوكن لو `iss` أو `sub` أو `aud` أو `role` أو `exp` لا تطابق المشروع — توكن ID token (`aud` = client_id) لا يعمل هنا. ربط الـ audience بعنوان المورد (RFC 8707) غير متاح في Supabase بعد (`aud` = `authenticated`)، فلا ندّعيه.
- كل methods الـ JSON-RPC — بما فيها `initialize` و`tools/list` — تتطلب توكنًا صالحًا، فيرى العميل غير المسجّل 401 يبدأ منه OAuth بدل 200 مجهول مضلّل. الـ GET الصحي واكتشافا الـ well-known فقط بلا توكن.
- الأخطاء عامة: لا رسائل قاعدة بيانات ولا أجسام أخطاء upstream ولا انعكاس لمدخلات المتصل. سجل الوصول يحفظ اسم أداة من قائمة مسموحة + نتيجة + سبب من مجموعة ثابتة (`ok`/`tool_error`/`unknown_tool`/`insufficient_scope`) في اللوج، وصف `mcp_access_log` (أداة/نتيجة/وقت) — بلا arguments أو محتوى أو توكنات. تمييز أي مساعد استدعى (`client_id`) في السجل يحتاج عمودًا جديدًا في migration خارج نطاق هذا الملف.

## اكتشاف OAuth (RFC 9728 + RFC 8414)

العميل يقدر يكتشف خادم التفويض من غير ما حد يلصق endpoints بإيده:

```bash
# RFC 9728 — المورد المحمي: مين خادم التفويض وإيه الـ scopes
curl -s "$SUPABASE_URL/functions/v1/mcp/.well-known/oauth-protected-resource"
# → {"resource":".../functions/v1/mcp","authorization_servers":["$SUPABASE_URL/auth/v1"],
#    "scopes_supported":["email"],"bearer_methods_supported":["header"],...}

# RFC 8414 — خادم التفويض نفسه (Supabase Auth)
curl -s "$SUPABASE_URL/functions/v1/mcp/.well-known/oauth-authorization-server"
# → {"issuer":"$SUPABASE_URL/auth/v1",
#    "authorization_endpoint":"$SUPABASE_URL/auth/v1/oauth/authorize",
#    "token_endpoint":"$SUPABASE_URL/auth/v1/oauth/token",
#    "registration_endpoint":"$SUPABASE_URL/auth/v1/oauth/clients/register",
#    "jwks_uri":"$SUPABASE_URL/auth/v1/.well-known/jwks.json",
#    "userinfo_endpoint":"$SUPABASE_URL/auth/v1/oauth/userinfo",
#    "scopes_supported":["openid","email","profile","phone"],
#    "response_types_supported":["code"],
#    "grant_types_supported":["authorization_code","refresh_token"],
#    "code_challenge_methods_supported":["S256"],
#    "token_endpoint_auth_methods_supported":["none","client_secret_basic","client_secret_post"]}
```

- الاكتشافين GET من غير توكن، وبيانات عامة بس (URLs وscopes) — مفيش مفاتيح ولا أسرار.
- Supabase بيقدّم نفس بيانات RFC 8414 أصلًا على أصل المشروع: `/.well-known/oauth-authorization-server/auth/v1`؛ النسخة اللي هنا مرآة تحت عنوان الـ MCP للعملاء اللي بيفحصوا عنوان الخادم نفسه.
- **الإعلان مش تفعيل:** عشان عميل يسجّل نفسه (RFC 7591) ويتصل بضغطة واحدة، لازم من لوحة Supabase (**Authentication → OAuth Server**) تفعيل OAuth 2.1 server وdynamic client registration، وتجهيز شاشة موافقة (consent) على Site URL. ده لسه ما اتعملش ولا اتنشر — الـ metadata لوحدها مش بتفتح التسجيل، والتسجيل مقفول افتراضيًا في `supabase/config.toml` (`enabled = false`، `allow_dynamic_registration = false`).
- التسجيل نفسه عند Supabase Auth فقط؛ هذه الدالة لا تصنع عملاء ولا تلمس أسرارهم. عميل MCP عميل عام (public): `token_endpoint_auth_method: "none"` + PKCE بـ S256 حصرًا في الإعلان، و`redirect_uris` مطابقة تمامًا لما سجّله. تفعيل التسجيل الديناميكي يعني أي عميل يقدر يسجّل نفسه — لا يُفتح إلا مع شاشة موافقة جاهزة تقول للمستخدم إن الموافقة الحالية تشمل كل الأدوات (انظر قسم الـ scopes).
- لا نطلب `openid` في الـ challenge: لا أداة تحتاج ID token، وطلبه يتطلب مفاتيح توقيع JWT غير متماثلة وإلا فشل تبادل الكود.
- كل JSON-RPC بيتحقق من Supabase JWT داخل الدالة، والـ 401 بيرجع `WWW-Authenticate: Bearer resource_metadata="...", scope="email"`، ونقص الـ scope بيرجع 403 `insufficient_scope`.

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
