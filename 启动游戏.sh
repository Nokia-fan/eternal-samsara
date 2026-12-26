#!/usr/bin/env bash
set -eu
cd -- "$(dirname -- "$0")"
engine="$PWD/.runtime/godot-4.7"
if [[ ! -x "$engine" ]]; then
    cache="${XDG_CACHE_HOME:-$HOME/.cache}/eternal-samsara"
    mkdir -p "$cache"
    if ! cmp -s "$engine" "$cache/godot-4.7"; then
        install -m 700 "$engine" "$cache/godot-4.7"
    fi
    engine="$cache/godot-4.7"
fi
# 已经启动过的项目可能只有新版的 .import 描述，尚未导入对应的贴图和字体。
duel_assets_ready() {
    local source imported
    for source in assets/ui/back.png assets/duel/*.webp assets/duel/*.otf; do
        [[ -s "$source.import" ]] || return 1
        imported=$(sed -n 's|^path="res://\(.*\)"$|\1|p' "$source.import")
        [[ -s "$imported" ]] || return 1
        if [[ "$source" -nt "$imported" || "$source.import" -nt "$imported" ]]; then
            [[ ! "$source" -nt .godot/prints-ready && ! "$source.import" -nt .godot/prints-ready ]] || return 1
        fi
    done
}
if [[ ! -s .godot/global_script_class_cache.cfg || ! -f assets/prints/M8-100.jpg.import || ! -f assets/ui/back.png.import || ! -f assets/alternate/CB-01.png.import || ! -f assets/ui/CB-01-reference.png.import || ! -f assets/ui/M2-52-reference.png.import || assets/alternate/CB-01.png -nt .godot/prints-ready || ! -f .godot/prints-ready ]] || ! duel_assets_ready; then
    "$engine" --headless --import --path .
    touch .godot/prints-ready
fi
exec "$engine" --path . --rendering-method gl_compatibility --resolution 1280x720 "$@"
