#!/usr/bin/env bash
# Run only against the fresh Android emulator created below, never a user's phone.
set -euo pipefail
out="$PWD/artifacts/android-smoke"
mkdir -p "$out"
package=pl.sundreamsoftware.poopclicker
apk="${1:?debug APK required}"
export ANDROID_AVD_HOME="${RUNNER_TEMP:?}/poop-clicker-avds"
mkdir -p "$ANDROID_AVD_HOME"
export ANDROID_SERIAL=emulator-5554
test -s "$apk"
adb start-server
if adb devices | grep -q "^$ANDROID_SERIAL"; then
    echo "The test serial must be unused" >&2
    exit 1
fi
echo no | avdmanager create avd --name clicker --package 'system-images;android-35;default;x86_64' --device pixel_5
"$ANDROID_HOME/emulator/emulator" -avd clicker -port 5554 -accel on -gpu swiftshader \
    -no-window -no-snapshot -no-boot-anim -no-audio -no-metrics > "$out/emulator.log" 2>&1 &
emulator_pid=$!
cleanup() {
    timeout 10 adb logcat -d -s godot:V AndroidRuntime:E > "$out/game.log" || true
    tail -30 "$out/game.log"
    tail -12 "$out/emulator.log"
    timeout 10 adb emu kill || kill "$emulator_pid" || true
}
trap cleanup EXIT
timeout 240 bash -c 'until adb shell getprop sys.boot_completed 2>/dev/null | grep -q 1; do sleep 2; done'
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell wm size 808x1680
adb install -t "$apk"
adb logcat -c
launch_game() {
    adb shell am start -W -n "$package/com.godot.game.GodotAppLauncher"
    sleep 7
    adb shell pidof "$package"
}
check_save() {
    local saved
    saved=$(adb shell run-as "$package" find files -name poop-clicker.json | tr -d '\r' | head -1)
    [[ "$saved" =~ ^files/([a-zA-Z0-9._/-]+/)?poop-clicker\.json$ ]]
    adb exec-out run-as "$package" cat "$saved" | python3 -c '
import hashlib, json, sys
doc = json.load(sys.stdin)
assert hashlib.sha256(doc["payload"].encode()).hexdigest() == doc["sha256"]
data = json.loads(doc["payload"])
print("Saved taps", data["tapCount"], "sessions", data["sessionsCount"])
assert data["tutorialFlags"]["core"] and data["tapCount"] >= 1
assert data["sessionsCount"] >= int(sys.argv[1])
' "$1"
}
launch_game
adb exec-out screencap -p > "$out/tutorial.png"
adb shell input keyevent KEYCODE_BACK
sleep 1
for i in 1 2 3; do adb shell input tap 404 700; sleep 0.4; done
sleep 3
adb exec-out screencap -p > "$out/play.png"
adb shell input keyevent KEYCODE_HOME
sleep 2
check_save 1
adb shell am force-stop "$package"
launch_game
adb exec-out screencap -p > "$out/reopened.png"
check_save 2
adb logcat -d -s godot:V AndroidRuntime:E > "$out/game.log"
if grep -Eq 'SCRIPT ERROR:|ERROR:|FATAL EXCEPTION' "$out/game.log"; then exit 1; fi
