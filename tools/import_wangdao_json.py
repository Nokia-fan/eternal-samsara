#!/usr/bin/env python3
"""Convert 'docs/cards/sources/永恒之轮王道全牌表 3.xls' into clean structured JSON
at 'docs/cards/lookup/wangdao_cards.json'.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

import xlrd

ROOT = Path(__file__).resolve().parents[1]
XLS_PATH = ROOT / "docs" / "cards" / "sources" / "永恒之轮王道全牌表 3.xls"
OUT_PATH = ROOT / "docs" / "cards" / "lookup" / "wangdao_cards.json"

ELEMENTS = ("无", "光", "暗", "水", "火", "风", "地")


def _num(val):
    if val is None or val == "":
        return None
    if isinstance(val, (int, float)):
        return int(val) if float(val).is_integer() else val
    s = str(val).strip()
    if re.match(r"^-?\d+\.0$", s):
        return int(float(s))
    if re.match(r"^-?\d+$", s):
        return int(s)
    return s or None


def _colorize_inline_mana(text: str) -> str:
    """Convert plain Wangdao inline mana specs like '2暗2无→' or '1火变幻' into '[暗2][无2]→' / '[火1]变幻'."""
    def repl_group(m):
        chunk = m.group(1)
        suffix = m.group(2)
        orbs = re.sub(r"(\d{1,2}|X)(无|光|暗|水|火|风|地)", r"[\2\1]", chunk)
        return orbs + suffix

    # Replace mana runs immediately before → or 变幻
    text = re.sub(r"((?:(?:\d{1,2}|X)(?:无|光|暗|水|火|风|地))+)\s*(→|变幻)", repl_group, text)
    return text


_KW_RE = re.compile(
    r"(?:场上唯一|卡组唯一|回合唯一|[『「【][^』」】]+[』」】]\s*唯一|[『「【][^』」】]+[』」】]\s*限定|[『「【][^』」】]+[』」】]\s*载具\s*[（(]\s*\d+\s*[）)]|非[『「【][^』」】]+[』」】]\s*限定|载具\s*[（(]\s*\d+\s*[）)]|(?:\[[火水风地光暗无]\d+\])+\s*变幻\s*[『「【][^』」】]+[』」】]|变幻\s*[『「【][^』」】]+[』」】]|魔法抗性\s*[（(]\s*[\dX]+\s*[）)]|再生\s*[（(]\s*[\dX]+\s*[）)]|灵魂武装|额外构筑|虔诚|圣域|瞬间|闪现|突袭|防守|先攻|飞翔|进击|持续|埋伏|军团\s*[（(]\s*\d+\s*[）)]|护盾\s*[（(]\s*[\dX]+\s*[）)])"
)

_SKILL_SPLIT_RE = re.compile(r"[（(\[【]?\s*(触发|起动\s*\d*|自动|规则|灵石)\s*[）)\]】]?\s*[：:→]*\s*")


def parse_wangdao_effect(effect_raw: str) -> tuple[list[str], list[dict]]:
    text = _colorize_inline_mana(str(effect_raw or "").strip())
    if not text:
        return [], []

    # Separate leading keywords from the first skill tag (触发/起动/自动/规则/灵石)
    first_tag = _SKILL_SPLIT_RE.search(text)
    if first_tag:
        # Check if tag is inside parentheses like （触发） or at start/after space
        prefix = text[:first_tag.start()].strip()
        body = text[first_tag.start():].strip()
    else:
        prefix = text
        body = ""

    keywords: list[str] = []
    if prefix:
        # Check if prefix is purely keywords/restrictions
        matches = [m.group(0).strip() for m in _KW_RE.finditer(prefix)]
        if matches and len("".join(matches)) >= len(re.sub(r"\s+", "", prefix)) * 0.65:
            for kw in matches:
                if kw not in keywords:
                    keywords.append(kw)
        else:
            # Spell with keywords followed by plain effect text
            lead_m = re.match(r"^((?:" + _KW_RE.pattern + r"\s*)+)(.*)$", prefix)
            if lead_m and lead_m.group(1).strip():
                for kw in _KW_RE.findall(lead_m.group(1)):
                    kw = kw.strip()
                    if kw and kw not in keywords:
                        keywords.append(kw)
                rem = lead_m.group(2).strip()
                if rem:
                    body = (rem + "\n" + body).strip()
            elif not body:
                body = prefix
            else:
                keywords.append(prefix)

    skills: list[dict] = []
    if body:
        # Split strictly on parenthesized/bracketed skill headers like （触发）： / （起动1）： / （自动）： / （规则）：
        tokens = re.split(r"([（(\[【]\s*(?:触发|起动\s*\d*|自动|规则)\s*[）)\]】]\s*[：:]?)", body)
        if len(tokens) == 1:
            skills.append({"kind": "效果", "text": body.strip()})
        else:
            head = tokens[0].strip()
            if head:
                skills.append({"kind": "效果", "text": head})
            for i in range(1, len(tokens), 2):
                tag = tokens[i]
                content = tokens[i + 1].strip() if i + 1 < len(tokens) else ""
                m = re.search(r"(触发|起动\s*\d*|自动|规则)", tag)
                kind = re.sub(r"\s+", "", m.group(1)) if m else "效果"
                if content:
                    skills.append({"kind": kind, "text": content})
    return keywords, skills


def split_traits(raw: str) -> list[str]:
    s = str(raw or "").strip()
    if not s or s in ("无", "-"):
        return []
    parts = [p.strip() for p in re.split(r"[\s、，,/]+", s) if p.strip()]
    return parts


def main() -> None:
    book = xlrd.open_workbook(str(XLS_PATH))
    sh = book.sheet_by_name("永恒之轮王道版全牌表2020-02-17")
    records: dict[str, dict] = {}
    duplicates: dict[str, list[dict]] = {}

    for r in range(1, sh.nrows):
        cid = str(sh.cell_value(r, 0) or "").strip().upper()
        if not cid or cid == "0.0":
            continue
        name = str(sh.cell_value(r, 1) or "").strip()
        series = str(sh.cell_value(r, 2) or "").strip().upper()
        rarity = str(sh.cell_value(r, 3) or "").strip()
        ctype = str(sh.cell_value(r, 4) or "").strip()
        element = str(sh.cell_value(r, 5) or "").strip()

        cost: dict[str, int] = {}
        for idx, el in enumerate(ELEMENTS):
            v = _num(sh.cell_value(r, 6 + idx))
            if isinstance(v, int) and v > 0:
                cost[el] = v
        total_cost = _num(sh.cell_value(r, 13))
        traits = split_traits(sh.cell_value(r, 14))
        ap = _num(sh.cell_value(r, 15))
        dp = _num(sh.cell_value(r, 16))
        effect_raw = str(sh.cell_value(r, 17) or "").strip()
        flavor = str(sh.cell_value(r, 18) or "").strip()
        keywords, skills = parse_wangdao_effect(effect_raw)

        entry = {
            "id": cid,
            "name": name,
            "series": series,
            "rarity": rarity,
            "type": ctype,
            "element": element,
            "cost": cost,
            "total_cost": total_cost if isinstance(total_cost, int) else None,
            "traits": traits,
            "ap": ap if isinstance(ap, int) else None,
            "dp": dp if isinstance(dp, int) else None,
            "keywords": keywords,
            "skills": skills,
            "flavor": flavor,
            "effect_raw": effect_raw,
        }
        if cid in records:
            duplicates.setdefault(cid, []).append(entry)
        else:
            records[cid] = entry

    OUT_PATH.write_text(json.dumps(records, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"Wrote {len(records)} unique Wangdao cards to {OUT_PATH} ({len(duplicates)} duplicate IDs preserved as alt variants)")
    for sample_id in ("M9-01", "G2-99", "G2-151", "G2-150", "M4-67", "P1-50", "M6-96"):
        if sample_id in records:
            x = records[sample_id]
            print(f"  {sample_id}: {x['name']} | {x['type']}/{x['element']} | cost={x['cost']} | {x['ap']}/{x['dp']} | tr={x['traits']} | kws={x['keywords']} | skills={len(x['skills'])}")


if __name__ == "__main__":
    main()
