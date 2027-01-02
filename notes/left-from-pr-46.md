# What of PR #46 is in the history but not in the app (Jan 2, 2027)

main was merged into ونس's branch at test 366 (b8f37ba). Marwan chose that our
look stays where both sides changed a file, and the app stays as test 366. So
#46's commits are kept in the history, and none of its files are in use. Each
line below can be brought back later, one at a time, if he wants it.

## Could be worth keeping
- **Coach button fixes** (300634b, 05bf98d, 0f44b25): glitches of the coach's
  button and popups that hung. Our floating guide was rebuilt since, so this
  needs checking against ours before it means anything.
- **Kid ages** (7ddb163): "nine is a person now; only ninety-nine makes no sense".
  Ours has its own ages screen; worth one look.
- **Room look keys** (be82365, 529907d): Egypt's key stays «egypt», India's is
  «ind» and not the keyword «in». Only matters if #46's atlas comes in.
- **Build failures as PR comments** (18c1462, 177b2db, ee8a56e): the codegen,
  test and APK steps post their output on a pull request. Workflow only.
- **Key refresh** (83e86b4): ours already has the same twice-a-week refresh.

## Left out, because it would change how ونس looks or what it asks for
- **The atlas** (c64bfef and the fixes after it): old houses and rooms of fifteen
  countries as pictures in assets/atlas/ (41 files), an atlas screen, and the
  coach dressed from them. ونس has its own drawn Egyptian house instead.
- **Screen time** (300634b, 27e3f9b): today's screen time from the phone's usage
  access, a card in Settings and the coach speaking of it. It adds the
  PACKAGE_USAGE_STATS permission. Our floating guide already asks after 40
  minutes on the phone in its own way.
- **Its Google sign-in button and blanket on the login cover** (826ac04 to
  11334cc): ours is the leather pocket with its own Google button. Its return
  link `com.marwanabdulhady.korrasti://login-callback/` (manifest, Info.plist,
  supabase_config) is not in the app.
- **Release on every push to main** (its build-apk.yml): a public "build-N"
  release marked latest. Our workflow builds on a push to main and publishes
  nothing; test APKs come from the test branch.
- Temporary screenshot and test workflows: added and removed within #46.

# Our pages kept off main for now (Jan 2, 2027)

GitHub may publish the docs/ folder from main as a website. So main's docs/ is
kept exactly as it was at 26f0f37, and our newer pages wait in the history at
**b8f37ba** (test 366). Putting them online is a separate question for Marwan:
- docs/privacy.html: the newer privacy policy (assistant links, your own AI key,
  voice answers made on the phone, sharing one message for spending).
- docs/oauth/consent.html: the page where an assistant such as Claude asks to
  connect to ونس. To be seen on a preview link before it goes live.
- docs/ai-assistant-mcp.md: the newer guide to connecting an assistant.
- docs/signing-keys.md: how to move the signing key into Secrets.
To bring one back: `git checkout b8f37ba -- docs/<file>`.
