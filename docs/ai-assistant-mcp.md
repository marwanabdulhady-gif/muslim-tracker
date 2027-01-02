# AI assistants (MCP)

Lets a person open chosen parts of their journal to an AI assistant, and let it
send what they did. Settings > AI assistants.

## Three ways in

1. **One message, for any assistant** (`20270102120000_assistant_invites.sql`).
   The app makes a one-time code that lives ten minutes and writes a message with
   it. The assistant POSTs the code to `/functions/v1/mcp/connect` and gets a key
   of its own and a two-digit number. The key opens nothing until the person sees
   the same number in the app and taps to let it in. From then on it is a row in
   `assistant_grants` with client_id `key:<id>`.
   An assistant with its own box for keys can be given one there instead.
2. **Signing in from the assistant** (Claude; `20261228160000_assistant_sign_in.sql`),
   through Supabase's OAuth 2.1 server and `docs/oauth/consent.html`. The app
   opens Claude with the name and address filled in.
3. **The older secret links** (`20261226120000_assistant_links.sql`), read only.
   The app makes no new ones; those still open work until they expire.

## With a key

`Authorization: Bearer wanas_...`, over MCP at `/functions/v1/mcp`, or plain HTTPS:
`GET /mcp/days?from=&to=`, `GET /mcp/spending?month=`, `POST /mcp/send {"items":[...]}`.

403: not let in yet, or a part that is shut. 401: closed, or unused for 90 days.
410 from `/mcp/connect`: the code is wrong, used or late.

## What may leave

| Part | What leaves |
|---|---|
| worship | prayers ticked and on time, azkar, Quran pages and surah, salawat |
| tasks | main task, what they are learning |
| body | water, exercise |
| money | totals by category and day, budget; no notes |

Never returned: reflections, mood, relatives, family, settings, children's pages,
other accounts. The SQL functions pick the fields, not the Edge Function.

What an assistant sends waits in `assistant_inbox`; prayers, Quran, notes and focus
wait for the person's tap, and the rest can be taken back. 300 calls a day each.

Codes and keys are stored as hashes and must never be logged.

## Turning on a change

1. Apply the migration. 2. `supabase functions deploy mcp --no-verify-jwt`.
3. The app. In that order: the app needs the first two.

## Checking it

- `psql -v ON_ERROR_STOP=1 -f supabase/tests/assistant_invites_test.sql` (and the
  two others) on a local database with the migrations applied.
- `deno test -A supabase/functions/mcp/index_test.ts`
- `flutter test test/assistants_test.dart`
