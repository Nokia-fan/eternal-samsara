#!/usr/bin/env python3
"""Import unique missing card images from /mnt/TheFirst/永轮图鉴v3.3 into
archive/*.webp and append them to docs/cards/pdf_archive.json.
Skips posters/docs, C1 garbled-text images, and SP/SR variants whose base
card already exists with v1/v2 alternate scans in pdf_archive.json.
"""

from __future__ import annotations

import hashlib
import json
import re
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
V3_ROOT = Path("/mnt/TheFirst/永轮图鉴v3.3")
ARCHIVE_DIR = ROOT / "archive"
ARCHIVE_JSON = ROOT / "docs" / "cards" / "pdf_archive.json"

EXTS = {".jpg", ".jpeg", ".png", ".webp", ".bmp"}

SPECIAL_ID_MAP = {
    "P3/P3-？？.jpg": ("P3-UNK", "P3"),
    "特殊编号/国冠GG/GG2014-03.jpg": ("GG2014-03", "GG"),
}


def main() -> None:
    existing = json.loads(ARCHIVE_JSON.read_text(encoding="utf-8"))
    cat = json.loads((ROOT / "docs" / "cards" / "lookup" / "dist" / "catalog.json").read_text(encoding="utf-8"))
    existing_ids = {r["id"].upper() for r in existing} | {c["id"].upper() for c in cat}
    # Base IDs that already have any alternate (v1/v2/ALT) scan in pdf_archive.json
    existing_bases = set()
    for cid in existing_ids:
        existing_bases.add(cid)
        m = re.match(r"^([A-Z0-9]+-[A-Z]?\d+)", cid)
        if m:
            existing_bases.add(m.group(1))

    added = []
    added_ids = []
    for p in sorted(V3_ROOT.rglob("*")):
        if not p.is_file() or p.suffix.lower() not in EXTS:
            continue
        rel = p.relative_to(V3_ROOT).as_posix()
        if "/" not in rel:
            continue
        top = rel.split("/", 1)[0]
        # Skip C1 (garbled-text previews & posters) and already-covered NOID/6TH scans
        if top == "C1":
            continue
        if rel in SPECIAL_ID_MAP:
            card_id, series = SPECIAL_ID_MAP[rel]
        else:
            stem = p.stem.strip()
            if not re.match(r"^[A-Za-z0-9]+-[A-Za-z]?\d+[A-Za-z]*$", stem):
                continue
            card_id = stem.upper()
            series = card_id.split("-", 1)[0]
            # Skip SP/SR variants when the base card already exists in V4 archive
            if card_id.endswith(("SP", "SR")) and top != "S10":
                base = re.match(r"^([A-Z0-9]+-[A-Z]?\d+)", card_id)
                if base and base.group(1) in existing_bases:
                    continue
        if card_id.upper() in existing_ids or card_id in existing_bases:
            # Allow S10-26SP even if S10-26 exists
            if not (card_id == "S10-26SP" and "S10-26SP" not in existing_ids):
                continue

        raw = p.read_bytes()
        sha256 = hashlib.sha256(raw).hexdigest()
        out_path = ARCHIVE_DIR / f"{card_id}.webp"
        with Image.open(p) as im:
            im = im.convert("RGB")
            w, h = im.size
            scale = 810.0 / max(w, h)
            if scale < 1.0:
                im = im.resize((max(1, round(w * scale)), max(1, round(h * scale))), Image.Resampling.LANCZOS)
            im.save(out_path, "WEBP", quality=86, method=6)
        existing_ids.add(card_id.upper())
        source = f"V3.3/{rel}"
        added.append({"id": card_id, "source": source, "sha256": sha256})
        added_ids.append(card_id)

    if added:
        combined = existing + added
        tmp = ARCHIVE_JSON.with_suffix(".json.tmp")
        tmp.write_text(json.dumps(combined, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        tmp.replace(ARCHIVE_JSON)

    ids_out = Path("/home/sigma/.local/share/agy-personal2/.gemini/antigravity-cli/brain/d92d7124-4093-40b0-a7a7-f704bb65aadc/scratch/v33_new_ids.txt")
    ids_out.parent.mkdir(parents=True, exist_ok=True)
    ids_out.write_text("\n".join(added_ids) + ("\n" if added_ids else ""), encoding="utf-8")
    print(f"Added {len(added)} missing V3.3 cards. Total in pdf_archive.json: {len(existing) + len(added)}")
    by_series = {}
    for item in added:
        s = item["id"].split("-", 1)[0]
        if item["id"].startswith("GG20"):
            s = "GG"
        by_series[s] = by_series.get(s, 0) + 1
    print("Added by series:", sorted(by_series.items()))


if __name__ == "__main__":
    main()
