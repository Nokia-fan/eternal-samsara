#!/usr/bin/env python3
"""Export G1 and G2 series from catalog.json into data/cards/g1g2.json
and generate data/cards/reprints.json mapping exact-name reprints to
already-implemented core print IDs (M1/M8/M2/S12).
"""

from __future__ import annotations

import json
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import reviewed_prints
CATALOG_SRC = ROOT / "docs/cards/lookup/dist/catalog.json"
PRINTS_PATH = ROOT / "data/cards/prints.json"
EXPANSION_PATH = ROOT / "data/cards/expansion.json"
ARCHIVE_DIR = ROOT / "archive"
OUT_G1G2 = ROOT / "data/cards/g1g2.json"
OUT_REPRINTS = ROOT / "data/cards/reprints.json"

PLAYABLE_TYPES = {"战魂", "载具", "魔法", "持续魔法", "阵型"}
VALID_ELEMENTS = {"火", "水", "风", "地", "光", "暗", "无"}


def normalize_element(raw: str) -> str:
    if not raw:
        return "无"
    parts = [p for p in str(raw).replace("/", " ").split() if p in VALID_ELEMENTS]
    if not parts:
        parts = [ch for ch in str(raw) if ch in VALID_ELEMENTS]
    return parts[0] if parts else "无"


def normalize_cost(raw_cost: object) -> dict[str, int | str]:
    if not isinstance(raw_cost, dict):
        return {}
    result: dict[str, int | str] = {}
    for k, v in raw_cost.items():
        if k not in VALID_ELEMENTS:
            continue
        if str(v).upper() == "X":
            result[k] = "X"
        else:
            try:
                num = int(v)
            except (TypeError, ValueError):
                continue
            if num > 0:
                result[k] = num
    return result


def build_effect_text(card: dict) -> str:
    lines: list[str] = []
    keywords = card.get("keywords") or []
    if isinstance(keywords, list):
        kw_clean = [str(k).strip() for k in keywords if str(k).strip()]
        if kw_clean:
            lines.append(" ".join(kw_clean))
    skills = card.get("skills") or []
    if isinstance(skills, list):
        for sk in skills:
            if not isinstance(sk, dict):
                continue
            text = str(sk.get("text") or "").strip()
            if not text:
                continue
            kind = str(sk.get("kind") or "").strip()
            if kind and kind != "效果" and not text.startswith(kind):
                lines.append(f"{kind} {text}")
            else:
                lines.append(text)
    return "\n".join(lines).strip()


def to_int_or_none(val: object) -> int | None:
    if val is None or val == "":
        return None
    try:
        return int(val)
    except (TypeError, ValueError):
        return None


def card_sort_key(row: dict) -> tuple[str, int, str]:
    m = re.match(r"^(G[12])-(\d+)(.*)$", row["id"])
    if m:
        return (m.group(1), int(m.group(2)), m.group(3))
    return (row["series"], 9999, row["id"])


def main() -> None:
    catalog = json.loads(CATALOG_SRC.read_text(encoding="utf-8"))
    prints = json.loads(PRINTS_PATH.read_text(encoding="utf-8"))
    expansion = json.loads(EXPANSION_PATH.read_text(encoding="utf-8"))

    existing_ids = {str(r["id"]) for r in prints} | {str(r["id"]) for r in expansion}
    core_by_name: dict[str, dict] = {}
    for r in prints + expansion:
        # Prefer prints.json (M1/M8) as canonical implementation target
        if r["name"] not in core_by_name:
            core_by_name[r["name"]] = r

    exported: list[dict] = []
    prior = json.loads(OUT_REPRINTS.read_text(encoding="utf-8")) if OUT_REPRINTS.is_file() else {}
    reprints = {cid: origin for cid, origin in prior.items() if not cid.startswith(("G1-", "G2-"))}
    seen_ids: set[str] = set()

    for card in catalog:
        cid = str(card.get("id") or "").strip()
        series = str(card.get("series") or "").strip()
        if series not in ("G1", "G2"):
            continue
        if cid in existing_ids or cid in seen_ids:
            continue
        ctype = str(card.get("type") or "").strip()
        if ctype not in PLAYABLE_TYPES:
            continue
        name = str(card.get("name") or "").strip()
        if not name:
            continue

        seen_ids.add(cid)
        cost = normalize_cost(card.get("cost"))
        ap = to_int_or_none(card.get("ap"))
        dp = to_int_or_none(card.get("dp"))
        traits = [str(t).strip() for t in (card.get("traits") or []) if str(t).strip()]
        effect = build_effect_text(card)
        flavor = str(card.get("flavor") or "").strip()
        element = normalize_element(str(card.get("element") or ""))
        data_status = str(card.get("data_status") or "reviewed").strip()
        has_image = (ARCHIVE_DIR / f"{cid}.webp").is_file()

        # Exact-name reprint bridge to verified core card
        canonical = core_by_name.get(name)
        if canonical is not None:
            reprints[cid] = str(canonical["id"])
            # Align continuous spell type with core rulebook classification
            if canonical["type"] == "持续魔法" and ctype == "魔法":
                ctype = "持续魔法"
            if not effect and canonical.get("effect"):
                effect = str(canonical["effect"])

        row: dict = {
            "id": cid,
            "name": name,
            "series": series,
            "type": ctype,
            "element": element,
            "cost": cost,
            "ap": ap,
            "dp": dp,
            "traits": traits,
            "effect": effect,
            "flavor": flavor,
            "data_status": data_status,
            "extra": ctype == "阵型",
        }
        if has_image:
            row["has_image"] = True
        if cid in reprints:
            row["reprint_of"] = reprints[cid]
        exported.append(row)

    reviewed_prints.apply(exported, "g1g2", reprints)
    exported.sort(key=card_sort_key)

    OUT_G1G2.write_text(
        json.dumps(exported, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    OUT_REPRINTS.write_text(
        json.dumps(dict(sorted(reprints.items())), ensure_ascii=False, indent=2),
        encoding="utf-8",
    )

    print(f"Exported G1/G2: {len(exported)} cards -> {OUT_G1G2}")
    print("By series:", dict(Counter(r["series"] for r in exported)))
    print("By type:", dict(Counter(r["type"] for r in exported)))
    print(f"With archive WebP: {sum(1 for r in exported if r.get('has_image'))} / {len(exported)}")
    print(f"Reprints mapped in all packs: {len(reprints)} -> {OUT_REPRINTS}")


if __name__ == "__main__":
    main()
