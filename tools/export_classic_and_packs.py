#!/usr/bin/env python3
"""1. Auto-correct verified OCR / anti-filter typos across all playable JSON files
   (e.g. 木仓->枪, 弓单->弹, 申一海格力斯->神—海格力斯, －->—, 。。->。,
    and strip duplicated legacy card-lookup header lines like 'KS-113(稀有度：SP)—— ...').
2. Promote clear, image-backed Classic sets (SA/WD/AS/DF/FH/QX/KS/MR) and small/promo
   packs (P1/P2/P3/SP/GG/SS/JX/SX/EL/S1/S2/S3/S10/PN/BX/PA/ST1/4TH/5TH/6TH/CB/T0/T2/TW/YY)
   into data/cards/classic_and_packs.json and merge exact-name reprints into reprints.json.
3. Shelve ambiguous/unparsed/empty-text/no-image cards into docs/cards/shelved_cards_list.md.
"""

from __future__ import annotations

import gzip
import json
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import compile_card_effects as comp
import reviewed_prints

PRINTS_PATH = ROOT / "data/cards/prints.json"
EXPANSION_PATH = ROOT / "data/cards/expansion.json"
G1G2_PATH = ROOT / "data/cards/g1g2.json"
M_SERIES_PATH = ROOT / "data/cards/m_series.json"
PRECONS_PATH = ROOT / "data/cards/precons.json"
CATALOG_PATH = ROOT / "data/cards/catalog_cards.json"
REPRINTS_PATH = ROOT / "data/cards/reprints.json"
OUT_PACKS = ROOT / "data/cards/classic_and_packs.json"
OUT_SHELVED = ROOT / "docs/cards/shelved_cards_list.md"

CLASSIC_SERIES = {"SA", "WD", "AS", "DF", "FH", "QX", "KS", "MR"}
SMALL_PACK_SERIES = {
    "P1", "P2", "P3", "SP", "GG", "SS", "JX", "SX", "EL",
    "S1", "S2", "S3", "S10", "PN", "BX", "PA", "ST1",
    "4TH", "5TH", "6TH", "CB", "T0", "T2", "TW", "YY",
}
TARGET_SERIES = CLASSIC_SERIES | SMALL_PACK_SERIES

# Safe, unambiguous typo & anti-censorship corrections
TYPO_MAP = [
    ("申一海格力斯", "神—海格力斯"),
    ("木仓", "枪"),
    ("弓单", "弹"),
    ("战瑰", "战魂"),
    ("战愧", "战魂"),
    ("魔珐", "魔法"),
    ("魔泫", "魔法"),
    ("墓弛", "墓地"),
    ("移回手稗", "移回手牌"),
    ("特怔", "特征"),
    ("持征", "特征"),
    ("瞬问", "瞬间"),
    ("破环", "破坏"),
    ("游戍", "游戏"),
    ("造戊", "造成"),
    ("造 成", "造成"),
    ("－", "—"),
    ("。。", "。"),
    (",,", "，"),
    ("，，", "，"),
    ("；；", "；"),
    ("（ ", "（"),
    (" ）", "）"),
    ("『 ", "『"),
    (" 』", "』"),
]

# Strip legacy lookup duplicated header embedded in effect text, e.g.:
# "KS-113(稀有度：SP)—— 力天使-狄兰(灵枪装备) ——支付费用:2火1无"
LEGACY_HDR_RE = re.compile(
    r"[A-Za-z0-9]+-\d+(?:-[A-Za-z0-9]+)?[（(]稀有度[：:][^）)]+[）)]——.*?——支付费用[：:][^\n规则触发起动自动]*"
)
MULTI_SPACE_RE = re.compile(r"[ \t]{2,}")


def fix_typos(text: str, counter: Counter) -> str:
    if not text:
        return text
    out = text
    for bad, good in TYPO_MAP:
        if bad in out:
            counter[f"{bad}->{good}"] += out.count(bad)
            out = out.replace(bad, good)
    # Remove duplicated legacy header chunk
    new_out, n_hdr = LEGACY_HDR_RE.subn("", out)
    if n_hdr:
        counter["strip_legacy_header"] += n_hdr
        out = new_out
    # Collapse repeated horizontal spaces per line
    lines = [MULTI_SPACE_RE.sub(" ", ln).strip() for ln in out.splitlines()]
    cleaned = "\n".join(ln for ln in lines if ln).strip()
    return cleaned


def main() -> None:
    typo_stats: Counter = Counter()

    # Step 1: Fix typos across all existing playable data JSONs
    all_files = [PRINTS_PATH, EXPANSION_PATH, G1G2_PATH, M_SERIES_PATH, PRECONS_PATH, CATALOG_PATH]
    for path in all_files:
        if not path.is_file():
            continue
        rows = json.loads(path.read_text(encoding="utf-8"))
        changed = 0
        for r in rows:
            for key in ("name", "effect", "flavor"):
                val = r.get(key)
                if isinstance(val, str):
                    fixed = fix_typos(val, typo_stats)
                    if fixed != val:
                        r[key] = fixed
                        changed += 1
        if changed:
            indent = None if path.name == "catalog_cards.json" else 2
            seps = (",", ":") if path.name == "catalog_cards.json" else None
            path.write_text(json.dumps(rows, ensure_ascii=False, indent=indent, separators=seps), encoding="utf-8")
        print(f"Typo pass {path.name}: {changed} fields updated")

    print("Typo fixes summary:", dict(typo_stats.most_common()))

    # Step 2: Load core pools for reprint matching
    core_rows = []
    for p in (PRINTS_PATH, EXPANSION_PATH, G1G2_PATH, M_SERIES_PATH, PRECONS_PATH):
        if p.is_file():
            core_rows.extend(json.loads(p.read_text(encoding="utf-8")))
    core_by_name: dict[str, dict] = {}
    for r in core_rows:
        if r["name"] not in core_by_name:
            core_by_name[r["name"]] = r

    reprints: dict[str, str] = json.loads(REPRINTS_PATH.read_text(encoding="utf-8")) if REPRINTS_PATH.is_file() else {}
    catalog_rows: list[dict] = json.loads(CATALOG_PATH.read_text(encoding="utf-8"))

    promoted: list[dict] = []
    shelved: list[tuple[str, str, str, str, str]] = []  # (series, id, name, reason, snippet)
    new_reprints = 0

    for card in catalog_rows:
        cid = str(card.get("id", "")).strip()
        series = str(card.get("series", "")).strip()
        name = str(card.get("name", "")).strip()
        eff = str(card.get("effect", "") or "").strip()
        has_img = bool(card.get("has_image", False))
        compile_res = comp.compile_card(card)
        status = compile_res["status"]

        # Exact-name reprint check against already-implemented cards
        canonical = core_by_name.get(name)
        is_reprint = False
        if canonical is not None and series in TARGET_SERIES and has_img:
            target_id = str(canonical.get("reprint_of") or canonical["id"])
            card["reprint_of"] = target_id
            reprints[cid] = target_id
            is_reprint = True
            new_reprints += 1
            if canonical["type"] == "持续魔法" and card["type"] == "魔法":
                card["type"] = "持续魔法"

        # Decide promote vs shelve
        if series not in TARGET_SERIES:
            reason = "缺少效果正文（待补卡文）" if not eff else ("缺少卡图" if not has_img else "暂未归入主系列")
            shelved.append((series, cid, name, reason, eff[:70].replace("\n", " / ")))
            continue
        if not has_img:
            shelved.append((series, cid, name, "缺少卡图文件", eff[:70].replace("\n", " / ")))
            continue
        if not is_reprint and not eff:
            # Pure vanilla without effect text in classic/small packs: shelve if data_status is missing
            if card.get("data_status") == "missing":
                shelved.append((series, cid, name, "文本缺失待核", ""))
                continue
        if not is_reprint and status == "unparsed":
            shelved.append((series, cid, name, "效果较特殊/模糊（暂搁置）", eff[:80].replace("\n", " / ")))
            continue

        card["extra"] = (card.get("type") == "阵型")
        promoted.append(card)

    # Also list unparsed cards from m_series & precons in the shelved report for transparency
    for src_name, path in [("m_series", M_SERIES_PATH), ("precons", PRECONS_PATH)]:
        for r in json.loads(path.read_text(encoding="utf-8")):
            if r.get("reprint_of"):
                continue
            st = comp.compile_card(r)["status"]
            # M14-70 is implemented by core/PrintExtraRules.gd.
            if st == "unparsed" and r["id"] != "M14-70":
                shelved.append((r["series"], r["id"], r["name"], f"{src_name} 特殊异能待手写", str(r.get("effect", ""))[:80].replace("\n", " / ")))

    if OUT_PACKS.is_file():
        promoted = reviewed_prints.merge_catalog(promoted, json.loads(OUT_PACKS.read_text(encoding="utf-8")))
    reviewed_prints.apply(promoted, "classic_and_packs", reprints)
    restored = {row["id"] for row in promoted}
    shelved = [item for item in shelved if item[1] not in restored]
    promoted.sort(key=lambda r: (r["series"], r["id"]))
    OUT_PACKS.write_text(json.dumps(promoted, ensure_ascii=False, indent=2), encoding="utf-8")
    REPRINTS_PATH.write_text(json.dumps(dict(sorted(reprints.items())), ensure_ascii=False, indent=2), encoding="utf-8")

    # Write clean, readable shelved report
    by_reason: dict[str, list] = defaultdict(list)
    for item in shelved:
        by_reason[item[3]].append(item)

    md = [
        "# 搁置与待核卡牌清单",
        "",
        "本清单汇总**效果不够明确、OCR 残缺、缺少效果正文、缺图或需定制特殊规则**而暂时搁置的卡牌（未强行塞入不准确的逻辑）。",
        "",
        f"- 本次新增升格实卡：**`{len(promoted)}` 张**（经典老卡 + 小卡包，写入 `data/cards/classic_and_packs.json`；新增同名复刻 `{new_reprints}` 张，总复刻 `{len(reprints)}` 张）",
        f"- 本次自动纠正错别字/防和谐拆字：**`{sum(typo_stats.values())}` 处**（含 `木仓→枪`、`弓单→弹`、`申一海格力斯→神—海格力斯`、`－→—`、`。。→。` 及剥离旧查卡器重复头）",
        f"- 当前搁置合计：**`{len(shelved)}` 张**",
        "",
        "## 按搁置原因统计",
        "",
        "| 原因 | 数量 |",
        "|---|---:|",
    ]
    for reason, items in sorted(by_reason.items(), key=lambda kv: -len(kv[1])):
        md.append(f"| {reason} | {len(items)} |")

    # Series breakdown for missing text
    miss_by_s = Counter(it[0] for it in shelved if "缺少效果正文" in it[3] or "文本缺失" in it[3])
    if miss_by_s:
        md.extend(["", "## 缺效果正文系列分布", "", "| 系列 | 张数 |", "|---|---:|"])
        for s, n in miss_by_s.most_common():
            md.append(f"| `{s}` | {n} |")

    # Full list of ambiguous/special unparsed cards (excluding massive GT empty list)
    md.extend(["", "## 效果特殊 / 模糊暂搁置明细（含卡号与原文摘要）", "", "| 系列 | 卡号 | 卡名 | 原因 | 原文摘要 |", "|---|---|---|---|---|"])
    shown = 0
    for series, cid, name, reason, snippet in sorted(shelved):
        if "缺少效果正文" in reason:
            continue
        safe_snip = snippet.replace("|", "\\|")
        md.append(f"| `{series}` | `{cid}` | {name} | {reason} | {safe_snip} |")
        shown += 1
    md.append("")
    md.append(f"> 注：另有 **{sum(1 for it in shelved if '缺少效果正文' in it[3])} 张**（主要为 `GT` 174、`S7` 38、`S4` 9、`S6` 6、`S5` 4）完全缺少效果正文，待补录卡文后再编译入池。")

    OUT_SHELVED.write_text("\n".join(md) + "\n", encoding="utf-8")

    gz_size = len(gzip.compress(OUT_PACKS.read_bytes(), compresslevel=9))
    print(f"\nPromoted classic+packs: {len(promoted)} cards -> {OUT_PACKS} (gzip -9: {gz_size:,} B)")
    print("By series:", dict(sorted(Counter(r["series"] for r in promoted).items())))
    print(f"Shelved report: {len(shelved)} entries ({shown} detailed) -> {OUT_SHELVED}")


if __name__ == "__main__":
    main()
