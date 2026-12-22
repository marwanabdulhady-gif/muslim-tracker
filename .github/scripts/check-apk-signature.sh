#!/usr/bin/env bash
# Fails unless the APK ($2) is signed with the certificate in the keystore ($1).
# Needs KEYSTORE_PASSWORD. Prints only the public certificate fingerprint.
set -euo pipefail

keystore=$1
apk=$2

apksigner=$(find "$ANDROID_HOME/build-tools" -name apksigner -type f | sort -V | tail -n 1)
[ -n "$apksigner" ] || { echo "::error title=APK signing::apksigner was not found."; exit 1; }

expected=$(keytool -exportcert -keystore "$keystore" -storepass:env KEYSTORE_PASSWORD -alias muslimleader 2>/dev/null | sha256sum | cut -d' ' -f1)
report=$("$apksigner" verify --print-certs "$apk")
actual=$(sed -n 's/.*certificate SHA-256 digest: //p' <<<"$report" | sort -u)

if [ "$actual" != "$expected" ]; then
  echo "::error title=APK signing::The APK is not signed with the release key, so it would not install over the app."
  exit 1
fi
echo "APK signed with the release key. Certificate SHA-256: $actual"
