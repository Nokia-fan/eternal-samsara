"""Attach a versioned online client to a fresh Godot Web export."""
import base64
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
WEB = Path(__file__).resolve().parent / "web"


def pack_diy_images(src, out):
    roster = src / "data/cards/three_kingdoms_diy.json"
    if not roster.is_file():
        return
    art_folder = out / "illustrations/diy_wxg"
    for row in json.loads(roster.read_text()):
        card_id = row["id"]
        if not re.fullmatch(r"SP-\d+", card_id):
            raise ValueError(f"invalid DIY card ID: {card_id}")
        art = src / "assets/illustrations/diy_wxg" / f"{card_id}.jpg"
        for folder, scale in [(art_folder, []), (art_folder / "thumbs", ["-vf", "scale=238:-2"])]:
            folder.mkdir(parents=True, exist_ok=True)
            dest = folder / f"{card_id}.webp"
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", art, *scale,
                            "-quality", "90", dest], check=True)


def pack(folder):
    out = folder / "out"
    entry = out / "index.html"
    art = json.loads((folder/"src/assets/illustrations/web.json").read_text())
    # The Godot card back is already in the project. A small derivative avoids
    # another multi-megabyte download for the browser-based multiplayer table.
    back = subprocess.check_output(["ffmpeg", "-v", "error", "-i", ROOT/"assets/ui/back.png",
                                    "-vf", "scale=260:-2", "-quality", "80", "-f", "webp", "-"])
    back_name = "card-back." + hashlib.sha256(back).hexdigest()[:12] + ".webp"
    (out/back_name).write_bytes(back)
    theme = (WEB/"rooms.css").read_text().replace("@BACK@", back_name)
    for key in ("realms/samsara", "heroes/sanctuary", "heroes/rebel"):
        if not (out / "illustrations" / art[key]).is_file():
            raise RuntimeError("missing room art: " + key)
        theme = theme.replace("@"+key+"@", art[key])
    # Pure mana stones live only in the Godot package, not in /archive/.
    stones = {p.stem: "data:image/png;base64," + base64.b64encode(p.read_bytes()).decode()
              for p in (folder/"src/assets/ui/stones").glob("MS-*.png")}
    if len(stones) != 6:
        raise RuntimeError("missing mana stone art")
    cards = folder / "src/data/cards"
    pack_diy_images(folder / "src", out)
    direct = list(json.loads((cards / "web_direct.json").read_text()))
    recovered = json.loads((cards / "recovered_images.json").read_text())
    source = "\n".join((WEB/path).read_text() for path in ("client.js", "lobby.js", "battle.js"))
    payload = ("(() => {\n'use strict'\n"
               "if (!/^\\/(?:wheel|eternal-wheel)\\/(?:index\\.html)?$/.test(location.pathname)) return\n"
               "const theme = " + json.dumps(theme, ensure_ascii=False) + "\n"
               "const stoneArt = " + json.dumps(stones) + "\n"
               "const directScans = new Set(" + json.dumps(direct) + ")\n"
               "const recovered = " + json.dumps(recovered) + "\n" + source + "\n})()\n")
    name = "online." + hashlib.sha256(payload.encode()).hexdigest()[:12] + ".js"
    (out/name).write_text(payload)
    html = re.sub(r'<script src="online\.[0-9a-f]+\.js" defer></script>\s*', "", entry.read_text())
    target = '<script src="index.js">'
    if html.count(target) != 1:
        raise RuntimeError("missing Godot loader")
    # Keep the loader tag verbatim. The account server injects its bootstrap here.
    entry.write_text(html.replace(target, f'<script src="{name}" defer></script>\n\t\t'+target))
    print(name, back_name)


if __name__ == "__main__":
    pack(Path(sys.argv[1]).resolve())
