#!/bin/bash
# Run from project root. Input directory contains Godot web.zip, noto.ttf and OFL.txt.
set -eu
w="${1:?absolute build directory}"
engine="${GODOT:-$HOME/.cache/eternal-samsara/godot-4.7}"
mkdir -p "$w/src" "$w/out"
cp -r assets core scenes data project.godot "$w/src/"
cd "$w/src"
# M1/M8 have a verified PDF WebP for every playable print. Keep the original
# JPGs in the source project, but omit their duplicate imports from this build.
python3 - <<'PY'
import json
from pathlib import Path

for row in json.loads(Path("data/cards/prints.json").read_text()):
    card_id = row["id"]
    webp = Path("assets/prints/webp") / f"{card_id}.webp"
    jpg = Path("assets/prints") / f"{card_id}.jpg"
    if webp.is_file() and jpg.is_file():
        jpg.unlink()
        Path(str(jpg) + ".import").unlink(missing_ok=True)
        Path(str(jpg) + ".uid").unlink(missing_ok=True)
PY
sed -i 's/compress\/mode=0/compress\/mode=1/;s/compress\/lossy_quality=0.7/compress\/lossy_quality=0.65/;s/process\/size_limit=0/process\/size_limit=680/' assets/{ui,prints,alternate}/*.import assets/prints/webp/*.import
# Full card views are compact UI panels; the source WebP is 735 px and can be
# resized further for the browser's first download budget.
sed -i 's/compress\/lossy_quality=0.65/compress\/lossy_quality=0.58/;s/process\/size_limit=680/process\/size_limit=600/' assets/prints/webp/*.import
# Keep more PDF text detail on the playable cards within the cold-download budget.
sed -i "s/size_limit=680/size_limit=735/;s/lossy_quality=0.65/lossy_quality=0.68/" assets/prints/*.import
sed -i 's/="mobile"/="gl_compatibility"/' project.godot
cat >export_presets.cfg <<END
[preset.0]
name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter="*.json"
exclude_filter=""
[preset.0.options]
custom_template/release="$w/web.zip"
variant/extensions_support=false
variant/thread_support=false
html/ensure_cross_origin_isolation_headers=false
progressive_web_app/enabled=false
END
cat scenes/*.{gd,tscn} core/*.gd data/cards/*.{gd,json} >../text
"$w/venv/bin/pyftsubset" ../noto.ttf --text-file=../text --unicodes=U+0020-007E --output-file=subset.ttf
"$w/venv/bin/fonttools" varLib.instancer subset.ttf wght=520 -o subset.ttf
sed -i '/^\[sub_resource type="SystemFont"/,/^$/d;s/SubResource("zh")/ExtResource("zh")/;1a [ext_resource type="FontFile" path="res://subset.ttf" id="zh"]' assets/ui/arena.tres
"$engine" --headless --import --path . >../import.log
printf "\n[gui]\ntheme/custom_font=\"res://subset.ttf\"\n" >>project.godot
"$engine" --headless --path . --export-release Web "$w/out/index.html" >../export.log
cd ../out
sed -i "s/<title>.*<\/title>/<title>永恒之轮<\/title>/" index.html
cp ../OFL.txt .
gzip -kf9 index.wasm index.js index.pck
wc -c *.gz index.html
test "$(wc -c <index.wasm.gz)" -gt 0
test "$(cat *.gz index.html *.png *worklet.js | wc -c)" -lt 29900000
