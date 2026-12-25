// Unit tests for the MCP pure logic. Runs under Node's test runner
// (node --test logic.test.ts) and Deno's node-compat layer alike.
import { test } from "node:test";
import assert from "node:assert/strict";
import {
  isValidDay,
  isValidMonth,
  last7FromRows,
  scopeAllowed,
  streakFromRows,
  summarizeDay,
  tokenScopes,
} from "./logic.ts";

function jwt(payload: Record<string, unknown>): string {
  const enc = (o: unknown) =>
    Buffer.from(JSON.stringify(o)).toString("base64url");
  return `${enc({ alg: "HS256" })}.${enc(payload)}.sig`;
}

const fullDay = {
  prayerStatus: Object.fromEntries(
    ["fajr", "dhuhr", "asr", "maghrib", "isha"].map((p) => [p, { fard: true }]),
  ),
  waterIntake: 6,
  quranPages: 4,
  mainTask: "مراجعة",
  mainTaskCompleted: false,
  reflection: "private — must never surface",
  familyTiesName: "private too",
};

test("a scoped token is held to its scopes; a session token is not", () => {
  const scoped = tokenScopes(jwt({ sub: "u", scope: "today:read" }));
  assert.deepEqual(scoped, ["today:read"]);
  assert.equal(scopeAllowed(scoped, "get_today_summary"), true);
  assert.equal(scopeAllowed(scoped, "get_expenses_summary"), false);
  assert.equal(scopeAllowed(scoped, "ask_coach"), false);
  assert.equal(scopeAllowed(scoped, "propose_expense"), false);

  const arrayClaim = tokenScopes(jwt({ sub: "u", scp: ["expenses:propose"] }));
  assert.equal(scopeAllowed(arrayClaim, "propose_expense"), true);
  assert.equal(scopeAllowed(arrayClaim, "get_expenses_summary"), false);

  // No scope claim = today's app-session token; malformed = no scopes.
  assert.equal(tokenScopes(jwt({ sub: "u", role: "authenticated" })), null);
  assert.equal(scopeAllowed(null, "get_expenses_summary"), true);
  assert.deepEqual(tokenScopes("not-a-jwt"), []);
  assert.equal(scopeAllowed([], "get_today_summary"), false);
  // log_reflection needs no scope because it always refuses.
  assert.equal(scopeAllowed([], "log_reflection"), true);
});

test("calendar validation rejects regex-shaped non-days", () => {
  assert.equal(isValidDay("2024-02-29"), true);
  assert.equal(isValidDay("2026-02-30"), false);
  assert.equal(isValidDay("2026-13-01"), false);
  assert.equal(isValidDay("tomorrow"), false);
  assert.equal(isValidMonth("2026-12"), true);
  assert.equal(isValidMonth("2026-13"), false);
});

test("summary shapes the real content and never leaks the reflection", () => {
  const s = summarizeDay("2026-12-25", fullDay) as Record<string, unknown>;
  assert.equal(s.logged, true);
  assert.equal(s.fardDone, 5);
  assert.equal(s.waterIntake, 6);
  assert.equal(s.mainTask, "مراجعة");
  assert.equal("reflection" in s, false);
  assert.equal("familyTiesName" in s, false);
  assert.deepEqual(summarizeDay("2026-12-25", null), {
    day: "2026-12-25",
    logged: false,
  });
});

test("streak counts consecutive complete days and breaks on gaps", () => {
  const rows = [
    { date: "2026-12-25", content: fullDay },
    { date: "2026-12-24", content: fullDay },
    // 2026-12-23 missing: gap breaks the streak
    { date: "2026-12-22", content: fullDay },
  ];
  assert.equal(streakFromRows(rows, "2026-12-25"), 2);
  // Today incomplete yet: streak still counts through yesterday.
  const partial = { prayerStatus: { fajr: { fard: true } } };
  assert.equal(
    streakFromRows(
      [{ date: "2026-12-25", content: partial }, ...rows.slice(1)],
      "2026-12-25",
    ),
    1,
  );
  // An empty content object is not a complete day.
  assert.equal(streakFromRows([{ date: "2026-12-25", content: {} }], "2026-12-25"), 0);
});

test("last7 reports logged days honestly, absent days included", () => {
  const out = last7FromRows(
    [{ date: "2026-12-25", content: fullDay }],
    "2026-12-25",
  );
  assert.equal(out.from, "2026-12-19");
  assert.equal(out.daysLogged, 1);
  assert.equal(out.daysWithAllFard, 1);
  assert.equal(out.days.length, 7);
  assert.deepEqual(out.days[0], { day: "2026-12-19", logged: false });
});
