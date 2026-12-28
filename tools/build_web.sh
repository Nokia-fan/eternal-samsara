#!/bin/bash
# Run from project root. Input directory contains Godot web.zip, noto.ttf and OFL.txt.
set -eu
w="${1:?absolute build directory}"
engine="${GODOT:-$HOME/.cache/eternal-samsara/godot-4.7}"
mkdir -p "$w/src" "$w/out"
cp -r assets core scenes data project.godot "$w/src/"
project_root="$PWD"
cd "$w/src"
# All 270 assets/prints cards already exist in archive/ & thumbs/ on the server
# and load on-demand via ScanArt.render(). Keep only the 3 arena formation
# preview textures in the cold .pck bundle so first-load shrinks by ~15 MB.
python3 - "$project_root" <<'PY'
from pathlib import Path
import hashlib, json, sys

# Run only on the fresh build copy above. Keep crests and small hall previews in the PCK.
# Standalone, content-addressed paintings load on demand, relative to index.html.
art = Path("assets/illustrations")
if Path.cwd().name != "src" or art.is_symlink():
    raise SystemExit("expected an isolated web build copy")
# Many early scans already ship at thumbnail resolution. Index the ones
# without derivatives, so a cold gallery visit doesn't cause a round of 404s.
root = Path(sys.argv[1])
full = {p.stem for p in (root / "archive").glob("*.webp")}
thumbs = {p.stem for p in (root / "thumbs").glob("*.webp")}
direct = sorted(full - thumbs) if thumbs else []
Path("data/cards/web_direct.json").write_text(json.dumps(dict.fromkeys(direct, 1), separators=(",", ":")))
print("Scans with no separate thumbnail:", len(direct))
index = {}
for family in ("heroes", "realms", "chapters", "packs", "boxes", "stories"):
    if (art / family).is_symlink():
        raise SystemExit("art directories must not point to source")
    for src in sorted((art / family).glob("*.webp")):
        payload = src.read_bytes()
        if payload[8:12] != b"WEBP" or len(payload) > 4 * 1024**2:
            raise SystemExit(f"invalid illustration: {src}")
        digest = hashlib.sha256(payload).hexdigest()[:12]
        name = f"{family}/{src.stem}.{digest}.webp"
        dst = Path("../out/illustrations") / name
        dst.parent.mkdir(parents=True, exist_ok=True)
        dst.write_bytes(payload)
        index[f"{family}/{src.stem}"] = name
        src.unlink()
        Path(str(src) + ".import").unlink(missing_ok=True)
(art / "web.json").write_text(json.dumps(index, separators=(",", ":")))
print("External illustrations:", len(index))

keep = {"M1-144", "M1-145", "M1-146"}
for folder in [Path("assets/prints"), Path("assets/prints/webp")]:
    if not folder.is_dir():
        continue
    for f in list(folder.iterdir()):
        if not f.is_file():
            continue
        if f.suffix in (".jpg", ".webp", ".png"):
            if f.stem not in keep:
                f.unlink()
                Path(str(f) + ".import").unlink(missing_ok=True)
                Path(str(f) + ".uid").unlink(missing_ok=True)
PY
shopt -s nullglob
sed -i 's/compress\/mode=0/compress\/mode=1/;s/compress\/lossy_quality=0.7/compress\/lossy_quality=0.65/;s/process\/size_limit=0/process\/size_limit=680/' assets/ui/*.import assets/alternate/*.import assets/prints/*.import assets/prints/webp/*.import 2>/dev/null || true
# Downsample the small lettering and highlights on the Home screen.
sed -i 's/mipmaps\/generate=false/mipmaps\/generate=true/' assets/ui/{menu-plaque.png,saka.webp,sortie.webp,tiankui.webp,dijie.webp,samsara.webp,ronia.webp,sanctuary.webp,rebel.webp,origin.webp}.import
sed -i 's/compress\/mode=0/compress\/mode=1/;s/compress\/lossy_quality=0.7/compress\/lossy_quality=0.80/;s/process\/size_limit=0/process\/size_limit=680/' assets/ui/hall/*-preview.webp.import
shopt -u nullglob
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
find scenes core data/cards -type f \( -name '*.gd' -o -name '*.tscn' -o -name '*.tres' -o -name '*.json' \) -exec cat {} + >../text
"$w/venv/bin/pyftsubset" ../noto.ttf --text-file=../text --unicodes=U+0020-007E --output-file=subset.ttf
"$w/venv/bin/fonttools" varLib.instancer subset.ttf wght=520 -o subset.ttf
sed -i '/^\[sub_resource type="SystemFont"/,/^$/d;s/SubResource("zh")/ExtResource("zh")/;1a [ext_resource type="FontFile" path="res://subset.ttf" id="zh"]' assets/ui/arena.tres
"$engine" --headless --import --path . >../import.log
printf "\n[gui]\ntheme/custom_font=\"res://subset.ttf\"\n" >>project.godot
"$engine" --headless --path . --export-release Web "$w/out/index.html" >../export.log
cd ../out
sed -i "s/<title>.*<\/title>/<title>永恒之轮<\/title>/" index.html
cp ../OFL.txt .
cp ../src/assets/duel/duel-title-OFL.txt .
cp ../src/assets/ui/title-OFL.txt .
gzip -kf9 index.wasm index.js index.pck
pck_hash=$(sha256sum index.pck.gz | cut -c1-10)
rm -f index.*.pck index.*.pck.gz
cp -f index.pck "index.${pck_hash}.pck"
cp -f index.pck.gz "index.${pck_hash}.pck.gz"
python3 - "$pck_hash" <<'PY'
import re, sys
from pathlib import Path
h = sys.argv[1]
p = Path("index.html")
html = p.read_text(encoding="utf-8")
html = html.replace('"index.pck":', f'"index.{h}.pck":')
html = html.replace('"executable":"index",', f'"executable":"index","mainPack":"index.{h}.pck",')
p.write_text(html, encoding="utf-8")
PY
python3 "$project_root/tools/wheel/pack_online.py" "$w"
wc -c index.js.gz index.wasm.gz "index.${pck_hash}.pck.gz" index.html
test "$(wc -c <index.wasm.gz)" -gt 0
test "$(cat index.js.gz index.wasm.gz index.pck.gz index.html *.png *worklet.js | wc -c)" -lt 29900000
