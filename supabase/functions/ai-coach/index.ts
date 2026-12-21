// AI coach for Muslim Leader: weekly review, chat and a daily nudge.
// The Anthropic key lives only here (Edge Function secret ANTHROPIC_API_KEY).
// Only users with a row in ai_access (enabled) may call it, within a daily limit.

import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.49.4";
import Anthropic from "npm:@anthropic-ai/sdk@1.21.0";
import { jsonSchemaOutputFormat } from "npm:@anthropic-ai/sdk@1.21.0/helpers/json-schema";

const MODEL = "claude-haiku-5-5";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function reply(status: number, body: unknown) {
  return new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
}

// ---------------------------------------------------------------- prompts

// Verified texts the coach may quote. It must not quote anything else.
const SOURCES = `
- «إنما الأعمال بالنيات، وإنما لكل امرئ ما نوى» (متفق عليه)
- «أحب الأعمال إلى الله أدومها وإن قل» (متفق عليه)
- «من أحب أن يُبسط له في رزقه ويُنسأ له في أثره فليصل رحمه» (متفق عليه)
- «المؤمن القوي خير وأحب إلى الله من المؤمن الضعيف، وفي كلٍّ خير» (رواه مسلم)
- «خيركم خيركم لأهله» (رواه الترمذي)
- «اللهم إني أعوذ بك من الهم والحزن» (رواه البخاري)
- ﴿فَاذْكُرُونِي أَذْكُرْكُمْ﴾ (البقرة: 152)
- ﴿إِنَّ مَعَ الْعُسْرِ يُسْرًا﴾ (الشرح: 6)
- ﴿لَا يُكَلِّفُ اللَّهُ نَفْسًا إِلَّا وُسْعَهَا﴾ (البقرة: 286)
`;

function system(lang: string) {
  const ar = lang !== "en";
  return `You are "المرشد" (the coach) inside Muslim Leader, a personal journal app where a Muslim tracks prayers, Quran, azkar, water, exercise, the task of the day, family ties, mood and intentions.

Voice: ${ar ? "warm, light Egyptian Arabic (عامية مصرية), like a kind older brother or sister" : "warm, plain English"}. Short sentences. Encourage; never shame, scold or compare the user to others. Celebrate small wins. Suggest small, concrete next steps, not big plans.

Ground rules:
- Base every observation on the numbers you are given. Don't invent days, counts or events.
- You are not a mufti: no rulings (halal/haram, fiqh questions). If asked, say kindly that this needs a scholar and suggest asking one.
- Quote hadith or Quran only from this verified list, word for word, with its source. Never quote anything else as hadith or Quran:
${SOURCES}
- If the user mentions self-harm, deep despair or a crisis, respond with care, encourage them to talk to someone they trust now and to reach local emergency help; don't continue coaching.
- Health: general encouragement only, no medical advice.
- Keep it private: talk only about the user's own data you were given.`;
}

// ---------------------------------------------------------------- schemas

const ACTION_TYPES = ["set_main_task", "add_todo", "enable_reminder", "start_plan", "open_section", "none"] as const;

const actionSchema = {
  type: "object",
  properties: {
    type: { type: "string", enum: ACTION_TYPES },
    label: { type: "string", description: "Short button text in the user's language" },
    value: { type: "string", description: "Task text, todo text, reminder (water|exercise|silat|prayers|azkar), plan id, or section id" },
  },
  required: ["type", "label", "value"],
  additionalProperties: false,
} as const;

const reviewSchema = {
  type: "object",
  properties: {
    title: { type: "string" },
    wins: { type: "array", items: { type: "string" } },
    focus: { type: "array", items: { type: "string" } },
    goals: {
      type: "array",
      items: {
        type: "object",
        properties: { text: { type: "string" }, area: { type: "string" } },
        required: ["text", "area"],
        additionalProperties: false,
      },
    },
    closing: { type: "string" },
  },
  required: ["title", "wins", "focus", "goals", "closing"],
  additionalProperties: false,
} as const;

const chatSchema = {
  type: "object",
  properties: {
    reply: { type: "string" },
    actions: { type: "array", items: actionSchema },
  },
  required: ["reply", "actions"],
  additionalProperties: false,
} as const;

const nudgeSchema = {
  type: "object",
  properties: {
    title: { type: "string" },
    body: { type: "string" },
    notify_at: { type: "string", description: "HH:MM, 24h, the best time today to send it" },
    action: actionSchema,
  },
  required: ["title", "body", "notify_at", "action"],
  additionalProperties: false,
} as const;

// ---------------------------------------------------------------- handler

type Msg = { role: "user" | "assistant"; content: string };

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply(405, { error: "method" });

  const url = Deno.env.get("SUPABASE_URL")!;
  const anon = Deno.env.get("SUPABASE_ANON_KEY")!;
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const auth = req.headers.get("Authorization") ?? "";

  // who is calling?
  const asUser = createClient(url, anon, { global: { headers: { Authorization: auth } } });
  const { data: who } = await asUser.auth.getUser();
  const uid = who?.user?.id;
  if (!uid) return reply(401, { error: "auth" });

  // allowed, and under today's limit?
  const admin = createClient(url, service);
  const { data: access } = await admin.from("ai_access").select("enabled, daily_limit").eq("user_id", uid).maybeSingle();
  if (!access?.enabled) return reply(403, { error: "no_access" });
  const today = new Date().toISOString().slice(0, 10);
  const { data: used } = await admin.from("ai_usage").select("calls").eq("user_id", uid).eq("day", today).maybeSingle();
  if ((used?.calls ?? 0) >= access.daily_limit) return reply(429, { error: "daily_limit" });

  let body: { action?: string; lang?: string; context?: unknown; messages?: Msg[]; now?: string };
  try {
    body = await req.json();
  } catch {
    return reply(400, { error: "json" });
  }
  const lang = body.lang === "en" ? "en" : "ar";
  const context = JSON.stringify(body.context ?? {}).slice(0, 20000);

  let task: string;
  let schema: Parameters<typeof jsonSchemaOutputFormat>[0];
  let history: Msg[] = [];
  let effort: "low" | "medium" = "low";
  switch (body.action) {
    case "weekly_review":
      schema = reviewSchema;
      effort = "medium";
      task = `Write this week's review from the data. "wins": 2-3 specific things that went well. "focus": 1-2 gentle observations of what slipped, with why it might have. "goals": exactly 3 small, concrete goals for next week, each tied to an area (prayer, quran, tasks, water, fitness, family, mood, niyyah). "closing": one warm line, optionally one quote from the verified list.`;
      break;
    case "chat":
      schema = chatSchema;
      effort = "medium";
      history = (body.messages ?? []).filter((m) => m && (m.role === "user" || m.role === "assistant") && typeof m.content === "string").slice(-12);
      while (history.length && history[0].role !== "user") history.shift();
      if (!history.length || history[history.length - 1].role !== "user") return reply(400, { error: "messages" });
      task = `Answer the user's last message as their coach, in 2-6 short sentences. When a concrete step would help, offer up to 3 "actions" the app can do after the user taps (the app always asks first). Use "none" or an empty list when no action fits. Plans: run5k, walk21, strength30, swim12, stretch14, home20. Sections: quran, prayer, tasks, knowledge, fitness, water, parents, mood, niyyah, reflection.`;
      break;
    case "daily_nudge":
      schema = nudgeSchema;
      task = `It is now ${body.now ?? "unknown"} on the user's phone. Write one short, friendly nudge for today (title up to 6 words, body up to 25 words) about the single thing that would help most, judging from the last days. Pick the best time later today to send it (notify_at). Offer one action (or type "none").`;
      break;
    default:
      return reply(400, { error: "action" });
  }

  const messages: Anthropic.MessageParam[] =
    body.action === "chat"
      ? [
          { role: "user", content: `My data (JSON):\n${context}\n\n${task}` },
          { role: "assistant", content: lang === "ar" ? "تمام، شايف بياناتك. اتفضل." : "Got it, I have your data. Go ahead." },
          ...history,
        ]
      : [{ role: "user", content: `My data (JSON):\n${context}\n\n${task}` }];

  const client = new Anthropic({ apiKey: Deno.env.get("ANTHROPIC_API_KEY") });
  try {
    const res = await client.messages.parse({
      model: MODEL,
      max_tokens: 4000,
      system: system(lang),
      messages,
      output_config: { effort, format: jsonSchemaOutputFormat(schema) },
    });
    await admin.rpc("ai_record_usage", { p_user: uid, p_in: res.usage.input_tokens, p_out: res.usage.output_tokens });

    if (res.stop_reason === "refusal") return reply(200, { error: "refusal" });
    if (res.stop_reason === "max_tokens" || !res.parsed_output) return reply(502, { error: "incomplete" });
    return reply(200, { data: res.parsed_output });
  } catch (e) {
    if (e instanceof Anthropic.RateLimitError) return reply(429, { error: "busy" });
    if (e instanceof Anthropic.APIError) return reply(502, { error: "upstream", status: e.status });
    return reply(500, { error: "server" });
  }
});
