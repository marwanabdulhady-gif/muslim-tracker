# Signing keys

Two keys, kept apart:

| Key | Signs | Kept in |
|---|---|---|
| Test key (alias `muslimleader`, SHA-256 6103f97d…9ff6) | The test APKs people install from GitHub | Today: the Actions cache. After the move: Secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD` |
| Play upload key (alias `upload`) | Bundles uploaded to Google Play (Play then signs the app with its own key) | Secrets `PLAY_UPLOAD_KEYSTORE_BASE64`, `PLAY_UPLOAD_KEYSTORE_PASSWORD`, made when the app goes to Play |

## Why move the test key
While the repo is public, a pull request from someone else's copy runs that
copy's own workflow, and a run can restore caches of the branch it targets.
GitHub also deletes cache entries nobody used for 7 days. Secrets are never
given to pull requests from copies, and never expire. The key stays the same,
so the next APK installs over the last one.

## Steps only the owner can do (a phone browser works; "Desktop site" helps)
1. github.com → profile picture → Settings → Developer settings → Personal access tokens → Fine-grained tokens → Generate new token.
   Name it "move signing key", expiry 1 day, repository access "Only select repositories" → muslim-tracker,
   permissions → Repository → Secrets: Read and write. Generate, and copy it.
2. The muslim-tracker repo → Settings → Secrets and variables → Actions → New repository secret.
   Name `MOVE_KEY_TOKEN`, paste the token, Add secret.
3. The repo → Actions → "Build Android APK" → Run workflow → pick the branch claude/project-thread-dv6cmt →
   tick "Only move the signing key into Secrets" → Run workflow. It builds nothing. Wait for the green tick.
   The log shows only the key's fingerprint.
4. Back in Settings → Secrets and variables → Actions: `ANDROID_KEYSTORE_BASE64` and `ANDROID_KEYSTORE_PASSWORD` are now listed.
   Delete `MOVE_KEY_TOKEN` there, and delete the token in Developer settings.
5. Settings → Actions → General → "Approval for running fork pull request workflows from contributors" →
   "Require approval for all external contributors" → Save.

After the next APK builds from Secrets and installs over the last one, the old
cache entries and the twice-a-week job that keeps them alive can be removed.

## The Play upload key, later
Made once, when the app goes to Play: a new key with alias `upload`, put in the
two `PLAY_UPLOAD_` secrets the same way (a small one-off workflow can make it and
store it without showing it). Play App Signing then holds the app's real key.
Because Play signs with its own key, the Play app can't update a test APK on the
same phone: testers uninstall the test APK once before installing from Play.
