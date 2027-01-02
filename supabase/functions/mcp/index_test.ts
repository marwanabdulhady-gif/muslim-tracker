// deno test --allow-env supabase/functions/mcp/index_test.ts
import { handle } from "./index.ts";

const assert = (ok: unknown, what: string) => {
  if (!ok) throw new Error(what);
};

Deno.env.set("SUPABASE_URL", "https://example.supabase.co");
Deno.env.set("SUPABASE_ANON_KEY", "anon");
Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "service");

const b64 = (o: unknown) => btoa(JSON.stringify(o)).replace(/=+$/, "").replace(/\+/g, "-").replace(/\//g, "_");
const token = (claims: Record<string, unknown>) => `${b64({ alg: "ES256" })}.${b64(claims)}.sig`;
const USER = "00000000-0000-4000-8000-00000000000a";

const calls: { fn: string; body: Record<string, unknown> }[] = [];
const CODE = "7KQ4-M2XP-9HTR", KEY = `wanas_${"ab".repeat(32)}`;
let door: unknown = { state: "waiting" };
let grant: unknown = { parts: ["worship", "tasks"], send: true, name: "Claude" };
globalThis.fetch = (async (input: string | URL | Request, init?: RequestInit) => {
  const url = String(input instanceof Request ? input.url : input);
  if (url.endsWith("/auth/v1/user")) {
    const auth = new Headers(init?.headers).get("authorization") ?? "";
    return auth.includes("bad") ? new Response("{}", { status: 401 }) : Response.json({ id: USER });
  }
  const fn = url.split("/rpc/")[1];
  const body = JSON.parse(String(init?.body ?? "{}"));
  calls.push({ fn, body });
  if (fn === "assistant_grant_parts") return Response.json(grant);
  if (fn === "assistant_knock") return Response.json(body.p_code === CODE ? { key: KEY, number: 47 } : null);
  if (fn === "assistant_key_who") return Response.json(body.p_key === KEY ? door : null);
  if (fn === "assistant_send") return Response.json([{ key: "k1", status: "received" }]);
  return Response.json([]);
}) as typeof fetch;

const rpc = (method: string, params: unknown, auth?: string) =>
  handle(new Request("https://example.supabase.co/functions/v1/mcp", {
    method: "POST",
    headers: { "Content-Type": "application/json", Accept: "application/json, text/event-stream", ...(auth ? { Authorization: `Bearer ${auth}` } : {}) },
    body: JSON.stringify({ jsonrpc: "2.0", id: 1, method, params }),
  }));
const json = async (r: Response) => {
  const t = await r.text();
  const line = t.split("\n").find((l) => l.startsWith("data:"));
  return JSON.parse(line ? line.slice(5) : t);
};

Deno.test("no token: 401 that points to the sign-in", async () => {
  const r = await rpc("tools/list", {});
  assert(r.status === 401, `status ${r.status}`);
  assert(r.headers.get("www-authenticate")?.includes("/functions/v1/mcp/.well-known/oauth-protected-resource"), "challenge");
});

Deno.test("the metadata names Supabase Auth", async () => {
  const r = await handle(new Request("https://example.supabase.co/functions/v1/mcp/.well-known/oauth-protected-resource"));
  const m = await r.json();
  assert(m.authorization_servers[0] === "https://example.supabase.co/auth/v1", "auth server");
});

Deno.test("the app's own session is not let in", async () => {
  const r = await rpc("tools/list", {}, token({ sub: USER, role: "authenticated" }));
  assert(r.status === 401, "app token refused");
});

Deno.test("a bad token is not let in", async () => {
  const r = await rpc("tools/list", {}, token({ sub: USER, client_id: "c1", bad: "bad" }).replace("sig", "bad"));
  assert(r.status === 401, "bad token refused");
});

Deno.test("an assistant with a grant sees its tools, and sends", async () => {
  const t = token({ sub: USER, client_id: "c1", role: "mcp_client" });
  const init = await rpc("initialize", { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "t", version: "1" } }, t);
  assert(init.status === 200, `init ${init.status}`);
  const list = await json(await rpc("tools/list", {}, t));
  const names = list.result.tools.map((x: { name: string }) => x.name);
  assert(names.includes("wanas_get_days") && names.includes("wanas_send") && !names.includes("wanas_get_spending"), names.join());
  calls.length = 0;
  const sent = await json(await rpc("tools/call", { name: "wanas_send", arguments: { items: [{ key: "k1", kind: "prayer", day: "2026-12-28", prayer: "asr" }] } }, t));
  assert(sent.result.content[0].text.includes("received"), JSON.stringify(sent));
  const call = calls.find((c) => c.fn === "assistant_send")!;
  assert(call.body.p_user === USER && call.body.p_client === "c1", "sent as the token's person and assistant");
});

Deno.test("without sending, no send tool", async () => {
  grant = { parts: ["worship"], send: false, name: "Claude" };
  const t = token({ sub: USER, client_id: "c1" });
  const list = await json(await rpc("tools/list", {}, t));
  const names = list.result.tools.map((x: { name: string }) => x.name);
  assert(!names.includes("wanas_send"), names.join());
});

Deno.test("an assistant the person removed is asked to sign in again", async () => {
  grant = null;
  const r = await rpc("tools/list", {}, token({ sub: USER, client_id: "c1" }));
  assert(r.status === 401, `status ${r.status}`);
});

const at = (path: string, init?: RequestInit) => handle(new Request(`https://example.supabase.co/functions/v1/mcp/${path}`, init));
const keyed = { Authorization: `Bearer ${KEY}` };

Deno.test("looking at the connect address spends no code", async () => {
  calls.length = 0;
  const r = await at(`connect?code=${CODE}`);
  assert(r.status === 200 && calls.length === 0, `status ${r.status}, ${calls.length} calls`);
});

Deno.test("the code is traded for a key and a number, as JSON or a form", async () => {
  for (const body of [JSON.stringify({ code: CODE }), `code=${CODE}`]) {
    const r = await at("connect", { method: "POST", body });
    const got = await r.json();
    assert(r.status === 200 && got.key === KEY && got.number === 47, JSON.stringify(got));
    assert(r.headers.get("cache-control") === "no-store", "never cached");
  }
});

Deno.test("a used or wrong code, and no code", async () => {
  const gone = await at("connect", { method: "POST", body: '{"code":"0000-0000-0000"}' });
  assert(gone.status === 410, `status ${gone.status}`);
  for (const body of ["", "{}", "null", '{"code":5}']) {
    const r = await at("connect", { method: "POST", body });
    assert(r.status === 400, `${body}: ${r.status}`);
  }
});

Deno.test("a key the person has not let in reads nothing", async () => {
  door = { state: "waiting" };
  calls.length = 0;
  assert((await rpc("tools/list", {}, KEY)).status === 403, "mcp");
  assert((await at("days", { headers: keyed })).status === 403, "https");
  assert(calls.every((c) => c.fn === "assistant_key_who"), "nothing was read, and it was not taken for an older link");
});

Deno.test("let in, it reads and sends over MCP and over plain HTTPS", async () => {
  door = { state: "open", user: USER, client: "key:1" };
  grant = { parts: ["worship"], send: true, name: "Muse" };
  const list = await json(await rpc("tools/list", {}, KEY));
  const names = list.result.tools.map((x: { name: string }) => x.name);
  assert(names.join() === "wanas_get_days,wanas_send", names.join());
  calls.length = 0;
  assert((await at("days?from=2027-01-01&to=2027-01-02", { headers: { "x-api-key": KEY } })).status === 200, "days, with the key in another header");
  const days = calls.find((c) => c.fn === "assistant_days_grant")!;
  assert(days.body.p_user === USER && days.body.p_client === "key:1" && days.body.p_from === "2027-01-01", JSON.stringify(days));
  assert((await at("spending?month=2027-01", { headers: keyed })).status === 200, "spending is asked of the database, which decides");
  const ok = await at("send", { method: "POST", headers: keyed, body: JSON.stringify({ items: [{ key: "k", kind: "water", day: "2027-01-02", glasses: 2 }] }) });
  assert(ok.status === 200, `send ${ok.status}`);
  assert((await at("send", { method: "POST", headers: keyed, body: '{"items":[{"kind":"mood"}]}' })).status === 400, "an unknown kind");
  assert((await at("days?from=yesterday", { headers: keyed })).status === 400, "a bad date");
});

Deno.test("closed, or no key at all", async () => {
  door = { state: "closed" };
  assert((await rpc("tools/list", {}, KEY)).status === 401, "closed");
  assert((await at("days")).status === 401, "no key");
});
