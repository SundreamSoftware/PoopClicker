#!/usr/bin/env bash
# Run from a checkout with the matching official export templates installed.
set -euo pipefail
cd "$(dirname "$0")/../.."
out="$PWD/artifacts/godot"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
[[ $# -gt 0 ]] || set -- linux windows apk aab
run_engine() {
    "$@" 2>&1 | tee "$work/output"
    if grep -Eq 'SCRIPT ERROR:|(^|[[:space:]])ERROR:' "$work/output"; then
        echo "Engine errors detected during $*" >&2
        exit 1
    fi
}
run_engine godot --headless --path godot --import
for target in "$@"; do
    case "$target" in
        linux)   preset=Linux;         ext=x86_64; args=(--export-release) ;;
        windows) preset=Windows;       ext=exe;    args=(--export-release) ;;
        apk|admob-test) preset='Android APK'; ext=apk;    args=(--export-debug) ;;
        aab)     preset='Android AAB'; ext=aab;    args=(--export-release) ;;
        *) echo "Unknown target $target" >&2; exit 2 ;;
    esac
    if [[ ( "$target" == aab || "$target" == apk ) && ! -e godot/android/build ]]; then
        args=(--install-android-build-template "${args[@]}")
    fi
    mkdir -p "$out/$target"
    file="$out/$target/PoopClicker.$ext"
    rm -f "$file"
    run_engine godot --headless --path godot "${args[@]}" "$preset" "$file"
    test -s "$file"
    case "$target" in
        linux|windows)
            test -s "$out/$target/PoopClicker.pck"
            cp godot/legal/*.txt godot/assets/fonts/OFL.txt "$out/$target/"
            if [[ "$target" == linux ]]; then
                chmod +x "$file"
                XDG_DATA_HOME="$work/data" run_engine timeout 30 "$file" --headless --quit-after 10
                tar -C "$out" -czf "$out/PoopClicker-linux.tar.gz" linux
            else
                file "$file" | grep 'PE32+'
            fi
            ;;
        apk|admob-test)
            tools="${ANDROID_HOME:?}/build-tools/36.1.0"
            "$tools/apksigner" verify "$file"
            "$tools/zipalign" -c -P 16 4 "$file"
            "$tools/aapt2" dump badging "$file" > "$work/package"
            package=pl.sundreamsoftware.poopclicker
            if [[ "$target" == admob-test ]]; then
                package+=.admobtest
                "$tools/aapt2" dump xmltree "$file" --file AndroidManifest.xml > "$work/manifest"
                grep -F 'ca-app-pub-3940256099942544~3347511713' "$work/manifest" >/dev/null
                unzip -p "$file" '*-policy.res' > "$work/policy"
                python3 - "$work/policy" <<'PYIDS'
import re
import sys
from pathlib import Path

ids = re.findall(rb'ca-app-pub-[0-9]+/[0-9]+', Path(sys.argv[1]).read_bytes())
if sorted(ids) != [b'ca-app-pub-3940256099942544/1033173712',
                   b'ca-app-pub-3940256099942544/5224354917']:
    sys.exit("AdMob test APK must contain only the two Google sample units")
PYIDS
            fi
            grep -F "package: name='$package'" "$work/package"
            "$tools/aapt2" dump permissions "$file" | grep -F 'android.permission.VIBRATE'
            unzip -tq "$file"
            ;;
        aab)
            unzip -tq "$file"
            unzip -Z1 "$file" > "$work/archive"
            grep -Fx 'base/manifest/AndroidManifest.xml' "$work/archive"
            grep -Fx 'base/lib/arm64-v8a/libgodot_android.so' "$work/archive"
            ;;
    esac
done
