#!/usr/bin/env bash
# Pack the lobby controls and previews. Keep the master files out of the PCK.
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
mkdir -p assets/ui/hall

encode_hall_texture() (
    local src=$1 out="assets/ui/hall/$2.webp" filters=$3 quality=$4 tmp
    if [[ -s "$out" && "$out" -nt "$src" && "$out" -nt "$0" ]]; then exit 0; fi
    tmp=$(mktemp -- "$out.XXXXXXXX")
    trap 'rm -f -- "$tmp"' EXIT
    ffmpeg -nostdin -v error -y -threads 2 -i "$src" -frames:v 1 -filter_threads 1 \
        -vf "$filters" -c:v libwebp -quality "$quality" -compression_level 5 -f webp "$tmp"
    test -s "$tmp"
    mv -- "$tmp" "$out"
)

encode_hall_texture deliverables/执刃大厅/主按钮.png actions 'scale=1024:-1:flags=lanczos' 94
encode_hall_texture deliverables/执刃大厅/功能图标.png icons 'scale=576:-1:flags=lanczos' 95
for id in samsara rebel sanctuary mecha ronia blades genki phantom; do
    src=heroes/$id
    case "$id" in
        ronia) src=stories/nightstar ;;
        blades) src=stories/origin ;;
    esac
    encode_hall_texture "assets/illustrations/$src.webp" "$id-preview" \
        'scale=480:270:force_original_aspect_ratio=increase:flags=lanczos,crop=480:270' 83
done
