#!/usr/bin/env python3
"""Sync verified lookup assets back into playable game data:
1. Replace all 90 '完整效果见卡面' placeholders in data/cards/prints.json with
   verified entries from docs/cards/lookup/overrides/m8.json (keywords, skills,
   traits) and sync their flavor texts into data/cards/flavor_prints.json.
2. Strip HTML/BOM OCR artifacts (line-height: 0px>, &ampampquot..., \ufeff)
   across prints.json, expansion.json, g1g2.json, m_series.json, precons.json,
   and catalog_cards.json.
3. Report exact counts of fixed, cleaned, and remaining placeholder/empty rows.
"""

from __future__ import annotations

import html
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
M8_OV_PATH = ROOT / "docs/cards/lookup/overrides/m8.json"
PRINTS_PATH = ROOT / "data/cards/prints.json"
FLAVOR_PRINTS_PATH = ROOT / "data/cards/flavor_prints.json"
ALL_PLAYABLE_FILES = [
    ROOT / "data/cards/prints.json",
    ROOT / "data/cards/expansion.json",
    ROOT / "data/cards/g1g2.json",
    ROOT / "data/cards/m_series.json",
    ROOT / "data/cards/precons.json",
    ROOT / "data/cards/catalog_cards.json",
]

DIRTY_PATTERNS = [
    re.compile(r"(?:&amp;?|&)+quot;?.*?line-height:.*?=>?", re.IGNORECASE),
    re.compile(r"&amp+quotline-height:\s*quot=>", re.IGNORECASE),
    re.compile(r"line-height:\s*\d+px>", re.IGNORECASE),
    re.compile(r"<[^>]+>"),
]


def clean_text(text: str) -> str:
    if not text:
        return text
    out = text.replace("\ufeff", "")
    # Repeatedly strip dirty HTML/inline-style remnants
    for _ in range(2):
        for pat in DIRTY_PATTERNS:
            out = pat.sub("", out)
        out = html.unescape(out)
    # Remove stray leading/trailing whitespace on each line while preserving newlines
    lines = [ln.strip() for ln in out.splitlines()]
    return "\n".join(ln for ln in lines if ln).strip()


def format_override_effect(ov: dict) -> str:
    lines: list[str] = []
    kws = [str(k).strip() for k in (ov.get("keywords") or []) if str(k).strip()]
    if kws:
        lines.append(" ".join(kws))
    for sk in ov.get("skills") or []:
        if not isinstance(sk, dict):
            continue
        txt = clean_text(str(sk.get("text") or ""))
        if not txt:
            continue
        kind = str(sk.get("kind") or "").strip()
        if kind and kind != "效果" and not txt.startswith(kind):
            lines.append(f"{kind} {txt}")
        else:
            lines.append(txt)
    return "\n".join(lines).strip()


def main() -> None:
    m8_ov: dict[str, dict] = json.loads(M8_OV_PATH.read_text(encoding="utf-8"))
    prints: list[dict] = json.loads(PRINTS_PATH.read_text(encoding="utf-8"))
    flavor_prints: dict[str, str] = json.loads(FLAVOR_PRINTS_PATH.read_text(encoding="utf-8")) if FLAVOR_PRINTS_PATH.is_file() else {}

    m8_synced = 0
    flavor_synced = 0
    for row in prints:
        cid = str(row.get("id", ""))
        if cid in m8_ov:
            ov = m8_ov[cid]
            new_eff = format_override_effect(ov)
            if new_eff:
                row["effect"] = new_eff
                m8_synced += 1
            if ov.get("traits"):
                row["traits"] = [str(t).strip() for t in ov["traits"] if str(t).strip()]
            flav = clean_text(str(ov.get("flavor") or ""))
            if flav:
                flavor_prints[cid] = flav
                flavor_synced += 1

    PRINTS_PATH.write_text(json.dumps(prints, ensure_ascii=False, indent=2), encoding="utf-8")
    FLAVOR_PRINTS_PATH.write_text(json.dumps(dict(sorted(flavor_prints.items())), ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Synced M8 overrides into prints.json: {m8_synced} cards, flavor_prints.json: {flavor_synced} flavors")

    # Clean HTML/BOM artifacts across all playable data files
    total_cleaned = 0
    for path in ALL_PLAYABLE_FILES:
        if not path.is_file():
            continue
        rows = json.loads(path.read_text(encoding="utf-8"))
        changed = 0
        for row in rows:
            for key in ("effect", "flavor", "name"):
                val = row.get(key)
                if isinstance(val, str):
                    cleaned = clean_text(val)
                    if cleaned != val:
                        row[key] = cleaned
                        changed += 1
        if changed > 0:
            indent = None if path.name == "catalog_cards.json" else 2
            seps = (",", ":") if path.name == "catalog_cards.json" else None
            path.write_text(json.dumps(rows, ensure_ascii=False, indent=indent, separators=seps), encoding="utf-8")
            total_cleaned += changed
        print(f"  {path.name}: cleaned {changed} fields")

    # Final verification scan for placeholders / dirty markers
    bad_markers = ["见卡面", "待核", "暂未", "未校对", "完整效果", "待补", "line-height", "&amp"]
    remaining = 0
    for path in ALL_PLAYABLE_FILES:
        if not path.is_file():
            continue
        rows = json.loads(path.read_text(encoding="utf-8"))
        hits = [(r["id"], r.get("effect", "")[:60]) for r in rows if any(m in str(r.get("effect", "")) for m in bad_markers)]
        if hits:
            remaining += len(hits)
            print(f"  WARNING {path.name}: {len(hits)} remaining markers, samples={hits[:3]}")
    print(f"Done. total_cleaned={total_cleaned} remaining_bad_markers={remaining}")


if __name__ == "__main__":
    main()
