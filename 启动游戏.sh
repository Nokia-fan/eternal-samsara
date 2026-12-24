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
if [[ ! -s .godot/global_script_class_cache.cfg || ! -f assets/prints/M8-100.jpg.import || ! -f assets/ui/back.png.import || ! -f assets/alternate/CB-01.png.import || ! -f assets/ui/CB-01-reference.png.import || ! -f assets/ui/M2-52-reference.png.import || assets/alternate/CB-01.png -nt .godot/prints-ready || ! -f .godot/prints-ready ]]; then
    "$engine" --headless --import --path .
    touch .godot/prints-ready
fi
exec "$engine" --path . --rendering-method gl_compatibility --resolution 1280x720 "$@"
