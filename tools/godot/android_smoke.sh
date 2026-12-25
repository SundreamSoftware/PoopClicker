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
"$ANDROID_HOME/emulator/emulator" -avd clicker -port 5554 -accel on -gpu swangle \
    -no-window -no-snapshot -no-boot-anim -no-audio -no-metrics > "$out/emulator.log" 2>&1 &
emulator_pid=$!
cleanup() {
    timeout 10 adb logcat -d -s godot:V AndroidRuntime:E > "$out/game.log" || true
    tail -50 "$out/game.log"
    tail -12 "$out/emulator.log"
    timeout 10 adb emu kill || kill "$emulator_pid" || true
}
trap cleanup EXIT
timeout 240 bash -c 'until adb shell getprop sys.boot_completed 2>/dev/null | grep -q 1; do sleep 2; done'
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell wm size 808x1680
adb shell settings put secure immersive_mode_confirmations confirmed
adb install -t "$apk"
adb logcat -c
launch_game() {
    adb shell am start -W -n "$package/com.godot.game.GodotAppLauncher"
    sleep 10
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
print("Core tutorial", data["tutorialFlags"]["core"], "taps", data["tapCount"], "sessions", data["sessionsCount"])
assert data["tutorialFlags"]["core"] and data["tapCount"] == 3
assert data["sessionsCount"] >= int(sys.argv[1])
' "$1"
}
launch_game
# Some Android images cache the immersive hint at boot. Dismiss only the
# system's confirmation button if it still covers the first game screen.
adb shell uiautomator dump /sdcard/window.xml
adb exec-out cat /sdcard/window.xml > "$out/window.xml"
hint=$(python3 - "$out/window.xml" <<'PYTHON'
import re, sys, xml.etree.ElementTree as ET
for node in ET.parse(sys.argv[1]).iter("node"):
    if node.get("text", "").lower() == "got it" and node.get("package") != "pl.sundreamsoftware.poopclicker":
        x, y, right, bottom = map(int, re.findall(r"\d+", node.get("bounds")))
        print((x+right)//2, (y+bottom)//2)
        break
PYTHON
)
if [[ -n "$hint" ]]; then
    read -r hint_x hint_y <<< "$hint"
    adb shell input tap "$hint_x" "$hint_y"
    sleep 2
fi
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
# Portrait fixture above is fixed to 808x1680. Only tap navigation controls.
capture_tab() {
    adb shell input tap "$2" "$3"
    sleep 1
    adb exec-out screencap -p > "$out/$1.png"
}
for item in shop:202 boosts:337 rewards:471 collection:606 more:741 play-return:67; do
    adb shell input tap "${item#*:}" 1570
    sleep 2
    adb shell pidof "$package"
    adb exec-out screencap -p > "$out/${item%:*}.png"
    case "${item%:*}" in
        shop) capture_tab upgrades 600 302 ;;
        boosts)
            adb shell input swipe 380 1260 380 660 600
            sleep 1
            adb exec-out screencap -p > "$out/short-skips.png"
            capture_tab boost-inventory 600 400
            capture_tab chest-store 600 302
            capture_tab chest-inventory 600 400 ;;
    esac
done

# Reproduce the room chest reported on Play 100023. This throwaway emulator
# has no purchases or player data. Seed one pre-upgrade pair and reserve the
# 18 GTP row so an old decoration-only opening cannot pass by chance.
adb shell am force-stop "$package"
saved=$(adb shell run-as "$package" find files -name poop-clicker.json | tr -d '\r' | head -1)
[[ "$saved" =~ ^files/([a-zA-Z0-9._/-]+/)?poop-clicker\.json$ ]]
fixture="$RUNNER_TEMP/room-chest.json"
adb exec-out run-as "$package" cat "$saved" | python3 -c '
import hashlib, json, sys
doc = json.load(sys.stdin)
assert hashlib.sha256(doc["payload"].encode()).hexdigest() == doc["sha256"]
data = json.loads(doc["payload"])
assert not any(data["vault"]["stars"]) and not data["inventoryChests"]["regular"]
data["vault"].pop("rewardVersion", None)
data["vault"]["stars"][0] = 2
data["inventoryKeys"]["regular"] = 1
data["journey"].update(previewTier="regular", previewRoll=0)
data["settings"]["reducedMotion"] = False
doc["payload"] = json.dumps(data, separators=(",", ":"))
doc["sha256"] = hashlib.sha256(doc["payload"].encode()).hexdigest()
json.dump(doc, sys.stdout)
' > "$fixture"
adb shell -T "run-as $package sh -c 'cat > $saved'" < "$fixture"
launch_game
adb shell input tap 337 1570
sleep 2
capture_tab chest-upgrade-store 600 302
capture_tab chest-upgrade-inventory 600 400
adb shell input tap 660 570
sleep 3.3
adb exec-out screencap -p > "$out/chest-draw.png"
sleep 4
adb exec-out screencap -p > "$out/chest-result.png"
adb exec-out run-as "$package" cat "$saved" | python3 -c '
import hashlib, json, sys
before = json.loads(json.load(open(sys.argv[1]))["payload"])
doc = json.load(sys.stdin)
assert hashlib.sha256(doc["payload"].encode()).hexdigest() == doc["sha256"]
data = json.loads(doc["payload"])
assert data["vault"]["spent"]["regular"] == 1 and not data["vault"]["owned"]
assert data["inventoryKeys"]["regular"] == 0 and not data["journey"]["previewTier"]
assert data["gtp"] == before["gtp"] + 18
print("Room chest migrated, spent one key and received 18 GTP")
' "$fixture"

adb logcat -d -s godot:V AndroidRuntime:E > "$out/game.log"
if grep -Eq 'SCRIPT ERROR:|ERROR:|FATAL EXCEPTION' "$out/game.log"; then exit 1; fi
