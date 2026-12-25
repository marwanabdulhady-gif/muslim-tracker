// MCP server for Muslim Leader / Korrasti — connect Muse, Claude Duet,
// Instinct, Dots (ChatGPT) and any other MCP client to the coach's data.
//
// Deploy:
//   supabase functions deploy mcp --no-verify-jwt
//
// Endpoint (public HTTPS — required by Muse/Duet/Dots; localhost will NOT work):
//   https://<project-ref>.supabase.co/functions/v1/mcp
//
// Auth: this function verifies the Supabase JWT itself (verify_jwt=false on
// the gateway so discovery works without a token). Tools run as the signed-in
// user; RLS on the tables decides what each client can see.
//
// Clients:
//   Claude Duet  → Settings → Connectors → Add custom connector → this URL
//   Instinct     → Account → MCP → Add server → this URL
//   Muse         → Settings → Integrations → Custom MCP → this URL
//   Dots         → ChatGPT → Plugins/Connectors → custom MCP → this URL
//
// Spec: Streamable HTTP transport, stateless (no session id), JSON-RPC 2.0.

import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.49.4";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, mcp-method, mcp-name, accept",
  "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
};

const SERVER_INFO = {
  name: "korrasti-mcp",
  version: "1.0.0",
};

const PROTOCOL_VERSION = "2025-06-18";

// ---------------------------------------------------------------- tools

const TOOLS = [
  {
    name: "get_today_summary",
    description:
      "Read today's journal snapshot for the signed-in user: prayer completion, water, Quran pages, main task, mood, family ties. Read-only.",
    inputSchema: {
      type: "object",
      properties: {},
      required: [],
    },
  },
  {
    name: "get_streak",
    description:
      "Get the current prayer streak (consecutive days with all fard prayers). Read-only.",
    inputSchema: {
      type: "object",
      properties: {},
      required: [],
    },
  },
  {
    name: "get_last7",
    description:
      "Average completion % over the last 7 days, fard prayers done, Quran pages. Read-only.",
    inputSchema: {
      type: "object",
      properties: {},
      required: [],
    },
  },
  {
    name: "log_reflection",
    description:
      "Unavailable through MCP: private reflections stay on the device and must be saved in the app.",
    inputSchema: {
      type: "object",
      properties: {
        body: {
          type: "string",
          description: "Reflection text (plain, max 500 characters)",
        },
        mood: {
          type: "string",
          enum: ["good", "okay", "hard"],
          description: "Optional mood tag for the day",
        },
      },
      required: ["body"],
    },
  },

  {
    name: "get_expenses_summary",
    description:
      "Read-only spending summary for a month (default: current): total, by category, budget left, and the most recent items without bank fingerprints. Data comes from the signed-in user's synced expenses doc; guests/local-only data are not visible.",
    inputSchema: {
      type: "object",
      properties: {
        month: { type: "string", description: "Month as YYYY-MM (default: current month)" },
        recent: { type: "number", description: "How many recent items to include (0-20, default 5)" },
      },
      required: [],
    },
  },
  {
    name: "propose_expense",
    description:
      "Propose an expense for the user to confirm in the app. Returns a muslimtracker://add-expense link; it NEVER writes anything. The user taps the link and confirms, or ignores it.",
    inputSchema: {
      type: "object",
      properties: {
        amount: { type: "number", description: "Amount, greater than 0" },
        category: {
          type: "string",
          enum: ["food", "groceries", "transport", "bills", "home", "health", "family", "shopping", "learning", "charity", "other"],
          description: "Spending category (default other)",
        },
        note: { type: "string", description: "Short note, max 80 characters" },
        day: { type: "string", description: "Day as YYYY-MM-DD (default: today in the app)" },
        currency: { type: "string", enum: ["SAR", "EGP", "AED", "KWD", "QAR", "USD", "EUR"] },
      },
      required: ["amount"],
    },
  },
  {
    name: "ask_coach",
    description:
      "Send a message to المرشد (the in-app coach) and get its reply. Uses the same free-typed chat as the app.",
    inputSchema: {
      type: "object",
      properties: {
        message: {
          type: "string",
          description: "The user's message to the coach (Arabic or English)",
        },
      },
      required: ["message"],
    },
  },
];

// ------------------------------------------------------- OAuth discovery
// RFC 9728 protected-resource metadata: an MCP client that gets a 401 can
// find the authorization server (Supabase Auth) and the scopes on offer
// without anyone pasting endpoints by hand — "connect" becomes one tap.
const SCOPES = ["today:read", "expenses:read", "expenses:propose", "coach:chat"];

function resourceUrl(req: Request) {
  const base = (Deno.env.get("SUPABASE_URL") ?? new URL(req.url).origin).replace(/\/$/, "");
  return `${base}/functions/v1/mcp`;
}

function protectedResourceMetadata(req: Request) {
  const base = (Deno.env.get("SUPABASE_URL") ?? new URL(req.url).origin).replace(/\/$/, "");
  return {
    resource: resourceUrl(req),
    authorization_servers: [`${base}/auth/v1`],
    scopes_supported: SCOPES,
    bearer_methods_supported: ["header"],
    resource_name: "Korrasti (Muslim Tracker)",
  };
}

function unauthorized(req: Request, id: unknown) {
  const meta = `${resourceUrl(req)}/.well-known/oauth-protected-resource`;
  return new Response(
    JSON.stringify({ jsonrpc: "2.0", id, error: { code: -32001, message: "Unauthorized" } }),
    {
      status: 401,
      headers: {
        ...cors,
        "Content-Type": "application/json",
        "WWW-Authenticate": `Bearer resource_metadata="${meta}", scope="${SCOPES.join(" ")}"`,
      },
    },
  );
}

// ---------------------------------------------------------------- auth

async function getUser(req: Request) {
  const auth = req.headers.get("authorization") ?? "";
  const token = auth.replace(/^Bearer\s+/i, "").trim();
  if (!token) return null;
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    { global: { headers: { Authorization: `Bearer ${token}` } } },
  );
  const { data, error } = await supabase.auth.getUser(token);
  if (error || !data?.user) return null;
  return { id: data.user.id as string, token, supabase };
}

// ---------------------------------------------------------------- handlers

async function handleInitialize() {
  return {
    jsonrpc: "2.0",
    id: null,
    result: {
      protocolVersion: PROTOCOL_VERSION,
      capabilities: { tools: {} },
      serverInfo: SERVER_INFO,
    },
  };
}

async function handleToolsList() {
  return {
    jsonrpc: "2.0",
    id: null,
    result: { tools: TOOLS },
  };
}

function todayKey(d = new Date()) {
  return d.toISOString().slice(0, 10);
}

async function handleToolsCall(
  user: Awaited<ReturnType<typeof getUser>>,
  params: any,
) {
  const name = params?.name;
  const args = params?.arguments ?? {};
  if (!user) {
    return {
      jsonrpc: "2.0",
      id: null,
      error: { code: -32001, message: "Unauthorized: send a Supabase access token as Authorization: Bearer <token>" },
    };
  }
  const db = user.supabase;

  try {
    switch (name) {
      case "get_today_summary": {
        const { data, error } = await db
          .from("daily_entries")
          .select("*")
          .eq("user_id", user.id)
          .eq("day", todayKey())
          .maybeSingle();
        if (error) throw error;
        const row = data ?? {};
        return {
          jsonrpc: "2.0",
          id: null,
          result: {
            content: [
              {
                type: "text",
                text: JSON.stringify(
                  {
                    day: todayKey(),
                    prayerStatus: row.prayer_status ?? row.prayerStatus ?? null,
                    waterIntake: row.water_intake ?? row.waterIntake ?? 0,
                    quranPages: row.quran_pages ?? row.quranPages ?? 0,
                    mainTask: row.main_task ?? row.mainTask ?? "",
                    mood: row.mood ?? null,
                  },
                  null,
                  2,
                ),
              },
            ],
          },
        };
      }

      case "get_streak": {
        // Read-only: streak is computed in the app; expose last known value if
        // a row exists, else ask the client to open the app once.
        const { data, error } = await db
          .from("daily_entries")
          .select("day, prayer_status, prayerStatus")
          .eq("user_id", user.id)
          .order("day", { ascending: false })
          .limit(30);
        if (error) throw error;
        let streak = 0;
        for (const r of data ?? []) {
          const st = r.prayer_status ?? r.prayerStatus;
          const fard = st?.fard ?? st ?? {};
          const all = typeof fard === "object" && fard !== null
            ? Object.values(fard).every((v: any) => v === true || v === "done" || v === 2)
            : false;
          if (all) streak++;
          else break;
        }
        return {
          jsonrpc: "2.0",
          id: null,
          result: {
            content: [{ type: "text", text: JSON.stringify({ currentStreakDays: streak }) }],
          },
        };
      }

      case "get_last7": {
        const since = todayKey(new Date(Date.now() - 6 * 864e5));
        const { data, error } = await db
          .from("daily_entries")
          .select("*")
          .eq("user_id", user.id)
          .gte("day", since)
          .order("day", { ascending: true });
        if (error) throw error;
        const days = data ?? [];
        return {
          jsonrpc: "2.0",
          id: null,
          result: {
            content: [
              {
                type: "text",
                text: JSON.stringify({
                  daysLogged: days.length,
                  note: "Open the app for full % averages — streaks are computed on-device.",
                }),
              },
            ],
          },
        };
      }

      case "log_reflection": {
        // Never acknowledge a write that did not happen. More importantly,
        // private reflections must not become a cloud/AI data source through a
        // third-party MCP client. The app owns this write on the device.
        return {
          jsonrpc: "2.0",
          id: null,
          result: {
            content: [{
              type: "text",
              text: "Reflections stay on this device. Save them in the app instead.",
            }],
            isError: true,
          },
        };
      }


      case "get_expenses_summary": {
        const monthArg = String(args.month ?? "").trim();
        const month = /^\d{4}-\d{2}$/.test(monthArg) ? monthArg : todayKey().slice(0, 7);
        const recentN = Math.max(0, Math.min(20, Math.floor(Number(args.recent ?? 5)) || 0));
        const { data, error } = await db
          .from("user_docs")
          .select("content")
          .eq("user_id", user.id)
          .eq("key", "expenses")
          .maybeSingle();
        if (error) throw error;
        const doc = (data?.content ?? {}) as any;
        const items = Array.isArray(doc.items) ? doc.items : [];
        const inMonth = items.filter((e: any) => String(e?.day ?? "").startsWith(month));
        const byCategory: Record<string, number> = {};
        let total = 0;
        for (const e of inMonth) {
          const amt = Number(e?.amount) || 0;
          total += amt;
          const cat = String(e?.category ?? "other");
          byCategory[cat] = Math.round(((byCategory[cat] ?? 0) + amt) * 100) / 100;
        }
        const budget = Number(doc.monthlyBudget) || 0;
        const recent = [...inMonth]
          .sort((a: any, b: any) => String(b?.day ?? "").localeCompare(String(a?.day ?? "")))
          .slice(0, recentN)
          .map((e: any) => ({
            day: e?.day ?? "",
            amount: Number(e?.amount) || 0,
            category: e?.category ?? "other",
            note: String(e?.note ?? "").slice(0, 80),
            source: e?.source ?? "manual",
          }));
        return {
          jsonrpc: "2.0",
          id: null,
          result: {
            content: [{
              type: "text",
              text: JSON.stringify({
                month,
                currency: doc.currency ?? "SAR",
                total: Math.round(total * 100) / 100,
                count: inMonth.length,
                byCategory,
                monthlyBudget: budget,
                budgetLeft: budget > 0 ? Math.round((budget - total) * 100) / 100 : null,
                recent,
              }, null, 2),
            }],
          },
        };
      }

      case "propose_expense": {
        const amount = Number(args.amount);
        if (!Number.isFinite(amount) || amount <= 0 || amount > 1000000) {
          return { jsonrpc: "2.0", id: null, result: { content: [{ type: "text", text: "amount must be a number greater than 0" }], isError: true } };
        }
        const cats = ["food","groceries","transport","bills","home","health","family","shopping","learning","charity","other"];
        const category = cats.includes(String(args.category)) ? String(args.category) : "other";
        const params = new URLSearchParams({ amount: String(Math.round(amount * 100) / 100), category });
        const note = String(args.note ?? "").trim().slice(0, 80);
        if (note) params.set("note", note);
        const day = String(args.day ?? "").trim();
        if (/^\d{4}-\d{2}-\d{2}$/.test(day)) params.set("day", day);
        const currencies = ["SAR","EGP","AED","KWD","QAR","USD","EUR"];
        if (currencies.includes(String(args.currency))) params.set("currency", String(args.currency));
        const link = `muslimtracker://add-expense?${params.toString()}`;
        return {
          jsonrpc: "2.0",
          id: null,
          result: {
            content: [{
              type: "text",
              text: `Nothing was saved. Send the user this link; the expense is recorded only if they open it and confirm in the app:\n${link}`,
            }],
          },
        };
      }

      case "ask_coach": {
        // Delegate to the existing ai-coach edge function with the same JWT,
        // access check and daily limit. Its contract is action + messages, not
        // the old {message, history} payload.
        const msg = String(args.message ?? "").slice(0, 2000);
        if (!msg.trim()) {
          return {
            jsonrpc: "2.0",
            id: null,
            result: {
              content: [{ type: "text", text: "message is required" }],
              isError: true,
            },
          };
        }
        const lang = /[\u0600-\u06ff]/.test(msg) ? "ar" : "en";
        const res = await fetch(`${Deno.env.get("SUPABASE_URL")}/functions/v1/ai-coach`, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: `Bearer ${user.token}`,
            apikey: Deno.env.get("SUPABASE_ANON_KEY")!,
          },
          body: JSON.stringify({
            action: "chat",
            lang,
            dialect: "formal",
            context: {},
            messages: [{ role: "user", content: msg }],
          }),
        });
        const data = await res.json().catch(() => ({}));
        const replyText = data?.data?.reply ?? data?.reply;
        if (!res.ok || typeof replyText !== "string") {
          return {
            jsonrpc: "2.0",
            id: null,
            result: {
              content: [{
                type: "text",
                text: data?.error ? `Coach unavailable: ${data.error}` : "Coach returned an invalid response",
              }],
              isError: true,
            },
          };
        }
        return {
          jsonrpc: "2.0",
          id: null,
          result: {
            content: [{ type: "text", text: replyText }],
          },
        };
      }

      default:
        return {
          jsonrpc: "2.0",
          id: null,
          error: { code: -32602, message: `Unknown tool: ${name}` },
        };
    }
  } catch (e) {
    return {
      jsonrpc: "2.0",
      id: null,
      result: {
        content: [{ type: "text", text: `Tool error: ${e?.message ?? e}` }],
        isError: true,
      },
    };
  }
}

// ---------------------------------------------------------------- entry

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: cors });
  }

  // RFC 9728 metadata — no auth needed, that is the point of discovery.
  if (req.method === "GET" && new URL(req.url).pathname.endsWith("/.well-known/oauth-protected-resource")) {
    return new Response(JSON.stringify(protectedResourceMetadata(req)), {
      status: 200,
      headers: { ...cors, "Content-Type": "application/json" },
    });
  }

  // Discovery / health — no auth needed (MCP clients probe first).
  if (req.method === "GET") {
    return new Response(
      JSON.stringify({
        name: SERVER_INFO.name,
        version: SERVER_INFO.version,
        transport: "streamable-http",
        protocol: PROTOCOL_VERSION,
        endpoints: { rpc: "POST with JSON-RPC" },
      }),
      { status: 200, headers: { ...cors, "Content-Type": "application/json" } },
    );
  }

  if (req.method !== "POST") {
    return new Response("Method not allowed", { status: 405, headers: cors });
  }

  let body: any;
  try {
    body = await req.json();
  } catch {
    return new Response(JSON.stringify({ jsonrpc: "2.0", id: null, error: { code: -32700, message: "Parse error" } }), {
      status: 400,
      headers: { ...cors, "Content-Type": "application/json" },
    });
  }

  const method = body?.method ?? "";
  const id = body?.id ?? null;

  // Stateless Streamable HTTP: each request is self-contained.
  let payload: any;
  if (method === "initialize") {
    payload = { ...handleInitialize(), id };
  } else if (method === "notifications/initialized" || method === "ping") {
    return new Response(null, { status: 202, headers: cors });
  } else if (method === "tools/list") {
    payload = { ...handleToolsList(), id };
  } else if (method === "tools/call") {
    const user = await getUser(req);
    if (!user) return unauthorized(req, id);
    payload = { ...(await handleToolsCall(user, body?.params)), id };
  } else {
    payload = {
      jsonrpc: "2.0",
      id,
      error: { code: -32601, message: `Method not found: ${method}` },
    };
  }

  return new Response(JSON.stringify(payload), {
    status: 200,
    headers: { ...cors, "Content-Type": "application/json", Accept: "application/json, text/event-stream" },
  });
});
