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
// the gateway so discovery works without a token). Every JSON-RPC method —
// initialize and tools/list included — requires a valid token, so an MCP
// client gets the 401 challenge that starts the OAuth flow instead of a
// misleading anonymous 200. Tools run as the signed-in user; RLS on the
// tables decides what each client can see, and per-tool scopes (TOOL_SCOPES
// below) decide which tools a scoped token may call.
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
import {
  isValidDay,
  isValidMonth,
  last7FromRows,
  scopeAllowed,
  shiftDay,
  streakFromRows,
  summarizeDay,
  tokenScopes,
  TOOL_SCOPES,
} from "./logic.ts";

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
      "Read one day's journal snapshot for the signed-in user: fard prayers done, water, Quran pages, main task. Defaults to today (UTC); pass day (YYYY-MM-DD, the user's local day) when known. Private reflections are never returned. Read-only.",
    inputSchema: {
      type: "object",
      properties: {
        day: { type: "string", description: "Day as YYYY-MM-DD (default: today UTC)" },
      },
      required: [],
    },
  },
  {
    name: "get_streak",
    description:
      "Get the current prayer streak: consecutive days with all five fard prayers, ending today (or yesterday while today is incomplete). Pass day (YYYY-MM-DD, the user's local day) when known. Read-only.",
    inputSchema: {
      type: "object",
      properties: {
        day: { type: "string", description: "Anchor day as YYYY-MM-DD (default: today UTC)" },
      },
      required: [],
    },
  },
  {
    name: "get_last7",
    description:
      "The last 7 days ending on day (default today UTC): per-day fard count and Quran pages, days logged, days with all fard. Absent days are reported as not logged. Read-only.",
    inputSchema: {
      type: "object",
      properties: {
        day: { type: "string", description: "Anchor day as YYYY-MM-DD (default: today UTC)" },
      },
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
    name: "propose_task",
    description:
      "Propose today's main task for the user to confirm in the app. Returns a muslimtracker://add-task link; it NEVER writes anything.",
    inputSchema: {
      type: "object",
      properties: {
        title: { type: "string", description: "Task title, max 120 characters" },
        note: { type: "string", description: "Optional note, max 120 characters" },
      },
      required: ["title"],
    },
  },
  {
    name: "propose_health",
    description:
      "Propose today's health numbers (steps, sleep minutes, exercise minutes) for the user to confirm in the app. Returns a muslimtracker://add-health link; it NEVER writes anything and never reads HealthKit/Health Connect.",
    inputSchema: {
      type: "object",
      properties: {
        steps: { type: "number", description: "Steps today, 0-200000" },
        sleepMinutes: { type: "number", description: "Sleep minutes, 0-1440" },
        exerciseMinutes: { type: "number", description: "Exercise minutes, 0-1440" },
      },
      required: [],
    },
  },
  {
    name: "get_access_log",
    description:
      "Read-only: the most recent MCP tool calls made for this user (tool name, ok, time). No arguments or content are ever logged.",
    inputSchema: {
      type: "object",
      properties: {
        limit: { type: "number", description: "How many rows, 1-50, default 20" },
      },
      required: [],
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
// Supabase Auth's OAuth 2.1 server currently grants only the standard
// identity scopes — custom scopes are not supported yet (Supabase docs,
// "OAuth 2.1 Flows": "Custom scopes are not currently supported"), and an
// OAuth access token otherwise has the same data access as a session token,
// distinguished only by its client_id claim for RLS. Advertising invented
// scopes here would send clients to request scopes Auth cannot grant, so
// discovery advertises only what Auth can actually issue. "email" is the
// least this resource needs (and Auth's default); "openid" is deliberately
// not challenged for, because an ID token additionally requires asymmetric
// JWT signing keys and no tool here needs one.
const IDENTITY_SCOPES = ["openid", "email", "profile", "phone"];
const RESOURCE_SCOPES = ["email"];

// Per-tool authorization, enforced in the entry point before any handler
// runs. The scope names are this resource's own vocabulary, ready for the
// day Auth can grant custom scopes (or another authorization server issues
// the token): a token carrying any of these scopes is a scoped token and
// may call only the tools its scopes cover — anything else is a 403
// insufficient_scope step-up challenge. A token carrying none of them is
// either a first-party app session or today's identity-scoped OAuth token,
// where consent is all-or-nothing; those keep working until the operator
// sets MCP_REQUIRE_TOOL_SCOPES=true, which fails closed for every token
// without the tool's scope. log_reflection maps to null: no scope grants
// it, it is unavailable through MCP by design.
const TOOL_SCOPES: Record<string, string | null> = {
  get_today_summary: "today:read",
  get_streak: "today:read",
  get_last7: "today:read",
  log_reflection: null,
  get_expenses_summary: "expenses:read",
  propose_expense: "expenses:propose",
  propose_task: "tasks:propose",
  propose_health: "health:propose",
  get_access_log: "access:read",
  ask_coach: "coach:chat",
};
const TOOL_SCOPE_VALUES = new Set(
  Object.values(TOOL_SCOPES).filter((s): s is string => s !== null),
);

function resourceUrl(req: Request) {
  const base = (Deno.env.get("SUPABASE_URL") ?? new URL(req.url).origin).replace(/\/$/, "");
  return `${base}/functions/v1/mcp`;
}

function protectedResourceMetadata(req: Request) {
  const base = (Deno.env.get("SUPABASE_URL") ?? new URL(req.url).origin).replace(/\/$/, "");
  return {
    resource: resourceUrl(req),
    authorization_servers: [`${base}/auth/v1`],
    scopes_supported: RESOURCE_SCOPES,
    bearer_methods_supported: ["header"],
    resource_name: "Korrasti (Muslim Tracker)",
  };
}

// RFC 8414 authorization-server metadata, mirrored under this function so a
// client probing the MCP URL can find Supabase Auth without hardcoding it.
// Public URLs and scopes only — no keys or secrets. This advertises the
// endpoints; it does not enable them: the OAuth 2.1 server, dynamic client
// registration (RFC 7591) and a consent screen still have to be turned on in
// the Supabase dashboard (Authentication > OAuth Server) before a client can
// actually register and connect. Supabase also serves this natively at
// /.well-known/oauth-authorization-server/auth/v1 on the project origin.
function authorizationServerMetadata(req: Request) {
  const base = (Deno.env.get("SUPABASE_URL") ?? new URL(req.url).origin).replace(/\/$/, "");
  const issuer = `${base}/auth/v1`;
  return {
    issuer,
    authorization_endpoint: `${issuer}/oauth/authorize`,
    token_endpoint: `${issuer}/oauth/token`,
    registration_endpoint: `${issuer}/oauth/clients/register`,
    jwks_uri: `${issuer}/.well-known/jwks.json`,
    userinfo_endpoint: `${issuer}/oauth/userinfo`,
    scopes_supported: IDENTITY_SCOPES,
    response_types_supported: ["code"],
    grant_types_supported: ["authorization_code", "refresh_token"],
    // S256 only: Auth also accepts "plain", but MCP clients must use S256,
    // so the mirror advertises the stricter, sufficient method.
    code_challenge_methods_supported: ["S256"],
    // Public clients (every MCP client) register with "none" + PKCE;
    // confidential clients may use either secret method Auth supports.
    token_endpoint_auth_methods_supported: ["none", "client_secret_basic", "client_secret_post"],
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
        "WWW-Authenticate": `Bearer resource_metadata="${meta}", scope="${RESOURCE_SCOPES.join(" ")}"`,
      },
    },
  );
}

// RFC 6750 §3.1: a valid token that lacks the tool's scope is a 403 with an
// insufficient_scope challenge naming the scope to step up to — not a 401,
// which would restart authentication the client already completed. The
// scope named is this resource's own vocabulary (see TOOL_SCOPES); until
// Auth can grant custom scopes, a client cannot step up by re-authorizing,
// so the JSON-RPC error says so plainly instead of looping the client.
function forbiddenScope(req: Request, id: unknown, requiredScope: string) {
  const meta = `${resourceUrl(req)}/.well-known/oauth-protected-resource`;
  return new Response(
    JSON.stringify({
      jsonrpc: "2.0",
      id,
      error: { code: -32003, message: `Insufficient scope: this tool requires ${requiredScope}` },
    }),
    {
      status: 403,
      headers: {
        ...cors,
        "Content-Type": "application/json",
        "WWW-Authenticate":
          `Bearer error="insufficient_scope", scope="${requiredScope}", resource_metadata="${meta}"`,
      },
    },
  );
}

// ---------------------------------------------------------------- auth

// Decode a JWT payload without verifying it. Only ever called on a token
// Supabase Auth has just verified via getUser below, so the claims read
// here are the verified token's own — this never trusts an unverified
// token, and authorization never reads user_metadata/app_metadata, which
// the user can edit.
function decodeJwtClaims(token: string): Record<string, unknown> | null {
  const parts = token.split(".");
  if (parts.length !== 3) return null;
  try {
    const b64 = parts[1].replace(/-/g, "+").replace(/_/g, "/");
    const padded = b64.padEnd(Math.ceil(b64.length / 4) * 4, "=");
    const json = new TextDecoder().decode(
      Uint8Array.from(atob(padded), (c) => c.charCodeAt(0)),
    );
    const claims = JSON.parse(json);
    return claims && typeof claims === "object" ? claims : null;
  } catch {
    return null;
  }
}

function claimScopes(claims: Record<string, unknown>): string[] {
  const raw = claims.scope ?? claims.scp;
  if (typeof raw === "string") return raw.split(/\s+/).filter(Boolean);
  if (Array.isArray(raw)) return raw.filter((s): s is string => typeof s === "string");
  return [];
}

async function getUser(req: Request) {
  const auth = req.headers.get("authorization") ?? "";
  const token = auth.replace(/^Bearer\s+/i, "").trim();
  if (!token) return null;
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (!supabaseUrl || !anonKey) return null; // misconfigured: fail closed, leak nothing
  const supabase = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: `Bearer ${token}` } },
  });
  const { data, error } = await supabase.auth.getUser(token);
  if (error || !data?.user) return null;

  // Token-confusion guards on top of Auth's verification. Supabase access
  // tokens carry aud "authenticated" (not this resource's URL — RFC 8707
  // audience binding is not available yet), while an OIDC ID token carries
  // aud = client_id and must never work here. Reject anything whose issuer,
  // audience, subject, role or expiry does not match this project.
  const claims = decodeJwtClaims(token);
  if (!claims) return null;
  const issuer = `${supabaseUrl.replace(/\/$/, "")}/auth/v1`;
  if (claims.iss !== issuer) return null;
  if (claims.sub !== data.user.id) return null;
  const aud = Array.isArray(claims.aud) ? claims.aud : [claims.aud];
  if (!aud.includes("authenticated") && !aud.includes(resourceUrl(req))) return null;
  if (claims.role !== undefined && claims.role !== "authenticated") return null;
  if (typeof claims.exp === "number" && claims.exp * 1000 <= Date.now()) return null;

  return {
    id: data.user.id as string,
    token,
    supabase,
    scopes: claimScopes(claims),
    // Present only on OAuth-issued tokens; first-party app sessions have none.
    clientId: typeof claims.client_id === "string" ? claims.client_id : null,
  };
}

type McpUser = NonNullable<Awaited<ReturnType<typeof getUser>>>;

// May this token call this tool? See TOOL_SCOPES for the model. Unknown
// tools and the unavailable log_reflection are not scope decisions.
function scopeAllows(user: McpUser, tool: string): boolean {
  const required = TOOL_SCOPES[tool];
  if (required === undefined || required === null) return true;
  if (user.scopes.includes(required)) return true;
  if (Deno.env.get("MCP_REQUIRE_TOOL_SCOPES") === "true") return false;
  // A scoped token (carries any tool scope) is confined to its scopes; an
  // identity-only OAuth token or first-party session is all-or-nothing
  // consent until Auth supports custom scopes or strict mode is enabled.
  return !user.scopes.some((s) => TOOL_SCOPE_VALUES.has(s));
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

async function handleToolsList(user: McpUser) {
  // A scoped token sees only the tools it may call; advertising tools that
  // will 403 invites the client to try them. Unscoped tokens see all.
  const tools = TOOLS.filter((t) => scopeAllows(user, t.name));
  return {
    jsonrpc: "2.0",
    id: null,
    result: { tools },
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

  // Advertised scopes are enforced, not just announced: a token granted
  // only today:read at consent cannot read expenses or chat as the user.
  if (!scopeAllowed(user.scopes, name)) {
    return {
      jsonrpc: "2.0",
      id: null,
      result: {
        content: [{ type: "text", text: `insufficient scope: ${name} requires ${TOOL_SCOPES[name]}` }],
        isError: true,
      },
    };
  }

  const anchorDay = () => (isValidDay(args.day) ? args.day : todayKey());

  try {
    switch (name) {
      case "get_today_summary": {
        // Real schema: daily_entries(user_id, date, content jsonb).
        const day = anchorDay();
        const { data, error } = await db
          .from("daily_entries")
          .select("date, content")
          .eq("user_id", user.id)
          .eq("date", day)
          .maybeSingle();
        if (error) throw error;
        return {
          jsonrpc: "2.0",
          id: null,
          result: {
            content: [{ type: "text", text: JSON.stringify(summarizeDay(day, data?.content), null, 2) }],
          },
        };
      }

      case "get_streak": {
        const anchor = anchorDay();
        const { data, error } = await db
          .from("daily_entries")
          .select("date, content")
          .eq("user_id", user.id)
          .lte("date", anchor)
          .order("date", { ascending: false })
          .limit(90);
        if (error) throw error;
        return {
          jsonrpc: "2.0",
          id: null,
          result: {
            content: [{ type: "text", text: JSON.stringify({ currentStreakDays: streakFromRows(data ?? [], anchor), asOf: anchor }) }],
          },
        };
      }

      case "get_last7": {
        const anchor = anchorDay();
        const { data, error } = await db
          .from("daily_entries")
          .select("date, content")
          .eq("user_id", user.id)
          .gte("date", shiftDay(anchor, -6))
          .lte("date", anchor)
          .order("date", { ascending: true });
        if (error) throw error;
        return {
          jsonrpc: "2.0",
          id: null,
          result: {
            content: [{ type: "text", text: JSON.stringify(last7FromRows(data ?? [], anchor), null, 2) }],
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
        if (monthArg && !isValidMonth(monthArg)) {
          return { jsonrpc: "2.0", id: null, result: { content: [{ type: "text", text: "month must be YYYY-MM with month 01-12" }], isError: true } };
        }
        const month = monthArg || todayKey().slice(0, 7);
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
        if (day && !isValidDay(day)) {
          return { jsonrpc: "2.0", id: null, result: { content: [{ type: "text", text: "day must be a real calendar day as YYYY-MM-DD" }], isError: true } };
        }
        if (day) params.set("day", day);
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

      case "propose_task": {
        const title = String(args.title ?? "").trim().slice(0, 120);
        if (!title) {
          return { jsonrpc: "2.0", id: null, result: { content: [{ type: "text", text: "title is required" }], isError: true } };
        }
        const params = new URLSearchParams({ title });
        const note = String(args.note ?? "").trim().slice(0, 120);
        if (note) params.set("note", note);
        return {
          jsonrpc: "2.0", id: null,
          result: { content: [{ type: "text", text: `Nothing was saved. Send the user this link; the task is set only if they open it and confirm in the app:\nmuslimtracker://add-task?${params.toString()}` }] },
        };
      }

      case "propose_health": {
        const params = new URLSearchParams();
        const put = (key: string, v: unknown, max: number) => {
          if (typeof v !== "number" || !Number.isFinite(v)) return;
          const n = Math.floor(v);
          if (n >= 0 && n <= max) params.set(key, String(n));
        };
        if (args.steps !== undefined) put("steps", args.steps, 200000);
        if (args.sleepMinutes !== undefined) put("sleep", args.sleepMinutes, 1440);
        if (args.exerciseMinutes !== undefined) put("exercise", args.exerciseMinutes, 1440);
        if (![...params.keys()].length) {
          return { jsonrpc: "2.0", id: null, result: { content: [{ type: "text", text: "give at least one of steps, sleepMinutes, exerciseMinutes within range" }], isError: true } };
        }
        return {
          jsonrpc: "2.0", id: null,
          result: { content: [{ type: "text", text: `Nothing was saved. Send the user this link; the numbers are recorded only if they open it and confirm in the app:\nmuslimtracker://add-health?${params.toString()}` }] },
        };
      }

      case "get_access_log": {
        const limit = Math.max(1, Math.min(50, Math.floor(Number(args.limit ?? 20)) || 20));
        const { data, error } = await db
          .from("mcp_access_log")
          .select("tool, ok, created_at")
          .eq("user_id", user.id)
          .order("created_at", { ascending: false })
          .limit(limit);
        if (error) throw error;
        return {
          jsonrpc: "2.0", id: null,
          result: { content: [{ type: "text", text: JSON.stringify({ calls: data ?? [] }, null, 2) }] },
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
          // Never echo the upstream error body: it can carry internals the
          // MCP client has no business seeing. Status class is enough.
          console.error(JSON.stringify({ mcp_coach_error: { status: res.status } }));
          return {
            jsonrpc: "2.0",
            id: null,
            result: {
              content: [{ type: "text", text: "Coach unavailable right now. Try again later." }],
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
        // Do not echo the caller-supplied name back: it is untrusted input
        // and reflecting it helps nobody debug a real client.
        return {
          jsonrpc: "2.0",
          id: null,
          error: { code: -32602, message: "Unknown tool" },
        };
    }
  } catch (e) {
    // Database/upstream messages can leak schema and row details; the
    // client gets a generic failure, the log gets only the error class.
    console.error(JSON.stringify({
      mcp_tool_error: { tool: TOOL_SCOPES[String(name)] !== undefined ? String(name) : "unknown", kind: e?.name ?? "Error" },
    }));
    return {
      jsonrpc: "2.0",
      id: null,
      result: {
        content: [{ type: "text", text: "Tool failed. Try again later." }],
        isError: true,
      },
    };
  }
}

// Access log: tool name (allow-listed), outcome and a fixed reason enum —
// never arguments, content, tokens or caller-supplied strings. Best-effort:
// a missing table before the migration lands must not break tool calls, and
// the insert runs as the user, so RLS still governs the row.
async function logAccess(user: McpUser, tool: string, ok: boolean, reason: string) {
  const safeTool = TOOL_SCOPES[tool] !== undefined ? tool : "unknown";
  try {
    console.log(JSON.stringify({ mcp_access: { tool: safeTool, ok, reason, at: new Date().toISOString() } }));
    await user.supabase.from("mcp_access_log").insert({ user_id: user.id, tool: safeTool, ok });
  } catch (_) { /* logging must never fail the call */ }
}

// ---------------------------------------------------------------- entry

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: cors });
  }

  // RFC 8414 metadata — no auth needed, that is the point of discovery.
  if (req.method === "GET" && new URL(req.url).pathname.endsWith("/.well-known/oauth-authorization-server")) {
    return new Response(JSON.stringify(authorizationServerMetadata(req)), {
      status: 200,
      headers: { ...cors, "Content-Type": "application/json" },
    });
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
        endpoints: {
          rpc: "POST with JSON-RPC",
          oauth_protected_resource: "/.well-known/oauth-protected-resource",
          oauth_authorization_server: "/.well-known/oauth-authorization-server",
          // RFC 7591 dynamic client registration lives on Supabase Auth,
          // never in this function: it must not mint clients or handle
          // client secrets. Same URL the RFC 8414 metadata advertises.
          oauth_registration: authorizationServerMetadata(req).registration_endpoint,
        },
      }),
      { status: 200, headers: { ...cors, "Content-Type": "application/json" } },
    );
  }

  if (req.method !== "POST") {
    return new Response("Method not allowed", { status: 405, headers: cors });
  }

  // Tool arguments are small; refuse oversized bodies before parsing them.
  const contentLength = Number(req.headers.get("content-length") ?? 0);
  if (contentLength > 65536) {
    return new Response(JSON.stringify({ jsonrpc: "2.0", id: null, error: { code: -32600, message: "Request too large" } }), {
      status: 413,
      headers: { ...cors, "Content-Type": "application/json" },
    });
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
  if (!body || typeof body !== "object" || Array.isArray(body)) {
    return new Response(JSON.stringify({ jsonrpc: "2.0", id: null, error: { code: -32600, message: "Invalid request" } }), {
      status: 400,
      headers: { ...cors, "Content-Type": "application/json" },
    });
  }

  const method = typeof body.method === "string" ? body.method : "";
  // JSON-RPC ids are strings, numbers or null; anything else is not echoed.
  const id = typeof body.id === "string" || typeof body.id === "number" ? body.id : null;

  // Every method requires a valid token — initialize included, so the first
  // response an unauthenticated client sees is the 401 OAuth challenge.
  const user = await getUser(req);
  if (!user) return unauthorized(req, id);

  // Stateless Streamable HTTP: each request is self-contained.
  let payload: any;
  if (method === "initialize") {
    payload = { ...(await handleInitialize()), id };
  } else if (method === "notifications/initialized" || method === "ping") {
    return new Response(null, { status: 202, headers: cors });
  } else if (method === "tools/list") {
    payload = { ...(await handleToolsList(user)), id };
  } else if (method === "tools/call") {
    const tool = typeof body?.params?.name === "string" ? body.params.name : "";
    if (!scopeAllows(user, tool)) {
      await logAccess(user, tool, false, "insufficient_scope");
      return forbiddenScope(req, id, TOOL_SCOPES[tool] as string);
    }
    payload = { ...(await handleToolsCall(user, body?.params)), id };
    const ok = !payload?.error && payload?.result?.isError !== true;
    const reason = ok ? "ok" : TOOL_SCOPES[tool] === undefined ? "unknown_tool" : "tool_error";
    await logAccess(user, tool, ok, reason);
  } else {
    payload = {
      jsonrpc: "2.0",
      id,
      error: { code: -32601, message: "Method not found" },
    };
  }

  return new Response(JSON.stringify(payload), {
    status: 200,
    headers: { ...cors, "Content-Type": "application/json", Accept: "application/json, text/event-stream" },
  });
});
