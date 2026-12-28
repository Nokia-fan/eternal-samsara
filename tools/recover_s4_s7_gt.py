#!/usr/bin/env python3
"""Recover S4 (9/9), S5 (4/4), S6 (6/6), S7 (38/38), and GT (86/174) cards:
- 133 exact/punctuation-normalized reprints of already-verified cards in the 3,807 pool
- 11 manually read directly from the card images via visual inspection
Outputs: data/cards/s4_s7_gt.json and updates data/cards/reprints.json.
"""

from __future__ import annotations

import gzip
import reviewed_prints
import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOG_PATH = ROOT / "data/cards/catalog_cards.json"
REPRINTS_PATH = ROOT / "data/cards/reprints.json"
OUT_PATH = ROOT / "data/cards/s4_s7_gt.json"

CORE_FILES = [
    ROOT / "data/cards/prints.json",
    ROOT / "data/cards/expansion.json",
    ROOT / "data/cards/g1g2.json",
    ROOT / "data/cards/m_series.json",
    ROOT / "data/cards/precons.json",
    ROOT / "data/cards/classic_and_packs.json",
]

# Visually read & verified directly from archive/*.webp
MANUAL_CARDS = {
    "S4-12": {
        "name": "烈风螳螂", "series": "S4", "type": "战魂", "element": "风",
        "cost": {"风": 1, "无": 1}, "ap": 1, "dp": 2, "traits": ["昆虫"],
        "effect": "触发 此卡进场时，可以对一张战魂造成2点物理伤害。",
        "flavor": "生性暴烈的巨型螳螂，众多昆虫的天敌。",
    },
    "S6-29": {
        "name": "异界支援", "series": "S6", "type": "魔法", "element": "水",
        "cost": {"水": 2, "无": 2}, "ap": None, "dp": None, "traits": [],
        "effect": "瞬间\n把一张被移出游戏的卡牌移回卡组底，然后，治疗我方玩家5点伤害。",
        "flavor": "欢迎回来。",
    },
    "S7-117": {
        "name": "魔灵战将", "series": "S7", "type": "战魂", "element": "暗",
        "cost": {"暗": 2, "无": 2}, "ap": 4, "dp": 4, "traits": ["幽冥", "铠战士"],
        "effect": "突袭\n触发 此卡进场时，可以把墓地中的一张卡牌移出游戏。",
        "flavor": "被我吞噬是你的荣幸！",
    },
    "S7-24": {
        "name": "柏骥（战龙变）", "series": "S7", "type": "战魂", "element": "火",
        "cost": {"火": 2, "无": 3}, "ap": 5, "dp": 5, "traits": ["龙人", "豪杰"],
        "effect": "场上唯一 突袭 先攻 [火1][无2]变幻『柏骥』\n自动 此卡不能被魔法的效果移动。\n触发 此卡破坏战魂时，可以对一位玩家造成5点火焰伤害。",
        "flavor": "神轰一变空遗恨，家伙未拔身已伤！",
        "reprint_of": "G1-02",
    },
    "S7-41": {
        "name": "斗龙巨剑", "series": "S7", "type": "持续魔法", "element": "火",
        "cost": {"火": 2, "无": 2}, "ap": None, "dp": None, "traits": ["结界", "玄兵"],
        "effect": "场上唯一 持续 突袭\n结界于我方场上一张特征「豪杰」或「龙人」的战魂。\n自动 此组群得到+3/+0。\n触发 [火2]→此卡被移出游戏时，可以把此卡移回手牌。",
        "flavor": "巨剑如山，威名远播。",
    },
    "S7-55": {
        "name": "激流术·瀑白龙", "series": "S7", "type": "魔法", "element": "水",
        "cost": {"水": 1, "无": 2}, "ap": None, "dp": None, "traits": ["玄术"],
        "effect": "瞬间\n把一个白龙指示物（战魂、水属性、攻4防4、特征：龙）放置进场。",
        "flavor": "激瀑白龙卧。",
        "reprint_of": "G1-17",
    },
    "GT-157": {
        "name": "白骨博物馆", "series": "GT", "type": "持续魔法", "element": "暗",
        "cost": {"暗": 2, "无": 2}, "ap": None, "dp": None, "traits": [],
        "effect": "场上唯一 持续\n规则 此卡在墓地时，视为特征『亡灵』的战魂。\n起动1 把我方一张移出游戏、特征『亡灵』的战魂移回我方墓地，然后，抽一张牌。此效果只能在我方回合使用。",
        "flavor": "黑暗中，沉睡的骸骨静候来访者。",
    },
    "GT-164": {
        "name": "黑夜的统治者", "series": "GT", "type": "持续魔法", "element": "暗",
        "cost": {"暗": 2}, "ap": None, "dp": None, "traits": [],
        "effect": "持续\n触发 我方战魂对玩家造成战斗伤害时，治疗我方玩家1点伤害。",
        "flavor": "",
    },
    "GT-45": {
        "name": "掘岩角虫", "series": "GT", "type": "战魂", "element": "风",
        "cost": {"风": 2}, "ap": 2, "dp": 2, "traits": ["昆虫"],
        "effect": "触发 [风2]→此卡破坏并送往墓地时，可以舍弃一个卡组顶的四张牌。",
        "flavor": "好大的隐藏甲壳，天生的掘地者。",
    },
    "GT-81": {
        "name": "时间魔法师", "series": "GT", "type": "战魂", "element": "光",
        "cost": {"光": 2, "无": 1}, "ap": 2, "dp": 2, "traits": ["精灵", "魔法师"],
        "effect": "触发 此卡破坏时，可以把本回合送往我方墓地的一张魔法移回手牌。",
        "flavor": "时挥之人掌握之时。",
    },
    "GT-89": {
        "name": "工程机兵—稳固", "series": "GT", "type": "战魂", "element": "光",
        "cost": {"光": 2, "无": 1}, "ap": 1, "dp": 3, "traits": ["机械", "工程"],
        "effect": "防守\n触发 [光2]→此卡破坏并送往墓地时，可以舍弃卡组顶二张牌，然后，把此卡从墓地放置进场。同一效果一回合只能使用一次。",
        "flavor": "我是做收尾的！",
    },
}


def norm_name(s: str) -> str:
    return re.sub(r"[—－―·・\s\-()（）]", "", s).lower()


def main() -> None:
    core_by_name: dict[str, dict] = {}
    core_by_norm: dict[str, dict] = {}
    for p in CORE_FILES:
        for r in json.loads(p.read_text(encoding="utf-8")):
            nm = str(r.get("name", "")).strip()
            if not nm or not (r.get("effect") or "").strip():
                continue
            if nm not in core_by_name:
                core_by_name[nm] = r
            nk = norm_name(nm)
            if nk not in core_by_norm:
                core_by_norm[nk] = r

    cat = json.loads(CATALOG_PATH.read_text(encoding="utf-8"))
    reprints: dict[str, str] = json.loads(REPRINTS_PATH.read_text(encoding="utf-8"))
    recovered: list[dict] = []
    seen: set[str] = set()
    new_reprints = 0

    for card in cat:
        cid = str(card.get("id", "")).strip()
        if card.get("series") not in ("S4", "S5", "S6", "S7", "GT"):
            continue
        if (card.get("effect") or "").strip():
            continue
        if cid in seen:
            continue

        if cid in MANUAL_CARDS:
            spec = MANUAL_CARDS[cid]
            row = {
                "id": cid,
                "name": spec["name"],
                "series": spec["series"],
                "type": spec["type"],
                "element": spec["element"],
                "cost": spec["cost"],
                "ap": spec["ap"],
                "dp": spec["dp"],
                "traits": spec["traits"],
                "effect": spec["effect"],
                "flavor": spec["flavor"],
                "data_status": "verified",
                "extra": spec["type"] == "阵型",
                "has_image": (ROOT / f"archive/{cid}.webp").is_file(),
            }
            if "reprint_of" in spec:
                row["reprint_of"] = spec["reprint_of"]
                reprints[cid] = spec["reprint_of"]
                new_reprints += 1
            recovered.append(row)
            seen.add(cid)
            continue

        nm = str(card.get("name", "")).strip()
        hit = core_by_name.get(nm) or core_by_norm.get(norm_name(nm))
        if hit is not None:
            target_id = str(hit.get("reprint_of") or hit["id"])
            row = {
                "id": cid,
                "name": nm,
                "series": card["series"],
                "type": hit["type"],
                "element": hit["element"],
                "cost": hit.get("cost") or card.get("cost") or {},
                "ap": hit.get("ap"),
                "dp": hit.get("dp"),
                "traits": hit.get("traits") or [],
                "effect": hit.get("effect") or "",
                "flavor": hit.get("flavor") or card.get("flavor") or "",
                "data_status": "reviewed",
                "extra": hit["type"] == "阵型",
                "has_image": (ROOT / f"archive/{cid}.webp").is_file(),
                "reprint_of": target_id,
            }
            reprints[cid] = target_id
            new_reprints += 1
            recovered.append(row)
            seen.add(cid)

    reviewed_prints.apply(recovered, "s4_s7_gt", reprints)
    recovered.sort(key=lambda r: (r["series"], r["id"]))
    OUT_PATH.write_text(json.dumps(recovered, ensure_ascii=False, indent=2), encoding="utf-8")
    REPRINTS_PATH.write_text(json.dumps(dict(sorted(reprints.items())), ensure_ascii=False, indent=2), encoding="utf-8")

    gz_size = len(gzip.compress(OUT_PATH.read_bytes(), compresslevel=9))
    print(f"Recovered: {len(recovered)} cards -> {OUT_PATH} (gzip -9: {gz_size:,} B)")
    print("By series:", dict(Counter(r["series"] for r in recovered)))
    print(f"Manual visual reads: {len(MANUAL_CARDS)}, New reprints: {new_reprints}, Total reprints: {len(reprints)}")


if __name__ == "__main__":
    main()
