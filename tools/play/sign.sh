#!/usr/bin/env bash
set -euo pipefail
umask 077
bundle=artifacts/godot/aab/PoopClicker.aab
work=$(mktemp -d "$RUNNER_TEMP/sign.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
[[ -n "$UPLOAD_STORE_PASSWORD" && -n "$UPLOAD_KEY_PASSWORD" && -n "$UPLOAD_ALIAS" && "$UPLOAD_ALIAS" != -* ]]
printf '%s' "$UPLOAD_STORE_B64" | base64 --decode > "$work/upload"
unset UPLOAD_STORE_B64
if ! jarsigner -keystore "$work/upload" -storepass:env UPLOAD_STORE_PASSWORD \
  -keypass:env UPLOAD_KEY_PASSWORD -signedjar "$work/game.aab" "$bundle" "$UPLOAD_ALIAS" > "$work/result" 2>&1; then
    echo 'Upload signing failed' >&2
    exit 1
fi
unset UPLOAD_STORE_PASSWORD UPLOAD_KEY_PASSWORD UPLOAD_ALIAS
jarsigner -verify "$work/game.aab" > "$work/result" 2>&1
java tools/play/VerifySignature.java "$work/game.aab"
mv "$work/game.aab" "$bundle"
