#!/usr/bin/env python3
"""Export all playable-type cards from docs/cards/lookup/dist/catalog.json
into data/cards/catalog_cards.json for the Godot playable client.

Excludes cards already present in data/cards/prints.json or data/cards/expansion.json
so the core verified decks and tests stay untouched.
"""

from __future__ import annotations

import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOG_SRC = ROOT / "docs/cards/lookup/dist/catalog.json"
PRINTS_PATH = ROOT / "data/cards/prints.json"
EXPANSION_PATH = ROOT / "data/cards/expansion.json"
G1G2_PATH = ROOT / "data/cards/g1g2.json"
M_SERIES_PATH = ROOT / "data/cards/m_series.json"
PRECONS_PATH = ROOT / "data/cards/precons.json"
CLASSIC_PATH = ROOT / "data/cards/classic_and_packs.json"
S4S7GT_PATH = ROOT / "data/cards/s4_s7_gt.json"
ARCHIVE_DIR = ROOT / "archive"
OUT_PATH = ROOT / "data/cards/catalog_cards.json"

PLAYABLE_TYPES = {"战魂", "载具", "魔法", "持续魔法", "阵型"}
VALID_ELEMENTS = {"火", "水", "风", "地", "光", "暗", "无"}


def natural_series_key(series: str) -> tuple[int, str, int]:
    """Sort M1..M14, G1..G2, S1..S13, classic series, then promos."""
    m = re.fullmatch(r"([A-Za-z]+)(\d+)", series)
    prefix = m.group(1) if m else series
    num = int(m.group(2)) if m else 0
    order_map = {
        "M": 0,
        "G": 1,
        "S": 2,
        "SA": 3, "WD": 3, "AS": 3, "DF": 3, "FH": 3,
        "QX": 3, "KS": 3, "MR": 3, "GT": 3,
        "ST": 4, "SF": 4, "SD": 4, "SL": 4,
    }
    return (order_map.get(prefix, 5), prefix, num)


def normalize_element(raw_element: str) -> tuple[str, list[str]]:
    if not raw_element:
        return "无", []
    parts = [p for p in str(raw_element).replace("/", " ").split() if p in VALID_ELEMENTS]
    if not parts:
        # Handle glued two-char elements defensively
        parts = [ch for ch in str(raw_element) if ch in VALID_ELEMENTS]
    if not parts:
        return "无", []
    return parts[0], parts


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
            # Do not duplicate prefix if text already begins with kind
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


def main() -> None:
    catalog = json.loads(CATALOG_SRC.read_text(encoding="utf-8"))
    prints = json.loads(PRINTS_PATH.read_text(encoding="utf-8"))
    expansion = json.loads(EXPANSION_PATH.read_text(encoding="utf-8"))
    g1g2 = json.loads(G1G2_PATH.read_text(encoding="utf-8")) if G1G2_PATH.is_file() else []
    m_series = json.loads(M_SERIES_PATH.read_text(encoding="utf-8")) if M_SERIES_PATH.is_file() else []
    precons = json.loads(PRECONS_PATH.read_text(encoding="utf-8")) if PRECONS_PATH.is_file() else []
    classic = json.loads(CLASSIC_PATH.read_text(encoding="utf-8")) if CLASSIC_PATH.is_file() else []
    s4s7gt = json.loads(S4S7GT_PATH.read_text(encoding="utf-8")) if S4S7GT_PATH.is_file() else []

    existing_ids = (
        {str(r["id"]) for r in prints}
        | {str(r["id"]) for r in expansion}
        | {str(r["id"]) for r in g1g2}
        | {str(r["id"]) for r in m_series}
        | {str(r["id"]) for r in precons}
        | {str(r["id"]) for r in classic}
        | {str(r["id"]) for r in s4s7gt}
    )
    seen_ids: set[str] = set()
    exported: list[dict] = []

    skipped_existing = 0
    skipped_type = 0
    skipped_unnamed = 0
    skipped_dup = 0

    for card in catalog:
        cid = str(card.get("id") or "").strip()
        if not cid:
            continue
        if cid in existing_ids:
            skipped_existing += 1
            continue
        if cid in seen_ids:
            skipped_dup += 1
            continue
        ctype = str(card.get("type") or "").strip()
        if ctype not in PLAYABLE_TYPES:
            skipped_type += 1
            continue
        name = str(card.get("name") or "").strip()
        if not name:
            skipped_unnamed += 1
            continue

        seen_ids.add(cid)
        series = str(card.get("series") or cid.split("-", 1)[0]).strip()
        primary_el, all_els = normalize_element(str(card.get("element") or ""))
        cost = normalize_cost(card.get("cost"))
        ap = to_int_or_none(card.get("ap"))
        dp = to_int_or_none(card.get("dp"))
        traits = [str(t).strip() for t in (card.get("traits") or []) if str(t).strip()]
        effect = build_effect_text(card)
        flavor = str(card.get("flavor") or "").strip()
        data_status = str(card.get("data_status") or "reviewed").strip()
        has_image = (ARCHIVE_DIR / f"{cid}.webp").is_file()

        row: dict = {
            "id": cid,
            "name": name,
            "series": series,
            "type": ctype,
            "element": primary_el,
            "cost": cost,
            "ap": ap,
            "dp": dp,
            "traits": traits,
            "effect": effect,
            "flavor": flavor,
            "data_status": data_status,
            "extra": ctype == "阵型",
        }
        if len(all_els) > 1:
            row["elements"] = all_els
        if has_image:
            row["has_image"] = True
        exported.append(row)

    exported.sort(key=lambda r: (natural_series_key(r["series"]), r["series"], r["id"]))

    OUT_PATH.write_text(
        json.dumps(exported, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )

    import gzip
    gz_size = len(gzip.compress(OUT_PATH.read_bytes(), compresslevel=9))
    status_counts = Counter(r["data_status"] for r in exported)
    type_counts = Counter(r["type"] for r in exported)
    series_counts = Counter(r["series"] for r in exported)
    with_img = sum(1 for r in exported if r.get("has_image"))
    with_effect = sum(1 for r in exported if r["effect"])

    print(f"Exported: {len(exported)} cards -> {OUT_PATH}")
    print(f"Skipped existing: {skipped_existing}, non-playable type: {skipped_type}, unnamed: {skipped_unnamed}, dup: {skipped_dup}")
    print(f"File size: {OUT_PATH.stat().st_size:,} B (gzip -9: {gz_size:,} B)")
    print(f"Series count: {len(series_counts)}")
    print(f"With archive WebP: {with_img} / {len(exported)}")
    print(f"With effect text: {with_effect} / {len(exported)}")
    print(f"By status: {dict(status_counts)}")
    print(f"By type: {dict(type_counts)}")
    print(f"Top 15 series: {series_counts.most_common(15)}")


if __name__ == "__main__":
    main()
