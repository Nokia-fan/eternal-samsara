#!/usr/bin/env bash
# Render a silent, chaptered MP4 from the same Godot controls used by players.
set -euo pipefail
umask 077
cd -- "$(dirname -- "$0")/.."
engine=${GODOT:-"$HOME/.cache/eternal-samsara/godot-4.7"}
out=${1:-"$PWD/deliverables/动效预览.mp4"}
[[ "$out" == *.mp4 && -x "$engine" ]] || { echo "Expected a .mp4 path and a runnable Godot 4.7 binary." >&2; exit 2; }
mkdir -p -- "$(dirname -- "$out")"
work=$(mktemp -d -- "$(realpath -- "$(dirname -- "$out")")/.tour-XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export XDG_DATA_HOME="$work/profile" EW_TOUR_HOME="$work/profile" LANG=zh_CN.UTF-8
mkdir "$XDG_DATA_HOME"
touch "$XDG_DATA_HOME/.tour-profile"
if ! timeout 600 xvfb-run -a -s '-screen 0 1920x1080x24' "$engine" --path . \
    --audio-driver Dummy --rendering-method gl_compatibility --resolution 1920x1080 \
    --fixed-fps 30 --disable-vsync --write-movie "$work/frames.avi" \
    --script tools/render_ui_tour.gd >"$work/render.log" 2>&1 || grep -q 'ERROR:' "$work/render.log"; then
    tail -20 "$work/render.log" >&2
    exit 1
fi
frames=$(ffprobe -v error -select_streams v:0 -show_entries stream=nb_frames -of csv=p=0 "$work/frames.avi")
awk -F'|' -v total="$frames" '
    BEGIN { print ";FFMETADATA1"; print "title=永恒之轮 · 映界图志" }
    /^CHAPTER[|]/ { starts[++n]=$2; names[n]=$3 }
    END {
        if(n!=9 || total<2100 || starts[n]>=total)exit 1
        starts[1]=0; starts[n+1]=total
        for(i=1;i<=n;i++){
            if(starts[i]>=starts[i+1])exit 1
            printf "[CHAPTER]\nTIMEBASE=1/30\nSTART=%d\nEND=%d\ntitle=%s\n", starts[i],starts[i+1],names[i]
        }
    }
' "$work/render.log" >"$work/chapters.txt"
ffmpeg -nostdin -v error -i "$work/frames.avi" -f ffmetadata -i "$work/chapters.txt" \
    -map 0:v:0 -an -map_metadata 1 -map_chapters 1 -c:v libx264 -threads 5 -crf 16 \
    -pix_fmt yuv420p -movflags +faststart "$work/tour.mp4"
ffmpeg -nostdin -xerror -v error -i "$work/tour.mp4" -map 0:v:0 -f null -
ffprobe -v error -select_streams v:0 -show_entries stream=width,height,duration,nb_frames:chapter=start_time:chapter_tags=title \
    -of csv "$work/tour.mp4"
mv -f -- "$work/tour.mp4" "$out"
printf '%s\n' "$out"
