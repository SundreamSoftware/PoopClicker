#!/usr/bin/env bash
# Run the two access tests on a disposable copy of a Linux release export.
# The release template ignores --script. Load the external tests through
# a test-only entry scene, as in the Windows desktop smoke test.
set -euo pipefail
cd "$(dirname "$0")/../.."
src=${1:-artifacts/godot/linux/PoopClicker.x86_64}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp "$src" "$work/check.x86_64"
cp "${src%.x86_64}.pck" "$work/check.pck"
export XDG_DATA_HOME="$work/data"
cat > "$work/override.cfg" <<EOF
[application]
config/name="PoopClicker-Test"
run/main_scene="$work/test.tscn"
EOF
cat > "$work/test.tscn" <<EOF
[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="$work/run.gd" id="1"]
[node name="WardrobeTest" type="Node"]
script = ExtResource("1")
EOF
args=(--headless)
if [[ -n "${CAPTURE_DIR:-}" ]]; then
    mkdir -p "$CAPTURE_DIR"
    args=(--audio-driver Dummy -- --capture "$(realpath "$CAPTURE_DIR")")
fi
for test in policy ui; do
    cat > "$work/run.gd" <<EOF
extends Node
func _ready() -> void:
    var tree := get_tree()
    tree.set_script(load("$PWD/godot/tests/wardrobe_${test}.gd"))
    tree.call_deferred("_initialize")
EOF
    "$work/check.x86_64" --fixed-fps 60 --quit-after 1500 "${args[@]}" 2>&1 | tee "$work/output"
    if grep -Eq 'SCRIPT ERROR:|(^|[[:space:]])ERROR:' "$work/output"; then exit 1; fi
    if [[ "$test" == policy ]]; then
        grep -Eq '^Wardrobe policy debug=false: [1-9][0-9]* checks, 0 failures' "$work/output"
    else
        grep -Eq '^Wardrobe UI: [1-9][0-9]* checks, 0 failures' "$work/output"
    fi
done
