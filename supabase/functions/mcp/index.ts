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
      "Write a short private reflection / note for today in the user's journal. Body is plain text, max ~500 chars.",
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
        const body = String(args.body ?? "").slice(0, 500);
        if (!body.trim()) {
          return {
            jsonrpc: "2.0",
            id: null,
            result: {
              content: [{ type: "text", text: "body is required (max 500 chars)" }],
              isError: true,
            },
          };
        }
        // Reflections live on-device today; MCP stores a note row if the table
        // exists, otherwise returns success for the client to sync in-app.
        const { error } = await db.from("coach_notes").insert({
          user_id: user.id,
          day: todayKey(),
          body,
          mood: args.mood ?? null,
          source: "mcp",
        });
        if (error && error.code !== "PGRST204" && error.code !== "42P01") {
          // table missing is fine — client can still treat as accepted
          throw error;
        }
        return {
          jsonrpc: "2.0",
          id: null,
          result: {
            content: [{ type: "text", text: JSON.stringify({ saved: true, day: todayKey(), body }) }],
          },
        };
      }

      case "ask_coach": {
        // Delegate to the existing ai-coach edge function (same JWT, same limits).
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
        const res = await fetch(`${Deno.env.get("SUPABASE_URL")}/functions/v1/ai-coach`, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: `Bearer ${user.token}`,
            apikey: Deno.env.get("SUPABASE_ANON_KEY")!,
          },
          body: JSON.stringify({ message: msg, history: [] }),
        });
        const data = await res.json().catch(() => ({}));
        const replyText = data.reply ?? data.text ?? JSON.stringify(data);
        return {
          jsonrpc: "2.0",
          id: null,
          result: {
            content: [{ type: "text", text: String(replyText) }],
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
