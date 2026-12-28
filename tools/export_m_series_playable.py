#!/usr/bin/env python3
"""Export all remaining M1-M14 cards from catalog.json into data/cards/m_series.json
and merge exact-name reprint mappings into data/cards/reprints.json.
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
G1G2_PATH = ROOT / "data/cards/g1g2.json"
ARCHIVE_DIR = ROOT / "archive"
OUT_M = ROOT / "data/cards/m_series.json"
OUT_REPRINTS = ROOT / "data/cards/reprints.json"

PLAYABLE_TYPES = {"战魂", "载具", "魔法", "持续魔法", "阵型"}
VALID_ELEMENTS = {"火", "水", "风", "地", "光", "暗", "无"}
M_SERIES = {f"M{i}" for i in range(1, 15)}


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


def card_sort_key(row: dict) -> tuple[int, int, str]:
    m = re.match(r"^M(\d+)-(\d+)(.*)$", row["id"])
    if m:
        return (int(m.group(1)), int(m.group(2)), m.group(3))
    return (99, 9999, row["id"])


def main() -> None:
    catalog = json.loads(CATALOG_SRC.read_text(encoding="utf-8"))
    prints = json.loads(PRINTS_PATH.read_text(encoding="utf-8"))
    expansion = json.loads(EXPANSION_PATH.read_text(encoding="utf-8"))
    g1g2 = json.loads(G1G2_PATH.read_text(encoding="utf-8")) if G1G2_PATH.is_file() else []
    reprints: dict[str, str] = json.loads(OUT_REPRINTS.read_text(encoding="utf-8")) if OUT_REPRINTS.is_file() else {}

    existing_ids = (
        {str(r["id"]) for r in prints}
        | {str(r["id"]) for r in expansion}
        | {str(r["id"]) for r in g1g2}
    )

    # Prefer M1/M8/expansion canonical implementations, then G1/G2
    core_by_name: dict[str, dict] = {}
    for r in prints + expansion + g1g2:
        if r["name"] not in core_by_name:
            core_by_name[r["name"]] = r

    exported: list[dict] = []
    seen_ids: set[str] = set()
    new_reprints = 0

    for card in catalog:
        cid = str(card.get("id") or "").strip()
        series = str(card.get("series") or "").strip()
        if series not in M_SERIES:
            continue
        if not re.match(r"^M\d+-", cid):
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

        canonical = core_by_name.get(name)
        if canonical is not None:
            target_id = str(canonical.get("reprint_of") or canonical["id"])
            reprints[cid] = target_id
            new_reprints += 1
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

    for row in exported:
        if not row.get("reprint_of"):
            reprints.pop(row["id"], None)
    reviewed_prints.apply(exported, "m_series", reprints)
    exported.sort(key=card_sort_key)

    OUT_M.write_text(
        json.dumps(exported, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    OUT_REPRINTS.write_text(
        json.dumps(dict(sorted(reprints.items())), ensure_ascii=False, indent=2),
        encoding="utf-8",
    )

    import gzip
    gz_size = len(gzip.compress(OUT_M.read_bytes(), compresslevel=9))
    print(f"Exported M1-M14: {len(exported)} cards -> {OUT_M} (gzip -9: {gz_size:,} B)")
    print("By series:", dict(sorted(Counter(r["series"] for r in exported).items(), key=lambda kv: int(kv[0][1:]))))
    print("By type:", dict(Counter(r["type"] for r in exported)))
    print(f"With archive WebP: {sum(1 for r in exported if r.get('has_image'))} / {len(exported)}")
    print(f"New reprints mapped: {new_reprints}, total reprints: {len(reprints)}")


if __name__ == "__main__":
    main()
