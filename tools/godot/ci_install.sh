#!/usr/bin/env bash
# Linux x86_64 runner only. Published SHA-512 digests for the pinned Godot build.
set -euo pipefail
cd "${RUNNER_TEMP:?}"
base=https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable
fetch() {
    local file="Godot_v4.7.2-stable_$1"
    curl --fail --location --silent --show-error --retry 3 "$base/$file" --output "$file"
    echo "$2  $file" | sha512sum -c -
}
case "${1:?expected editor or templates}" in
    editor)
        fetch linux.x86_64.zip 9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65
        mkdir -p bin
        unzip -p Godot_v4.7.2-stable_linux.x86_64.zip Godot_v4.7.2-stable_linux.x86_64 > bin/godot
        chmod +x bin/godot
        bin/godot --version
        echo "$PWD/bin" >> "$GITHUB_PATH"
        ;;
    templates)
        fetch export_templates.tpz ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079
        dir="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.7.2.stable"
        mkdir -p "$dir"
        unzip -joq Godot_v4.7.2-stable_export_templates.tpz -d "$dir" \
            'templates/windows_release_x86_64*.exe' 'templates/linux_release.x86_64' \
            'templates/android_source.zip' 'templates/version.txt'
        ;;
    *) exit 2 ;;
esac
