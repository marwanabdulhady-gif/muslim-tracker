# Where these skills came from

Copied as plain text, read in full before adding. None has scripts, hooks or network calls; the links inside are only to docs.

| Skill | Repo | Commit | License |
|---|---|---|---|
| flutter-performance | github.com/thienqo/flutter-skills | a696db8 | BSD-3-Clause |
| flutter-security | github.com/thienqo/flutter-skills | a696db8 | BSD-3-Clause |
| flutter-architecture | github.com/thienqo/flutter-skills | a696db8 | BSD-3-Clause |
| accessibility-as-code | github.com/zakariaf/flutter-skills | e073e5e | MIT |
| flutter-fix-layout-issues | github.com/flutter/agent-plugins (Flutter team) | 4525385 | BSD-3-Clause |

Notes for this app:
- ونس uses Riverpod. flutter-architecture keeps it; the Flutter team's own architecture skill wants ChangeNotifier MVVM, so it was left out.
- accessibility-as-code bans FittedBox and ellipsis on labels. The app uses FittedBox in a few titles; treat its rules as the target, and change those places one at a time with pictures first.
- No skill for battery was found. Battery checks sit under flutter-performance (background work, timers, the floating guide).
