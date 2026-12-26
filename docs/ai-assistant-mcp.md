# AI assistants (MCP)

Lets a user open chosen parts of their journal, read-only, to an assistant that
supports MCP (Claude, ChatGPT and others).

## How it works

1. In the app, Settings > AI assistants, the user picks an assistant and ticks
   what it may see. Nothing is ticked for them.
2. `create_assistant_link` makes a random secret and stores only its hash. The
   app shows the address once: `<project>/functions/v1/mcp/<secret>`.
3. The user pastes it into the assistant as a custom connector with no sign-in.
4. The `mcp` Edge Function speaks MCP; the `assistant_*` SQL functions check
   the secret and return only the fields of the open parts.

| Part | Tool | What leaves |
|---|---|---|
| worship | `korrasti_get_days` | prayers ticked and on time, azkar, Quran pages and surah, salawat |
| tasks | `korrasti_get_days` | main task, what they are learning |
| body | `korrasti_get_days` | water, exercise |
| money | `korrasti_get_spending` | totals by category and day, budget; no notes |

Never returned: reflections, mood, relatives, family, settings, children's
pages, other accounts. To share a new field, add it in the migration and in
`supabase/tests/assistant_links_test.sql`.

## Why a secret link and not Supabase's OAuth server

A Supabase OAuth token opens the whole data API as the user, not just this
server, and its scopes don't limit tables, so every table would need policies
for it. It also needs a hosted consent page. A link opens four parts, read-only,
and nothing else.

The cost: whoever has the link can read those parts until it is closed, and the
address can appear in request logs. So it expires after 90 days, allows 300
reads a day, can be closed at once in the app, and each user can have 5. Move
to OAuth before offering this to the public.

## Turning it on

1. Apply `supabase/migrations/20261226120000_assistant_links.sql`.
2. `supabase functions deploy mcp --no-verify-jwt`

## Checking it

- `psql -v ON_ERROR_STOP=1 -f supabase/tests/assistant_links_test.sql` on a
  local database with the migrations applied.
- `flutter test test/assistants_test.dart`
