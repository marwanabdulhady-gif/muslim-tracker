#!/usr/bin/env bash
# Stops unless ~/release-key holds local-coach's own signing key.
# When this branch's cache entry is gone, GitHub quietly hands over main's entry
# of the same name, and phones refuse an update signed with a different key.
set -euo pipefail

# SHA-256 of the certificate in every offline-coach release since local-37.
expected=6752003b758142f7cad0596f9c201032ca86bb507e61c956bac01e37ceb7708f

key=~/release-key/release.jks
if [ ! -f "$key" ]; then
  echo "::error::The signing key is not in the Actions cache. Don't replace it: an APK signed with a new key can't update the installed app."
  exit 1
fi

actual=$(KEY_PASSWORD=$(cat ~/release-key/password) keytool -exportcert -keystore "$key" \
  -alias muslimleader -storepass:env KEY_PASSWORD 2>/dev/null | sha256sum | cut -d' ' -f1) || true
if [ "$actual" != "$expected" ]; then
  echo "::error::This is not local-coach's signing key (its own cache entry is probably gone). An APK signed with it can't update the installed app."
  exit 1
fi
echo "Signing key OK"
