#!/usr/bin/env bash
# Writes the signing key from GitHub Secrets to the file given as $1, points
# android/app/build.gradle.kts at it for the next steps, and stops the build with a clear message if a secret is missing or wrong.
# Needs KEYSTORE_BASE64 and KEYSTORE_PASSWORD. Never prints either of them.
set -euo pipefail

out=$1
alias_name=muslimleader

fail() {
  rm -f "$out"
  echo "::error title=APK signing::$1 See docs/apk-signing.md."
  exit 1
}

missing=()
[ -n "${KEYSTORE_BASE64:-}" ] || missing+=(ANDROID_KEYSTORE_BASE64)
[ -n "${KEYSTORE_PASSWORD:-}" ] || missing+=(ANDROID_KEYSTORE_PASSWORD)
[ ${#missing[@]} -eq 0 ] || fail "Missing GitHub secret: ${missing[*]}."

umask 077
printf '%s' "$KEYSTORE_BASE64" | base64 --decode --ignore-garbage > "$out" 2>/dev/null \
  || fail "ANDROID_KEYSTORE_BASE64 is not valid base64."

keytool -list -keystore "$out" -storepass:env KEYSTORE_PASSWORD >/dev/null 2>&1 \
  || fail "The key does not open: ANDROID_KEYSTORE_PASSWORD is wrong, or ANDROID_KEYSTORE_BASE64 is incomplete."
keytool -list -keystore "$out" -storepass:env KEYSTORE_PASSWORD -alias "$alias_name" >/dev/null 2>&1 \
  || fail "The key file has no key named $alias_name."

{
  echo "ANDROID_KEYSTORE_PATH=$out"
  echo "ANDROID_KEYSTORE_PASSWORD=$KEYSTORE_PASSWORD"
  echo "ANDROID_KEY_ALIAS=$alias_name"
} >> "$GITHUB_ENV"
echo "Signing key loaded."
