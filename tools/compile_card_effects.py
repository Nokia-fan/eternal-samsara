#!/usr/bin/env python3
"""Compile all imported non-core card effect texts into structured atomic DSL ops.

Reads:
  - data/cards/g1g2.json       (339 cards)
  - data/cards/m_series.json   (1,172 cards)
  - data/cards/catalog_cards.json (2,338 cards)

Writes:
  - data/cards/compiled_effects.json  (structured atomic rules keyed by card id)
  - docs/cards/effect_coverage_report.md (transparent exact/partial/unparsed breakdown)
"""

from __future__ import annotations

import gzip
import json
import re
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCES = [
    ("prints_m8", ROOT / "data/cards/prints.json"),
    ("g1g2", ROOT / "data/cards/g1g2.json"),
    ("m_series", ROOT / "data/cards/m_series.json"),
    ("precons", ROOT / "data/cards/precons.json"),
    ("classic", ROOT / "data/cards/classic_and_packs.json"),
    ("s4_s7_gt", ROOT / "data/cards/s4_s7_gt.json"),
    ("catalog", ROOT / "data/cards/catalog_cards.json"),
]
OUT_JSON = ROOT / "data/cards/compiled_effects.json"
OUT_REPORT = ROOT / "docs/cards/effect_coverage_report.md"

CN_NUM = {
    "零": 0, "一": 1, "二": 2, "两": 2, "三": 3, "四": 4, "五": 5,
    "六": 6, "七": 7, "八": 8, "九": 9, "十": 10, "十一": 11, "十二": 12,
}

KEYWORDS_KNOWN = {
    "场上唯一", "瞬间", "突袭", "闪现", "先攻", "防守", "进击", "飞翔", "飞行",
    "虔诚", "持续", "魔法免疫", "战斗抗性", "穿透", "狙击", "潜行",
}


def parse_num(token: str) -> int:
    token = token.strip()
    if token.isdigit():
        return int(token)
    return CN_NUM.get(token, 1)


def extract_quoted_filter(text: str, prefix_pattern: str) -> str:
    m = re.search(prefix_pattern + r"[『「\"']([^』」\"']+)[』」\"']", text)
    return m.group(1).strip() if m else ""


def parse_cost_prefix(clause: str) -> tuple[dict, str]:
    """Extract simple costs before '，然后，' or '→' in activated/rule clauses."""
    cost: dict = {}
    body = clause
    # Split on arrow or "然后"
    if "→" in clause:
        left, right = clause.split("→", 1)
        body = right.strip()
        if "舍弃此卡" in left or "舍弃这张" in left:
            cost["discard_self"] = True
        if "破坏此卡" in left:
            cost["destroy_self"] = True
        if "移出游戏" in left and "此卡" in left:
            cost["banish_self"] = True
        if "移回手牌" in left and "此卡" in left:
            cost["bounce_self"] = True
        if "墓地" in left and "移出游戏" in left:
            cost["banish_grave"] = True
        if "舍弃" in left and "手牌" in left and "此卡" not in left:
            cost["discard_hand"] = 1
        m_mana = re.findall(r"([火水风地光暗无])\s*(\d+)", left)
        if not m_mana:
            m_mana = [(el, num) for num, el in re.findall(r"(\d+)\s*([火水风地光暗无])", left)]
        if m_mana:
            cost["mana"] = {k: int(v) for k, v in m_mana}
    elif "，然后，" in clause or ",然后," in clause:
        sep = "，然后，" if "，然后，" in clause else ",然后,"
        left, right = clause.split(sep, 1)
        # Only treat left as cost if it's clearly a self-cost action
        if "破坏此卡" in left:
            cost["destroy_self"] = True
            body = right.strip()
        elif "把此卡移回" in left or "将此卡移回" in left:
            cost["bounce_self"] = True
            body = right.strip()
        elif "把此卡移出游戏" in left or "将此卡移出游戏" in left:
            cost["banish_self"] = True
            body = right.strip()
        elif "把此卡移到我方法力区" in left or "将此卡放置进我方法力区" in left:
            cost["self_to_mana"] = True
            body = right.strip()
        elif "墓地" in left and "移出游戏" in left:
            cost["banish_grave"] = True
            t = extract_quoted_filter(left, r"特征")
            if t:
                cost["banish_grave_trait"] = t
            if "魔法" in left:
                cost["banish_grave_type"] = "魔法"
            elif "战魂" in left:
                cost["banish_grave_type"] = "战魂"
            body = right.strip()
        elif "舍弃我方的一张手牌" in left or "舍弃一张手牌" in left or "从手牌舍弃一张" in left:
            cost["discard_hand"] = 1
            body = right.strip()
        elif "舍弃我方卡组顶的" in left:
            m = re.search(r"卡组顶的([一二两三四五\d]+)张", left)
            cost["mill_top"] = parse_num(m.group(1)) if m else 1
            body = right.strip()
    return cost, body


def compile_ops(body: str) -> list[dict]:
    """Compile a rule effect body into a list of atomic operations."""
    ops: list[dict] = []
    # Normalize punctuation spacing
    t = body.replace("。", "。 ").replace("，然后，", "， ")

    # 1. Damage operations
    m_dmg_all = re.search(r"对对方(?:场上(?:的)?)?(?:所有|全体)战魂(?:各)?造成\s*(\d+)\s*点", t)
    if m_dmg_all:
        ops.append({"op": "DAMAGE_ALL_ENEMY_UNITS", "amount": int(m_dmg_all.group(1))})
    else:
        m_dmg = re.search(r"对([^，。]{0,24})造成\s*(\d+)\s*点", t)
        if m_dmg:
            tgt_txt = m_dmg.group(1)
            amt = int(m_dmg.group(2))
            if "所有战魂" in tgt_txt or "全体战魂" in tgt_txt:
                ops.append({"op": "DAMAGE_ALL_UNITS", "amount": amt})
            elif "我方玩家" in tgt_txt:
                ops.append({"op": "DAMAGE_PLAYER", "target": "SELF", "amount": amt})
            elif "对方玩家" in tgt_txt or "对手" in tgt_txt:
                ops.append({"op": "DAMAGE_PLAYER", "target": "OPPONENT", "amount": amt})
            elif "一位玩家" in tgt_txt and "战魂" not in tgt_txt:
                ops.append({"op": "DAMAGE_PLAYER", "target": "CHOOSE", "amount": amt})
            elif "战魂" in tgt_txt and "玩家" in tgt_txt:
                ops.append({"op": "DAMAGE_UNIT_OR_PLAYER", "amount": amt})
            elif "战魂" in tgt_txt:
                scope = "ENEMY" if "对方" in tgt_txt else ("ALLY" if "我方" in tgt_txt else "ANY")
                ops.append({"op": "DAMAGE_UNIT", "scope": scope, "amount": amt})
            elif "玩家" in tgt_txt:
                ops.append({"op": "DAMAGE_PLAYER", "target": "OPPONENT", "amount": amt})

    # 2. Summon token
    m_tok = re.search(r"指示物[（(]([^）)]+)[）)]", t)
    if m_tok and ("放置" in t or "产生" in t):
        spec = m_tok.group(1)
        m_ap = re.search(r"攻(?:击力?)?\s*(\d+)", spec)
        m_dp = re.search(r"防(?:御力?)?\s*(\d+)", spec)
        m_el = re.search(r"([火水风地光暗无])属性", spec)
        m_tr = re.search(r"特征[：:]\s*([^、，,）)\s]+)", spec)
        m_nm = re.search(r"一个([^指\s]{1,8})指示物", t)
        ops.append({
            "op": "SPAWN_TOKEN",
            "name": (m_nm.group(1) + "指示物") if m_nm else "指示物",
            "ap": int(m_ap.group(1)) if m_ap else 1,
            "dp": int(m_dp.group(1)) if m_dp else 1,
            "element": m_el.group(1) if m_el else "无",
            "trait": m_tr.group(1) if m_tr else "",
        })

    # 3. Search deck / scry top
    m_scry = re.search(r"检视(?:我方)?卡组(?:顶的?([一二两三四五六七八九十\d]+)张牌?)?[^。]{0,60}?(?:加入(?:我方)?手牌|放置进|舍弃)", t)
    if m_scry:
        top_n = parse_num(m_scry.group(1)) if m_scry.group(1) else 0
        op: dict = {"op": "SEARCH_DECK", "top": top_n}
        trait = extract_quoted_filter(t, r"特征")
        name_kw = extract_quoted_filter(t, r"名称(?:叙述)?(?:含有|包含)")
        if not name_kw and not trait:
            m_exact = re.search(r"选择一张[『「]([^』」]+)[』」]", t)
            if m_exact:
                name_kw = m_exact.group(1).strip()
        if trait:
            op["trait"] = trait
            both = re.search(r"特征[『「]([^』」]+)[』」](?:和|且|与)[『「]([^』」]+)[』」]", m_scry.group(0))
            if both:
                op["traits_all"] = list(both.groups())
        if name_kw:
            op["name_contains"] = name_kw
        if "魔法" in m_scry.group(0) and "战魂" not in m_scry.group(0):
            op["card_type"] = "魔法"
        elif "载具" in m_scry.group(0):
            op["card_type"] = "载具"
        elif "战魂" in m_scry.group(0):
            op["card_type"] = "战魂"
        m_el = re.search(r"([火水风地光暗])属性", m_scry.group(0))
        if m_el:
            op["element"] = m_el.group(1)
        if "法力区" in m_scry.group(0):
            op["dest"] = "MANA"
        elif "战区" in m_scry.group(0) or "进场" in m_scry.group(0):
            op["dest"] = "BOARD"
        elif "舍弃" in m_scry.group(0) and "手牌" not in m_scry.group(0):
            op["dest"] = "GRAVE"
        else:
            op["dest"] = "HAND"
        ops.append(op)

    # 4. Graveyard recover / revive
    if "墓地" in t and ("移回手牌" in t or "加入手牌" in t):
        op = {"op": "RECOVER_GRAVE"}
        trait = extract_quoted_filter(t, r"特征")
        name_kw = extract_quoted_filter(t, r"名称(?:叙述)?含有")
        if trait:
            op["trait"] = trait
        if name_kw:
            op["name_contains"] = name_kw
        if "魔法" in t and "战魂" not in t:
            op["card_type"] = "魔法"
        elif "战魂" in t and "魔法" not in t:
            op["card_type"] = "战魂"
        ops.append(op)
    elif "墓地" in t and ("放置进" in t or "放置到" in t) and ("战区" in t or "进场" in t or "攻击区" in t or "防守区" in t):
        op = {"op": "REVIVE_GRAVE"}
        trait = extract_quoted_filter(t, r"特征")
        if trait:
            op["trait"] = trait
        if "攻击区" in t:
            op["zone"] = "ATK"
        elif "防守区" in t:
            op["zone"] = "DEF"
        m_cost = re.search(r"合计法力费用\s*(\d+)\s*以下", t)
        if m_cost:
            op["max_cost"] = int(m_cost.group(1))
        ops.append(op)
    elif "手牌" in t and ("放置进" in t or "放置到" in t) and ("战区" in t or "进场" in t or "攻击区" in t or "防守区" in t):
        op = {"op": "SUMMON_FROM_HAND"}
        trait = extract_quoted_filter(t, r"特征")
        if trait:
            op["trait"] = trait
        m_cost = re.search(r"合计法力费用\s*(\d+)\s*以下", t)
        if m_cost:
            op["max_cost"] = int(m_cost.group(1))
        ops.append(op)

    # 5. Banish unit / grave (strip trigger phrases like "移出游戏时" / "被移出游戏")
    t_banish = re.sub(r"(?:被舍弃或)?(?:被)?移出游戏(?:时|的场合|之后|后)", "", t)
    if "移出游戏" in t_banish:
        if "墓地" in t_banish:
            op = {"op": "BANISH_GRAVE", "scope": "OPPONENT" if "对方墓地" in t_banish else "ANY"}
            ops.append(op)
        elif "战魂" in t_banish:
            scope = "ENEMY" if "对方" in t_banish else ("ALLY" if "我方" in t_banish else "ANY")
            ops.append({"op": "BANISH_UNIT", "scope": scope})
        elif "此卡" in t_banish:
            ops.append({"op": "BANISH_SELF"})

    # 6. Destroy unit / magic / formation (strip negative/trigger clauses so we never invert meaning)
    t_destroy = re.sub(r"(?:不能被(?:伤害|效果|战斗)?破坏|不会(?:被)?破坏|每破坏|被(?:对方|我方|卡牌)?(?:效果)?破坏(?:时|的场合)?|此卡(?:因[^，。]*)?破坏(?:时|的场合)?|破坏(?:时|的场合|无效|了))", "", t)
    if "破坏" in t_destroy:
        if "所有" in t_destroy and "对方" in t_destroy and "战魂" in t_destroy:
            ops.append({"op": "DESTROY_ALL_ENEMY_UNITS"})
        elif "魔法" in t_destroy:
            scope = "ENEMY" if "对方" in t_destroy else "ANY"
            op = {"op": "DESTROY_MAGIC", "scope": scope}
            m_mc = re.search(r"合计法力费用\s*(\d+)", t_destroy)
            if m_mc:
                op["exact_cost"] = int(m_mc.group(1))
            ops.append(op)
        elif "战魂" in t_destroy and not any(o["op"] in ("DAMAGE_UNIT", "DAMAGE_ALL_ENEMY_UNITS", "DAMAGE_ALL_UNITS") for o in ops):
            scope = "ENEMY" if "对方" in t_destroy else ("ALLY" if "我方" in t_destroy else "ANY")
            op = {"op": "DESTROY_UNIT", "scope": scope}
            m_dc = re.search(r"合计法力费用\s*(\d+)\s*以下", t_destroy)
            if m_dc:
                op["max_cost"] = int(m_dc.group(1))
            ops.append(op)
        elif "此卡" in t_destroy and not any(o["op"] == "DESTROY_SELF" for o in ops):
            ops.append({"op": "DESTROY_SELF"})

    # 7. Bounce unit to hand
    if ("移回手牌" in t or "移回其拥有者手牌" in t or "移回拥有者手牌" in t) and "墓地" not in t and "法力区" not in t:
        if "对方" in t and ("所有" in t or "全体" in t) and "战魂" in t:
            ops.append({"op": "BOUNCE_ALL_ENEMY_UNITS"})
        elif "战魂" in t:
            scope = "ENEMY" if "对方" in t else ("ALLY" if "我方" in t else "ANY")
            ops.append({"op": "BOUNCE_UNIT", "scope": scope})
        elif "此卡" in t:
            ops.append({"op": "BOUNCE_SELF"})

    # 7b. Move enemy unit to deck bottom or mana zone
    if "移回卡组底" in t and "战魂" in t:
        scope = "ENEMY" if "对方" in t else ("ALLY" if "我方" in t else "ANY")
        ops.append({"op": "BOUNCE_TO_DECK_BOTTOM", "scope": scope})
    if "战魂移到" in t and "法力区" in t:
        scope = "ENEMY" if "对方" in t else ("ALLY" if "我方" in t else "ANY")
        ops.append({"op": "UNIT_TO_MANA", "scope": scope})
    if "卡组底的" in t and "加入手牌" in t:
        m_bot = re.search(r"卡组底的([一二两三四五\d]+)张", t)
        ops.append({"op": "DRAW_BOTTOM", "amount": parse_num(m_bot.group(1)) if m_bot else 1})

    # 8. Buff AP/DP (supports both "+1/+0" and classic "攻击力+1和防御力-1")
    m_buff = re.search(r"([+-]\d+)\s*/\s*([+-]\d+)", t)
    if m_buff:
        ap_d, dp_d = int(m_buff.group(1)), int(m_buff.group(2))
        if "所有" in t and "我方" in t and "战魂" in t:
            ops.append({"op": "BUFF_ALL_ALLIES", "ap": ap_d, "dp": dp_d})
        elif "此卡" in t:
            ops.append({"op": "BUFF_SELF", "ap": ap_d, "dp": dp_d})
        else:
            scope = "ENEMY" if ("对方" in t and ap_d < 0) else "ALLY"
            ops.append({"op": "BUFF_UNIT", "scope": scope, "ap": ap_d, "dp": dp_d})
    elif "攻击力+" in t or "攻击力-" in t or "防御力+" in t or "防御力-" in t:
        m_ap = re.search(r"攻击力([+-]\d+)", t)
        m_dp = re.search(r"防御力([+-]\d+)", t)
        ap_d = int(m_ap.group(1)) if m_ap else 0
        dp_d = int(m_dp.group(1)) if m_dp else 0
        if (ap_d != 0 or dp_d != 0) and "发生战斗的战魂" not in t:
            if "此卡" in t:
                ops.append({"op": "BUFF_SELF", "ap": ap_d, "dp": dp_d})
            elif "所有战魂" in t and "我方" not in t.replace("我方回合结束时", ""):
                ops.append({"op": "BUFF_ALL_UNITS", "ap": ap_d, "dp": dp_d})
            elif "所有" in t and "战魂" in t:
                ops.append({"op": "BUFF_ALL_ALLIES", "ap": ap_d, "dp": dp_d})
            else:
                op_b: dict = {"op": "BUFF_UNIT", "scope": "ENEMY" if ("对方" in t and (ap_d < 0 or dp_d < 0)) else "ALLY", "ap": ap_d, "dp": dp_d}
                tr_b = extract_quoted_filter(t, r"特征")
                if tr_b:
                    op_b["trait"] = tr_b
                ops.append(op_b)

    # 8b. Classic extra ops: destroy formation, move to specific zone, grant keyword, search top N generic
    if "破坏" in t and "阵型" in t and not any(o["op"] == "DESTROY_FORMATION" for o in ops):
        ops.append({"op": "DESTROY_FORMATION"})
    if "移动到防守区" in t:
        op_mz: dict = {"op": "MOVE_ZONE", "scope": "SELF" if "此卡" in t else "ALLY", "dest": "DEF"}
        tr_mz = extract_quoted_filter(t, r"特征")
        if tr_mz:
            op_mz["trait"] = tr_mz
        ops.append(op_mz)
    elif "移动到攻击区" in t:
        op_mz = {"op": "MOVE_ZONE", "scope": "SELF" if "此卡" in t else "ALLY", "dest": "ATK"}
        tr_mz = extract_quoted_filter(t, r"特征")
        if tr_mz:
            op_mz["trait"] = tr_mz
        ops.append(op_mz)
    elif "移动到另外一个战区" in t or "移动到其控制者的另外一个战区" in t:
        op_mz = {"op": "MOVE_ZONE", "scope": "ALLY" if "我方" in t else "ANY"}
        m_mc_z = re.search(r"合计法力费用\s*(\d+)\s*以下", t)
        if m_mc_z:
            op_mz["max_cost"] = int(m_mc_z.group(1))
        ops.append(op_mz)
    if "把场上一张魔法移回拥有者的卡组底" in t:
        ops.append({"op": "BOUNCE_MAGIC_TO_BOTTOM"})
    m_heal_u = re.search(r"治疗([^，。]{0,24})战魂所受的\s*(\d+)\s*点伤害", t)
    if m_heal_u:
        op_hu: dict = {"op": "HEAL_UNIT", "amount": int(m_heal_u.group(2))}
        tr_hu = extract_quoted_filter(m_heal_u.group(1), r"特征")
        if tr_hu:
            op_hu["trait"] = tr_hu
        ops.append(op_hu)
    m_set_el = re.search(r"改变成[『「]([火水风地光暗无])[』」]属性", t)
    if m_set_el:
        ops.append({"op": "SET_ELEMENT", "element": m_set_el.group(1)})
    if "攻击力为X的光属性战魂本回合不能攻击" in t and "造成X点伤害" in t:
        ops.append({"op": "DAMAGE_UNIT_BY_ALLY_AP", "element": "光"})
    for kw in ("飞翔", "突袭", "防守", "先攻"):
        if f"得到特殊能力『{kw}』" in t or f"得到特殊能力「{kw}」" in t:
            op_kw: dict = {"op": "GRANT_KEYWORD", "keyword": kw, "scope": "SELF" if ("此卡" in t and "战魂" not in t) else "ALLY"}
            tr_kw = extract_quoted_filter(t, r"特征")
            if tr_kw:
                op_kw["trait"] = tr_kw
            m_kc = re.search(r"合计法力费用\s*(\d+)\s*以下", t)
            if m_kc:
                op_kw["max_cost"] = int(m_kc.group(1))
            ops.append(op_kw)
    if not any(o["op"] == "SEARCH_DECK" for o in ops):
        m_scry_alt = re.search(r"检视(?:我方)?卡组(?:顶)?\s*(\d+|[一二两三四五六七八九十]+)?\s*张?(?:牌|卡)?[^。]{0,60}?(?:加入手牌|加入我方手牌)", t)
        if m_scry_alt:
            top_n = parse_num(m_scry_alt.group(1)) if m_scry_alt.group(1) else 0
            op = {"op": "SEARCH_DECK", "top": top_n, "dest": "HAND"}
            tr = extract_quoted_filter(t, r"特征")
            nm = extract_quoted_filter(t, r"名称(?:叙述)?(?:含有|包含)")
            if tr: op["trait"] = tr
            if nm: op["name_contains"] = nm
            ops.append(op)
    if "失去所有效果" in t:
        ops.append({"op": "SILENCE_UNIT"})
    if "检视对方" in t and "手牌" in t and not ops:
        ops.append({"op": "PEEK_HAND"})
    if not any(o["op"] == "HEAL_PLAYER" for o in ops) and "治疗我方玩家X点" in t and "法力石" in t:
        ops.append({"op": "HEAL_PLAYER", "target": "SELF", "amount": 1, "scale": "MANA"})
    if not any(o["op"] == "MILL_TOP" for o in ops) and ("检视对方或我方卡组顶的一张" in t or "舍弃我方或对方卡组顶的一张" in t):
        ops.append({"op": "MILL_TOP", "target": "OPPONENT", "amount": 1})
    if "于回合结束时抽一张卡" in t:
        ops.append({"op": "DRAW", "amount": 1, "at_end": True})
    if "此卡能在卡组中放入超过3张" in t:
        ops.append({"op": "UNLIMITED_COPIES"})

    # 9. Prevent damage (strip "不能被防止" / "无法被防止" so we never emit inverse PREVENT ops!)
    t_prev = re.sub(r"(?:不能|无法|不可)被防止", "", t)
    if "防止" in t_prev and "伤害" in t_prev:
        if "我方玩家" in t_prev:
            ops.append({"op": "PREVENT_PLAYER_DMG", "target": "SELF"})
        elif "战魂" in t_prev or "此卡" in t_prev:
            ops.append({"op": "PREVENT_UNIT_DMG", "scope": "SELF" if "此卡" in t_prev and "战魂" not in t_prev else "ALLY"})

    # 10. Move zone
    if "移动战区" in t:
        scope = "ENEMY" if "对方" in t else ("ALLY" if "我方" in t else "ANY")
        ops.append({"op": "MOVE_ZONE", "scope": scope})

    # 11. Mana zone ops
    if "卡组顶" in t and "法力" in t:
        ops.append({"op": "TOP_TO_MANA"})
    elif "法力区" in t and "移回手牌" in t:
        ops.append({"op": "MANA_TO_HAND"})
    elif "法力区" in t and ("放置进" in t or "战区" in t):
        ops.append({"op": "MANA_TO_BOARD"})

    # 12. Heal player
    m_heal = re.search(r"(?:治疗|回复)[^，。]{0,12}?(\d+)\s*点", t)
    if m_heal:
        ops.append({"op": "HEAL_PLAYER", "target": "SELF", "amount": int(m_heal.group(1))})

    # 13. Mill top / discard
    m_mill = re.search(r"舍弃(?:对方)?卡组顶(?:的)?([一二两三四五\d]+)张", t)
    if m_mill:
        ops.append({"op": "MILL_TOP", "target": "OPPONENT" if "对方" in m_mill.group(0) else "SELF", "amount": parse_num(m_mill.group(1))})
    m_disc = re.search(r"(?:随机)?舍弃对方(?:的)?(?:最多)?([一二两三四五\d]+)张手牌", t)
    if m_disc:
        ops.append({"op": "DISCARD_HAND", "target": "OPPONENT", "amount": parse_num(m_disc.group(1))})
    # Clear combat modifiers (M4-88 平等之枪)
    if "失去其战斗修正" in t:
        ops.append({"op": "CLEAR_MODIFIERS"})
    # Special win conditions (M4-85 / M5-80)
    if "取得胜利" in t:
        ops.append({"op": "SPECIAL_WIN_RULE"})

    # 14. Draw cards (supports both "抽" and classic "抓")
    m_draw = re.search(r"[抽抓]\s*([一二两三四五六七八九十\d]+)\s*张牌", t)
    if m_draw:
        ops.append({"op": "DRAW", "amount": parse_num(m_draw.group(1))})

    return ops


def is_header_line(line: str) -> bool:
    s = line.strip()
    if not s:
        return True
    if any(s.startswith(p) for p in ("触发", "自动", "起动", "规则", "效果", "结界于")):
        return False
    if "变幻" in s:
        return True
    tokens = s.split()
    if not tokens:
        return True
    for tok in tokens:
        if (
            tok in KEYWORDS_KNOWN
            or tok.startswith("护盾")
            or tok.startswith("军团")
            or tok.startswith("魔法抗性")
            or tok.startswith("『")
            or tok.startswith("「")
            or "载具" in tok
            or "限定" in tok
            or "唯一" in tok
        ):
            continue
        return False
    return True


# 专用命令负责对象、区域、费用及时点。禁止根据同一句里的动词再生成无条件操作。
# native 只说明由专用路径处理，未对该牌其余能力的完成度作出保证。
NATIVE_EFFECTS = set("""
    G1-55 S8-110 S9-105 S11-D16 ST-52 SA-97 G1-56 ST-48 G2-194 M2-87 S8-81
    M8-18 M8-34 M8-56 M9-05 M9-24 M9-51 M10-16 M10-53 M11-27 M11-44 M11-46 M11-50 GT-153 GT-174
    M14-27 M12-17 M12-34 M13-01 M13-36 G2-131 NOID-04 NOID-05
    M8-19 M8-20 M8-22 M8-35 M8-36 M8-37 M8-80 M9-55 M8-38 M8-57 M8-60 M9-06 M9-07 M9-09 M9-10 M9-14
    M9-52 M9-53 M10-19 M10-74 M12-30 M12-35 M12-36 M13-37 6TH-02 G2-133
    M11-16 M11-30 M13-02 M13-42 M13-43
    M11-22 M11-23 M11-49 M11-80 M11-81 M12-03 M13-20 M13-27 M13-51 M14-39
    G2-134 G2-135 M9-26 M9-27 M10-12 M11-13 M11-15 M11-29 M11-52 M12-28 M12-44 M13-03 SP-77 SP-97 6TH-01
    M8-21 M8-23 M8-58 M13-04 M13-06 M9-29 M9-30 M9-33 SP-54 M10-02 M10-11 M9-28 M9-31 M9-32 M10-17 M10-18 M10-20 M11-51 M12-29 M14-54 G2-132 SP-76 SP-95
    M8-74 M8-79 M8-91 M9-70 M9-83 M9-95 G2-224 M10-64 M10-73 SP-90 SP-91
    S11-C00 S11-C02 S11-C03 S11-C06 S11-C07 M8-100 SP-47 SP-48
    G1-53 GT-156
    G1-52 G1-77 G1-78 M3-96 M6-92 S9-111 FH-104 M2-54 QX-47
    SP-101 SP-102 SP-136 SP-137 GG2015-04 GG2015-04v2 GG2015-09 GG2015-09v2
""".split())


def compile_card(card: dict) -> dict:
    cid = str(card["id"])
    if cid in NATIVE_EFFECTS:
        return {"rules": [], "status": "native"}
    ctype = str(card.get("type", "战魂"))
    effect_text = str(card.get("effect", "") or "").replace("\ufeff", "")
    effect_text = re.sub(r"line-height:\s*\d+px>", "", effect_text).strip()
    rules: list[dict] = []

    if not effect_text:
        return {"rules": [], "status": "vanilla"}

    lines = [ln.strip() for ln in effect_text.splitlines() if ln.strip()]
    first_line = lines[0] if lines else ""
    traits = card.get("traits") or []
    is_continuous_or_enchant = (
        ctype == "持续魔法"
        or "持续" in first_line
        or "结界" in traits
        or "结界于" in effect_text
    )
    for ln in lines:
        if is_header_line(ln):
            continue
        trigger = "SPELL" if (ctype == "魔法" and not is_continuous_or_enchant) else "CONTINUOUS"
        max_per_turn = 0
        body = ln

        if ln.startswith("起动"):
            if cid == "M11-21":  # SoulArms 先结界再抽牌，不能单独生成抽牌指令
                continue
            trigger = "ACTIVATE"
            m = re.match(r"^起动\s*(\d*)\s*(.*)$", ln)
            if m:
                raw_lim = int(m.group(1)) if m.group(1) else 1
                # SA-75/SA-76 printed "(起动874)" is an official 2008 misprint; cap safely to 1 per turn
                max_per_turn = 1 if raw_lim > 10 else raw_lim
                body = m.group(2).strip()
            if body.startswith("灵石"):
                body = body[2:].lstrip("：: ")
                trigger = "STONE_ACTIVATE"
                max_per_turn = max(1, max_per_turn)
            elif "处于法力石状态" in body or "把此卡从法力石区" in body:
                # Older cards spell out the required source zone. "也能使用" allows both.
                trigger = "STONE_ACTIVATE"
        elif ln.startswith("触发") or ln.startswith("自动") or ln.startswith("规则"):
            prefix = ln[:2]
            body = ln[2:].strip()
            if body.startswith("灵石"):
                body = body[2:].lstrip("：: ")
                if any(k in body for k in ("此卡进场时", "若此卡进场", "使用进场", "进场的场合", "出场的场合")):
                    trigger = "STONE_ENTER"
                else:
                    # 918 keeps the printed timing in the mana zone. Only 起动 is a button.
                    trigger = {"触发": "STONE_EVENT", "自动": "STONE_PASSIVE", "规则": "STONE_RULE"}[prefix]
            elif "从手牌舍弃此卡" in body:
                trigger = "HAND_DISCARD"
            elif any(k in body for k in ("此卡进场时", "若此卡进场", "使用进场", "进场的场合", "出场的场合")):
                trigger = "ON_ENTER"
            elif "对玩家造成战斗伤害时" in body or "造成战斗伤害时" in body:
                trigger = "ON_COMBAT_DMG"
            elif "战斗破坏" in body:
                trigger = "ON_BATTLE_KILL"
            elif any(k in body for k in ("破坏时", "送往墓地时", "离场时", "离场的场合", "被舍弃的场合")):
                trigger = "ON_LEAVE"
            elif "受到伤害时" in body:
                trigger = "ON_DAMAGED"
            elif "攻击时" in body or "攻击的场合" in body:
                trigger = "ON_ATTACK"
            elif "得到特殊能力『瞬间』" in body:
                trigger = "CONTINUOUS"
            elif prefix == "自动":
                trigger = "CONTINUOUS"
            else:
                trigger = "TRIGGER"
        elif ln.startswith("结界于"):
            trigger = "ENCHANT"
            body = ln

        cost, eff_body = parse_cost_prefix(body)
        if max_per_turn > 0:
            cost["max_per_turn"] = max_per_turn
        ops = compile_ops(eff_body)
        if not ops and trigger != "CONTINUOUS" and trigger != "ENCHANT":
            # Also try full body if cost splitter trimmed too aggressively
            ops = compile_ops(body)
            if ops:
                cost = {"max_per_turn": max_per_turn} if max_per_turn > 0 else {}

        if ops or trigger in ("CONTINUOUS", "ENCHANT"):
            rule: dict = {"trigger": trigger, "ops": ops}
            if cost:
                rule["cost"] = cost
            rules.append(rule)

    has_ops = any(r["ops"] for r in rules)
    has_reprint = bool(card.get("reprint_of"))
    if has_reprint:
        status = "reprint"
    elif has_ops:
        status = "compiled"
    elif rules:
        status = "keyword_or_aura"
    elif any("变幻" in ln or is_header_line(ln) for ln in lines):
        status = "keyword_only"
    else:
        status = "unparsed"
    return {"rules": rules, "status": status}


def main() -> None:
    compiled: dict[str, dict] = {}
    by_source_status: dict[str, Counter] = defaultdict(Counter)
    by_series_status: dict[str, Counter] = defaultdict(Counter)
    op_counts: Counter = Counter()
    trigger_counts: Counter = Counter()

    for src_name, path in SOURCES:
        rows = json.loads(path.read_text(encoding="utf-8"))
        for card in rows:
            cid = str(card["id"])
            if src_name == "prints_m8" and not cid.startswith("M8-"):
                continue
            series = str(card.get("series") or cid.split("-", 1)[0])
            res = compile_card(card)
            # Only store non-empty rules to keep JSON compact
            if res["rules"]:
                compiled[cid] = res["rules"]
            by_source_status[src_name][res["status"]] += 1
            by_series_status[series][res["status"]] += 1
            for r in res["rules"]:
                trigger_counts[r["trigger"]] += 1
                for op in r["ops"]:
                    op_counts[op["op"]] += 1

    OUT_JSON.write_text(
        json.dumps(compiled, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )
    gz_size = len(gzip.compress(OUT_JSON.read_bytes(), compresslevel=9))

    # Write transparent coverage report
    lines = [
        "# 全量导入卡牌原子效果编译覆盖报告",
        "",
        "由 `tools/compile_card_effects.py` 自动生成。专用规则表示相关效果已从通用编译器分流，不代表整张牌已通过全部裁定。",
        "",
        f"- 生成文件：`data/cards/compiled_effects.json`（含 **{len(compiled)}** 张有结构化规则的卡牌，原始 `{OUT_JSON.stat().st_size:,}` B，gzip -9 `{gz_size:,}` B）",
        "",
        "## 按数据来源汇总",
        "",
        "| 来源 | 总卡数 | 复刻复用 | 已编译原子规则 | 专用规则 | 纯关键词/白板 | 持续/结界光环 | 待人工精修特殊效果 |",
        "|---|---:|---:|---:|---:|---:|---:|---:|",
    ]
    for src_name, _ in SOURCES:
        c = by_source_status[src_name]
        tot = sum(c.values())
        kw = c["keyword_only"] + c["vanilla"]
        lines.append(
            f"| `{src_name}` | {tot} | {c['reprint']} | {c['compiled']} | {c['native']} | {kw} | {c['keyword_or_aura']} | {c['unparsed']} |"
        )

    lines.extend(["", "## 原子操作分布", "", "| 操作 | 次数 |", "|---|---:|"])
    for op_name, cnt in op_counts.most_common():
        lines.append(f"| `{op_name}` | {cnt} |")

    lines.extend(["", "## 触发时机分布", "", "| 时机 | 规则条数 |", "|---|---:|"])
    for tr_name, cnt in trigger_counts.most_common():
        lines.append(f"| `{tr_name}` | {cnt} |")

    lines.extend([
        "",
        "## G1 / G2 / M1–M14 明细",
        "",
        "| 系列 | 总数 | 复刻 | 已编译 | 专用规则 | 关键词/白板 | 持续/光环 | 待精修 |",
        "|---|---:|---:|---:|---:|---:|---:|---:|",
    ])
    for s in ["G1", "G2"] + [f"M{i}" for i in range(1, 15)]:
        if s not in by_series_status:
            continue
        c = by_series_status[s]
        tot = sum(c.values())
        kw = c["keyword_only"] + c["vanilla"]
        lines.append(
            f"| `{s}` | {tot} | {c['reprint']} | {c['compiled']} | {c['native']} | {kw} | {c['keyword_or_aura']} | {c['unparsed']} |"
        )

    OUT_REPORT.write_text("\n".join(lines) + "\n", encoding="utf-8")

    print(f"Compiled rules for {len(compiled)} cards -> {OUT_JSON} (gzip -9: {gz_size:,} B)")
    for src_name, _ in SOURCES:
        print(f"  {src_name}: {dict(by_source_status[src_name])}")
    print("Top ops:", op_counts.most_common(12))
    print("Triggers:", dict(trigger_counts))


if __name__ == "__main__":
    main()
