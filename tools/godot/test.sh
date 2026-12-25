#!/usr/bin/env bash
# Install GUT as a development-only dependency. Keep the game runnable without it.
set -euo pipefail
cd "$(dirname "$0")/../.."
root=$PWD
out="$root/artifacts/godot/test"
mkdir -p "$out" godot/addons/poop_tests
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
pin=aeb5d4f3f7f0a6c9b5e178876d6c99b791fda605
if [[ ! -e godot/addons/gut ]]; then
    git clone --quiet --depth 1 --branch v9.7.1 https://github.com/bitwes/Gut.git "$work/gut"
    [[ "$(git -C "$work/gut" rev-parse HEAD)" == "$pin" ]]
    cp -R "$work/gut/addons/gut" godot/addons/
    echo "$pin" > godot/addons/gut/.pin
elif [[ "$(cat godot/addons/gut/.pin 2>/dev/null || true)" != "$pin" ]]; then
    echo "Another copy of GUT is present. Move it out of godot/addons before testing." >&2
    exit 1
fi
cp tools/godot/test_migration.gd godot/addons/poop_tests/
cd godot
# Isolate user:// so tests cannot change a developer's personal saves.
export XDG_DATA_HOME="$work/data"
run_engine() {
    godot --headless "$@" 2>&1 | tee "$work/output"
    if grep -Eq 'SCRIPT ERROR:|(^|[[:space:]])ERROR:' "$work/output"; then
        echo "Engine errors detected during $*" >&2
        exit 1
    fi
}
run_engine --import
while IFS= read -r -d '' script; do
    run_engine --check-only --script "$script"
done < <(find . \
        \( -path './.godot' -o -path './addons' -o -path './android' \) -prune \
        -o -name '*.gd' -print0)
rm -f "$out/gut.xml"
run_engine --script addons/gut/gut_cmdln.gd -gdir=res://addons/poop_tests \
    -gexit -gjunit_xml_file="$out/gut.xml"
# Fail closed even if a test loader or the engine exits 0 without running tests.
python3 - "$out/gut.xml" <<'PY'
import sys
import xml.etree.ElementTree as ET

tests = ET.parse(sys.argv[1]).findall(".//testcase")
expected = {"test_" + name for name in ("economy", "persistence", "progression", "platform", "session", "panels")}
if {t.get("name") for t in tests} != expected or any(
    t.find(e) is not None for t in tests for e in ("error", "failure", "skipped")
):
    sys.exit("GUT did not report all expected suites as successful")
PY
run_engine --script tests/ui_smoke.gd
run_engine --script tests/presentation.gd
run_engine --script tests/interaction.gd
run_engine --script tests/reward_motion.gd
run_engine --fixed-fps 60 --script tests/interstitial.gd
run_engine --script tests/event_field.gd
run_engine --script tests/audio.gd
run_engine --script tests/panel_ux.gd
run_engine --fixed-fps 60 --script tests/wallet_layout.gd
run_engine --script tests/wardrobe.gd
run_engine --script tests/portrait_edges.gd
run_engine --fixed-fps 60 --script tests/purchase_stability.gd
run_engine --fixed-fps 60 --script tests/facial_motion.gd
run_engine --script tests/wardrobe_policy.gd
run_engine --fixed-fps 60 --script tests/wardrobe_cps.gd
run_engine --fixed-fps 60 --script tests/wardrobe_ui.gd
run_engine --script tests/flush_curve.gd
run_engine --script tests/expansion.gd
run_engine --fixed-fps 60 --script tests/retention.gd
run_engine --fixed-fps 60 --script tests/cloud_sync.gd
run_engine --fixed-fps 24 --script tests/journey_display.gd
run_engine --script tests/room_campaign.gd
run_engine --script tests/vault.gd
run_engine --script tests/room_decor.gd
run_engine --fixed-fps 60 --script tests/campaign_ui.gd
run_engine --script tests/gtp_balance.gd
run_engine --script tests/skin_perks.gd
run_engine --script tests/perk_income.gd
run_engine --fixed-fps 60 --script tests/skin_ui.gd
run_engine --script tests/era_save.gd
run_engine --script tests/era_balance.gd
run_engine --fixed-fps 30 --script tests/era_interface.gd
run_engine --fixed-fps 30 --script tests/era_campaign.gd
