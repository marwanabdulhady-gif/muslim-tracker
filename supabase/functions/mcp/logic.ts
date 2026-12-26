// Pure logic for the MCP function: scope enforcement, calendar-day
// validation, and shaping daily_entries rows into tool results.
//
// Kept free of Deno/Supabase imports so it can be unit-tested anywhere
// (logic.test.ts). The table shape it understands is the real one:
// daily_entries(user_id, date text, content jsonb) where content is the
// app's DailyEntry JSON (prayerStatus: {fajr: {fard: bool, ...}, ...}).
// The private `reflection` field inside content is never read here.

export const FARD_PRAYERS = ["fajr", "dhuhr", "asr", "maghrib", "isha"];

// Every tool that touches user data names the one scope it needs.
// log_reflection is absent on purpose: it always refuses, reads nothing.
export const TOOL_SCOPES: Record<string, string> = {
  get_today_summary: "today:read",
  get_streak: "today:read",
  get_last7: "today:read",
  get_access_log: "today:read",
  get_expenses_summary: "expenses:read",
  propose_expense: "expenses:propose",
  propose_task: "tasks:propose",
  propose_health: "health:propose",
  ask_coach: "coach:chat",
};

// Scopes carried by an already-verified JWT, or null when the token has
// no scope claim at all. Null is today's normal app-session token (the
// OAuth server is still off); a token that does carry scopes — the
// one-tap OAuth consent flow — is held to exactly those scopes, so
// consenting to "today:read" can never read expenses or chat as the user.
// Callers must verify the token first (getUser does); this only decodes.
export function tokenScopes(token: string): string[] | null {
  const parts = token.split(".");
  if (parts.length !== 3) return [];
  let payload: Record<string, unknown>;
  try {
    const b64 = parts[1].replace(/-/g, "+").replace(/_/g, "/");
    payload = JSON.parse(atob(b64.padEnd(Math.ceil(b64.length / 4) * 4, "=")));
  } catch {
    return [];
  }
  const raw = payload.scope ?? payload.scp;
  if (raw === undefined || raw === null) return null;
  if (typeof raw === "string") return raw.split(/\s+/).filter(Boolean);
  if (Array.isArray(raw)) return raw.filter((s) => typeof s === "string");
  return [];
}

export function scopeAllowed(scopes: string[] | null, tool: string): boolean {
  const needed = TOOL_SCOPES[tool];
  if (!needed) return true; // unknown/refusing tools are handled by the switch
  if (scopes === null) return true; // legacy app-session token, no scope claim
  return scopes.includes(needed);
}

// A yyyy-MM-dd string that is also a real calendar day (2026-02-30 is not).
export function isValidDay(day: unknown): day is string {
  if (typeof day !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(day)) return false;
  const d = new Date(`${day}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === day;
}

export function isValidMonth(month: unknown): month is string {
  return typeof month === "string" && /^\d{4}-(0[1-9]|1[0-2])$/.test(month);
}

export function shiftDay(day: string, delta: number): string {
  const d = new Date(`${day}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + delta);
  return d.toISOString().slice(0, 10);
}

type DayContent = Record<string, any> | null | undefined;

export function fardDone(content: DayContent): Record<string, boolean> {
  const status = (content?.prayerStatus ?? {}) as Record<string, any>;
  const out: Record<string, boolean> = {};
  for (const p of FARD_PRAYERS) out[p] = status[p]?.fard === true;
  return out;
}

export function allFardDone(content: DayContent): boolean {
  const done = fardDone(content);
  return FARD_PRAYERS.every((p) => done[p]);
}

// Minimum-necessary summary of one day. No reflection, no family-tie
// name, no defaulted mood: absent data stays absent, not zero-filled.
export function summarizeDay(day: string, content: DayContent) {
  if (!content || typeof content !== "object") return { day, logged: false };
  const prayers = fardDone(content);
  return {
    day,
    logged: true,
    prayers,
    fardDone: FARD_PRAYERS.filter((p) => prayers[p]).length,
    waterIntake: typeof content.waterIntake === "number" ? content.waterIntake : null,
    quranPages: typeof content.quranPages === "number" ? content.quranPages : null,
    mainTask: typeof content.mainTask === "string" ? content.mainTask : "",
    mainTaskCompleted: content.mainTaskCompleted === true,
  };
}

export interface DayRow {
  date: string;
  content: DayContent;
}

// Consecutive all-fard days ending today, or yesterday if today is not
// complete yet (the day is still running). A missing row breaks the
// streak — gaps are not skipped.
export function streakFromRows(rows: DayRow[], today: string): number {
  const byDay = new Map(rows.map((r) => [r.date, r.content]));
  let cursor = allFardDone(byDay.get(today)) ? today : shiftDay(today, -1);
  let streak = 0;
  while (allFardDone(byDay.get(cursor))) {
    streak++;
    cursor = shiftDay(cursor, -1);
  }
  return streak;
}

export function last7FromRows(rows: DayRow[], anchor: string) {
  const byDay = new Map(rows.map((r) => [r.date, r.content]));
  const days = [];
  for (let i = 6; i >= 0; i--) {
    const day = shiftDay(anchor, -i);
    const content = byDay.get(day);
    if (!content) {
      days.push({ day, logged: false });
    } else {
      const prayers = fardDone(content);
      days.push({
        day,
        logged: true,
        fardDone: FARD_PRAYERS.filter((p) => prayers[p]).length,
        quranPages: typeof content.quranPages === "number" ? content.quranPages : null,
      });
    }
  }
  return {
    from: shiftDay(anchor, -6),
    to: anchor,
    daysLogged: days.filter((d) => d.logged).length,
    daysWithAllFard: days.filter((d) => d.logged && d.fardDone === 5).length,
    days,
  };
}
