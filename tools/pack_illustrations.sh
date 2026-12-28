#!/usr/bin/env bash
# Encode only runtime textures. All high-resolution originals stay untouched.
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
script=tools/pack_illustrations.sh

# One ffmpeg process per job. Lock the input during the freshness check, so
# overlapping batches cannot publish a partially written file or redo a job.
if [[ ${1-} == --encode ]]; then
    src=$2
    name=${src##*/}
    case "$src" in
        deliverables/包装图录/packs-*.png|deliverables/包装图录/boxes-*.png)
            out="deliverables/画册/previews/${name%.png}.webp"
            long_edge=640; quality=86 ;;
        docs/design/art_sources/*/*.png)
            parent=${src%/*}
            family=${parent##*/}
            case "$family" in
                realms|chapters|stories) long_edge=1920; quality=86 ;;
                heroes|boxes) long_edge=1536; quality=88 ;;
                packs) long_edge=960; quality=86 ;;
                crests) long_edge=224; quality=90 ;;
                *) exit 2 ;;
            esac
            out="assets/illustrations/$family/${name%.png}.webp" ;;
        *) exit 2 ;;
    esac
    exec 9<"$src"
    flock -x 9
    if [[ -s "$out" && "$out" -nt "$src" && "$out" -nt "$script" ]]; then exit 0; fi
    mkdir -p -- "${out%/*}"
    tmp=$(mktemp -- "$out.XXXXXXXX")
    trap 'rm -f -- "$tmp"' EXIT
    ffmpeg -nostdin -v error -y -threads 2 -i "$src" -frames:v 1 -filter_threads 1 \
      -vf "scale=w='min(iw,$long_edge)':h='min(ih,$long_edge)':force_original_aspect_ratio=decrease:flags=lanczos" \
      -c:v libwebp -quality "$quality" -compression_level 5 -threads 2 -f webp "$tmp"
    test -s "$tmp"
    mv -- "$tmp" "$out"
    wc -c "$out"
    exit 0
fi

shopt -s nullglob
case "${1-}" in
    "") inputs=(docs/design/art_sources/{realms,chapters,boxes,packs,crests,heroes,stories}/*.png) ;;
    --previews) inputs=(deliverables/包装图录/{packs,boxes}-*.png) ;;
    *) echo "Usage: ART_JOBS=4 bash $script [--previews]" >&2; exit 2 ;;
esac
jobs=${ART_JOBS:-4}
if ! [[ "$jobs" =~ ^([1-9]|1[0-6])$ ]]; then
    echo 'ART_JOBS must be an integer from 1 to 16' >&2
    exit 2
fi
if (( ${#inputs[@]} == 0 )); then echo 'No source paintings found' >&2; exit 1; fi
printf '%s\0' "${inputs[@]}" | xargs -0 -r -P "$jobs" -n 1 bash "$script" --encode
