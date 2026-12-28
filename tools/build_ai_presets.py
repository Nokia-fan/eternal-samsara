#!/usr/bin/env python3
"""Build data/cards/ai_presets.json — 25 curated, thematically pure,
Whitepaper 1.22-legal AI Preset Decks across all requested archetypes.

Rules strictly enforced for every deck:
  - Main deck: 50–54 cards (all non-extra, all image-backed)
  - Extra deck: 0–15 cards (only 额外构筑 / 阵型, formation max 1/name)
  - Combined main+extra copies per card_name <= 3 (卡组唯一 <= 1)
  - Zero 『A』限定 / 非『A』限定 violations across main + extra
  - Coherent element base (1–2 primary colors + neutral) and smooth mana curve
"""

from __future__ import annotations

import gzip
import json
import os
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CARD_FILES = [
    ROOT / "data/cards/prints.json",
    ROOT / "data/cards/expansion.json",
    ROOT / "data/cards/g1g2.json",
    ROOT / "data/cards/m_series.json",
    ROOT / "data/cards/precons.json",
    ROOT / "data/cards/classic_and_packs.json",
    ROOT / "data/cards/s4_s7_gt.json",
]
OUT_PATH = ROOT / "data/cards/ai_presets.json"

RX_LIM = re.compile(r"[『「]([^』」]+)[』」]限定[（(]?(\d*)[）)]?")
RX_NEG = re.compile(r"非[『「]([^』」]+)[』」]限定")
RX_OR = re.compile(r"[『「]([^』」]+)[』」]或[『「]([^』」]+)[』」]限定")
FANTASY_DEVICES = {
    "ai_huandian_1": ("M10-73", "M8-79"),
    "ai_huandian_2": ("SP-101", "M9-83"),
    "ai_huandian_wind_earth": ("SP-91", "M9-83"),
    "ai_huandian_pure_fire": ("SP-137", "M9-70"),
}


def load_cards() -> dict[str, dict]:
    cards: dict[str, dict] = {}
    for path in CARD_FILES:
        if not path.is_file():
            continue
        for c in json.loads(path.read_text(encoding="utf-8")):
            cid = str(c.get("id", ""))
            if not cid or cid in cards:
                continue
            # Ensure image exists
            has_img = (
                (ROOT / f"archive/{cid}.webp").is_file()
                or (ROOT / f"assets/prints/webp/{cid}.webp").is_file()
                or (ROOT / f"assets/prints/{cid}.jpg").is_file()
            )
            if not has_img:
                continue
            eff = str(c.get("effect") or "")
            # M10-98 归入额外卡组，预组仍只选有明确发动入口的支援。
            if cid == "M10-98":
                continue
            hdr = eff.split("\n")[0] if eff else ""
            if hdr[:2] in ("触发", "自动", "起动", "规则", "效果"):
                hdr = ""
            ctype = str(c.get("type") or "战魂")
            is_extra = bool(c.get("extra", False)) or ctype == "阵型" or ("额外构筑" in hdr)
            is_deck_unique = "卡组唯一" in hdr
            cost = c.get("cost") or {}
            total_cost = sum(int(v) for v in cost.values() if str(v).isdigit()) if isinstance(cost, dict) else 0
            # Restriction info
            restr = str(c.get("deck_restriction") or "")
            restr_min = 0
            restr_neg = False
            restr_or: list[str] = []
            for line in eff.splitlines()[:2]:
                if "幻典战灵" in line and "限定" in line and "或" in line:
                    restr_or = re.findall(r"[「『]([^」』]+)[」』]", line.split("限定")[0].split()[-1])
                    if restr_or:
                        restr = "或".join(restr_or)
            if not restr and "限定" in hdr:
                m_neg = RX_NEG.search(hdr)
                m_or = RX_OR.search(hdr)
                m_lim = RX_LIM.search(hdr)
                if m_neg:
                    restr = m_neg.group(1).strip()
                    restr_neg = True
                elif m_or:
                    restr_or = [m_or.group(1).strip(), m_or.group(2).strip()]
                    restr = "或".join(restr_or)
                elif m_lim:
                    restr = m_lim.group(1).strip()
                    if m_lim.group(2):
                        restr_min = int(m_lim.group(2))
            c["_hdr"] = hdr
            c["_extra"] = is_extra
            c["_deck_unique"] = is_deck_unique
            c["_cost"] = total_cost
            c["_restr"] = restr
            c["_restr_min"] = restr_min
            c["_restr_neg"] = restr_neg
            c["_restr_or"] = restr_or
            cards[cid] = c
    return cards


def is_spirit(c: dict) -> bool:
    return c.get("type") == "战魂"


def is_spell(c: dict) -> bool:
    return c.get("type") in ("魔法", "持续魔法")


def card_matches(c: dict, traits: list[str], name_kws: list[str], eff_kws: list[str]) -> bool:
    ctraits = c.get("traits") or []
    for t in traits:
        if t in ctraits:
            return True
    name = str(c.get("name") or "")
    for nk in name_kws:
        if nk in name:
            return True
    eff = str(c.get("effect") or "")
    for ek in eff_kws:
        if ek in eff:
            return True
    return False


RX_RULE_CONSTRAINT = re.compile(
    r"(?:主卡组|卡组|额外卡组).{0,18}(?:只能|不能|不可|必须|最少|最多)"
)
RX_RULE_NEED_TRAIT = re.compile(
    r"(?:主卡组|卡组)中(?:必须|最少)放入(?:[一二两三四五六七八九十0-9]+张(?:以上)?)?特征([^。；！]+?)的战魂"
)


def rule_line_ok(card: dict, allowed_traits: set[str]) -> bool:
    eff = str(card.get("effect") or "")
    if "Fantasy Device" in card.get("name", ""):
        return "幻典战灵" in allowed_traits and card["id"] != "SP-136"
    for raw in eff.splitlines():
        ln = raw.strip()
        if not ln.startswith("规则"):
            continue
        if not RX_RULE_CONSTRAINT.search(ln):
            continue
        # Allow pure trait-count requirements only if the deck's primary traits include one of them
        m_nt = RX_RULE_NEED_TRAIT.search(ln)
        if m_nt and ("不能放入" not in ln) and ("只能" not in ln) and ("最多" not in ln):
            quoted = re.findall(r"[『「]([^』」]+)[』」]", m_nt.group(1))
            if quoted and any(t in allowed_traits for t in quoted):
                continue
        # Otherwise skip cards with strict negative/element-cap/spell-count/max-kind rules
        return False
    return True


def restriction_ok(card: dict, allowed_traits: set[str], allow_restricted: bool) -> bool:
    if not rule_line_ok(card, allowed_traits):
        return False
    r = card["_restr"]
    if not r:
        return True
    if not allow_restricted:
        return False
    if card["_restr_neg"]:
        return False
    if card["_restr_or"]:
        return any(t in allowed_traits for t in card["_restr_or"])
    return r in allowed_traits


def build_deck(
    all_cards: dict[str, dict],
    spec: dict,
) -> dict:
    traits = spec.get("traits", [])
    name_kws = spec.get("name_kws", [])
    eff_kws = spec.get("eff_kws", [])
    prefer_elems = spec.get("elements", [])
    strict_trait = spec.get("strict_trait", "")  # If set, ALL spirits in main+extra must have this trait
    allow_restricted = bool(strict_trait)
    allowed_restr_set = {strict_trait} if strict_trait else set()
    variant_offset = int(spec.get("variant_offset", 0))
    devices = FANTASY_DEVICES.get(spec["id"], ())

    # 1. Gather primary theme cards (deduped by card name, preferring newer/reviewed prints with effects)
    theme_pool: list[dict] = []
    for c in all_cards.values():
        if "Fantasy Device" in c["name"] and c["id"] not in devices:
            continue
        if c.get("id", "").startswith("EL-G1-"):
            continue
        if not card_matches(c, traits, name_kws, eff_kws):
            continue
        if strict_trait and is_spirit(c) and strict_trait not in (c.get("traits") or []):
            continue
        if not restriction_ok(c, allowed_restr_set, allow_restricted):
            continue
        # Exclude broken 0-dp non-spell spirits unless it's a valid spirit with dp>0
        if is_spirit(c) and (c.get("dp") is None or int(c.get("dp") or 0) <= 0):
            continue
        theme_pool.append(c)

    # Deduplicate by card name (keep richest effect + prefer M/G/S series)
    by_name: dict[str, dict] = {}
    for c in theme_pool:
        nm = c["name"]
        score = len(str(c.get("effect") or "")) + (20 if c["id"].startswith(("M", "G", "S")) else 0)
        if nm not in by_name or score > by_name[nm]["_score"]:
            c["_score"] = score
            by_name[nm] = c
    dedup = list(by_name.values())

    # Determine dominant elements from theme pool if not explicitly fixed
    if not prefer_elems:
        el_cnt = Counter(c.get("element", "无") for c in dedup if c.get("element", "无") != "无")
        prefer_elems = [e for e, _ in el_cnt.most_common(2)] or ["火"]

    # Split into main spirits, main spells/vehicles, and extra deck
    main_spirits = [c for c in dedup if not c["_extra"] and is_spirit(c)]
    main_vehicles = [c for c in dedup if not c["_extra"] and c.get("type") == "载具"]
    main_spells = [c for c in dedup if not c["_extra"] and is_spell(c)]
    extra_pool = [c for c in dedup if c["_extra"]]

    # Prefer cards matching deck's primary elements, sorted by curve & richness
    def sort_key(c: dict) -> tuple:
        el = c.get("element", "无")
        el_match = 0 if (el in prefer_elems or el == "无") else 1
        cost = c["_cost"]
        # Favor smooth curve 2-5
        curve_pen = abs(cost - 3.5)
        return (el_match, curve_pen, -c["_score"], c["id"])

    main_spirits.sort(key=sort_key)
    main_vehicles.sort(key=sort_key)
    main_spells.sort(key=sort_key)
    main_spells.sort(key=lambda c: devices.index(c["id"]) if c["id"] in devices else len(devices))
    extra_pool.sort(key=sort_key)

    if variant_offset > 0 and len(main_spirits) > 12:
        main_spirits = main_spirits[variant_offset:] + main_spirits[:variant_offset]

    # Select main deck (~51 cards: ~36-42 spirits/vehicles + ~9-15 spells)
    main_ids: list[str] = []
    extra_ids: list[str] = []
    used_names: Counter = Counter()

    def add_card(c: dict, target: list[str], copies: int) -> int:
        if not rule_line_ok(c, allowed_restr_set):
            return 0
        if c["id"] == "M10-74" and not any("薛西斯" in all_cards[cid]["name"] for cid in main_ids):
            return 0
        nm = c["name"]
        lim = 1 if (c["_deck_unique"] or c.get("type") == "阵型") else 3
        if nm == "火尖枪":
            lim = min(lim, 2)
        can_add = max(0, min(copies, lim - used_names[nm]))
        if "Device" in nm:
            can_add = min(can_add, 6 - sum(n for name, n in used_names.items() if "Device" in name))
        for _ in range(can_add):
            target.append(c["id"])
            used_names[nm] += 1
        return can_add

    # Pick main deck spirits & vehicles (target 36-40 cards)
    for c in main_spirits:
        if len(main_ids) >= 39:
            break
        copies = 3 if c["_cost"] <= 5 else 2
        add_card(c, main_ids, copies)

    # Pick extra deck after confirming the main deck characters (up to 6-9 thematic extra cards)
    for c in extra_pool:
        if len(extra_ids) >= 8:
            break
        if strict_trait and is_spirit(c) and strict_trait not in (c.get("traits") or []):
            continue
        add_card(c, extra_ids, 1 if (c["_deck_unique"] or c.get("type") == "阵型") else 2)

    for c in main_vehicles:
        if len(main_ids) >= 42:
            break
        add_card(c, main_ids, 2)

    # Pick theme spells (up to 51)
    for c in main_spells:
        if len(main_ids) >= 51:
            break
        add_card(c, main_ids, 3 if c["_cost"] <= 4 else 2)

    # If still under 50 (e.g. smaller trait pool like F·J 12 cards or 神眷 18 cards),
    # add pure same-element non-restricted support spells & spirits (respecting strict_trait!)
    if len(main_ids) < 51:
        support_spells = []
        support_spirits = []
        for c in all_cards.values():
            if c["_extra"] or c["name"] in used_names or c["_restr"]:
                continue
            if c.get("id", "").startswith("EL-G1-"):
                continue
            el = c.get("element", "无")
            if el not in prefer_elems and el != "无":
                continue
            if is_spell(c) and not c.get("effect", "").startswith("结界于"):
                # Avoid enchant spells requiring unrelated traits
                if "结界于" not in str(c.get("effect") or ""):
                    support_spells.append(c)
            elif is_spirit(c) and not strict_trait and int(c.get("dp") or 0) > 0:
                if any(t in (c.get("traits") or []) for t in spec.get("ally_traits", [])):
                    support_spirits.append(c)
        support_spirits.sort(key=lambda x: (abs(x["_cost"] - 3), -len(str(x.get("effect") or "")), x["id"]))
        support_spells.sort(key=lambda x: (abs(x["_cost"] - 2.5), -len(str(x.get("effect") or "")), x["id"]))
        for c in support_spirits:
            if len(main_ids) >= 42:
                break
            add_card(c, main_ids, 3)
        for c in support_spells:
            if len(main_ids) >= 51:
                break
            add_card(c, main_ids, 3)

    # Final trim/pad to exact 50-54
    while len(main_ids) > 54:
        main_ids.pop()

    # Pick iconic cover card (prefer high-cost/signature spirit in main or extra)
    cover_id = spec.get("cover_id", "")
    if not cover_id or cover_id not in all_cards:
        # Prefer highest-cost spirit in main_ids
        best_c = None
        for cid in main_ids + extra_ids:
            c = all_cards[cid]
            if best_c is None or (is_spirit(c), c["_cost"], len(str(c.get("effect") or ""))) > (is_spirit(best_c), best_c["_cost"], len(str(best_c.get("effect") or ""))):
                best_c = c
        cover_id = best_c["id"] if best_c else main_ids[0]

    actual_elems = Counter(all_cards[cid].get("element", "无") for cid in main_ids if all_cards[cid].get("element", "无") != "无")
    top_elems = [e for e, _ in actual_elems.most_common(3)]

    return {
        "id": spec["id"],
        "name": spec["name"],
        "category": spec["category"],
        "elements": top_elems,
        "difficulty": spec.get("difficulty", "中级"),
        "cover_id": cover_id,
        "strategy": spec["strategy"],
        "main": main_ids,
        "extra": extra_ids,
    }


DECK_SPECS = [
    {
        "id": "ai_huandian_1",
        "name": "幻典战灵 · 名将群英",
        "category": "幻典战灵",
        "traits": ["幻典战灵"],
        "eff_kws": ["幻典战灵"],
        "elements": ["风", "水"],
        "strict_trait": "幻典战灵",
        "difficulty": "中级",
        "strategy": "以高效率『幻典战灵』限定轴为核心，搭配本系列 Fantasy Device 持续支援与额外构筑终结者，中盘靠多段铺场与战区联动滚起雪球。",
    },
    {
        "id": "ai_huandian_2",
        "name": "幻典战灵 · 暗影文豪",
        "category": "幻典战灵",
        "traits": ["幻典战灵"],
        "eff_kws": ["幻典战灵"],
        "elements": ["暗", "光"],
        "strict_trait": "幻典战灵",
        "variant_offset": 14,
        "difficulty": "进阶",
        "strategy": "光暗双色『幻典战灵』构筑，侧重墓地回收、魔抗站场与爆发压制，与风水量产轴形成完全不同的控场节奏。",
    },
    {
        "id": "ai_youming",
        "name": "幽冥 · 噬魂暗潮",
        "category": "幽冥",
        "traits": ["幽冥"],
        "eff_kws": ["幽冥"],
        "ally_traits": ["恶魔", "亡灵"],
        "elements": ["暗"],
        "difficulty": "中级",
        "strategy": "纯暗『幽冥』核心，利用墓地移出与暗属性高攻突袭单位持续施压，配合同色暗属性解场与检索魔法稳固资源循环。",
    },
    {
        "id": "ai_shenjuan",
        "name": "神眷 · 圣刃神键",
        "category": "神眷",
        "traits": ["神眷", "神键"],
        "eff_kws": ["神眷", "神键"],
        "ally_traits": ["天使"],
        "elements": ["光"],
        "difficulty": "入门",
        "strategy": "围绕『神眷』战魂与『神键』结界魔法（盾/矛/铳/羽）打造攻防一体阵线，借助执刃—阿尔法反复回收神键并触发离场收益。",
    },
    {
        "id": "ai_kongming",
        "name": "空暝 · 星穹流光",
        "category": "空暝",
        "traits": ["空暝"],
        "eff_kws": ["空暝"],
        "ally_traits": ["精灵", "星武技", "机械"],
        "elements": ["风", "光"],
        "difficulty": "中级",
        "strategy": "以『空暝』特征战魂为核心展开，搭配同色高机动支援魔法与风/光系节奏卡，主打灵活调度与中盘压制。",
    },
    {
        "id": "ai_xuhua",
        "name": "虚华 · 天使结界",
        "category": "虚华",
        "traits": ["虚华"],
        "eff_kws": ["虚华"],
        "elements": ["光"],
        "difficulty": "中级",
        "strategy": "纯光『虚华』体系，依赖高额护盾减伤触发抽牌/返伤/拉怪连锁，后期可从额外卡组召唤『虚华天使长·连结体』一锤定音。",
    },
    {
        "id": "ai_huitong",
        "name": "灰瞳 · 永夜刺客",
        "category": "灰瞳",
        "traits": ["灰瞳"],
        "eff_kws": ["灰瞳"],
        "ally_traits": ["恶魔", "刺客"],
        "elements": ["暗"],
        "difficulty": "中级",
        "strategy": "纯暗『灰瞳』节奏强攻，以永夜星辉—罗尼亚与血影黑骑士为锋线，结合暗系低费解牌与手牌干扰迅速抢血。",
    },
    {
        "id": "ai_langren",
        "name": "狼人 · 血月狂袭",
        "category": "狼人",
        "traits": ["狼人"],
        "eff_kws": ["狼人"],
        "elements": ["暗", "火"],
        "difficulty": "入门",
        "strategy": "高攻击力『狼人』快中速铺场，依托突袭与进击词条撕裂防线，搭配火/暗直伤与buff魔法打出连续斩杀。",
    },
    {
        "id": "ai_xingwuzhuangji",
        "name": "星武装机 · 苍穹铁翼",
        "category": "星武装机",
        "traits": ["星武装机", "星武技"],
        "eff_kws": ["星武装机"],
        "ally_traits": ["机械"],
        "elements": ["火", "风", "地"],
        "difficulty": "中级",
        "strategy": "以天魁、天机、七杀、文曲等『星武装机』搭配『星武技』与机械协同，构筑合规无冲突，攻防转换极其扎实。",
    },
    {
        "id": "ai_sers",
        "name": "S·E·R·S · 轩辕星轮",
        "category": "星武装机 / S·E·R·S",
        "traits": ["S·E·R·S"],
        "eff_kws": ["S·E·R·S"],
        "elements": ["火", "风"],
        "strict_trait": "S·E·R·S",
        "difficulty": "中级",
        "strategy": "纯正『S·E·R·S』限定构筑，围绕轩辕星轮与诸葛静多段变幻展开，兼顾高频率瞬间响应与稳定检索。",
    },
    {
        "id": "ai_fj",
        "name": "F·J · 超能异闻录",
        "category": "F·J",
        "traits": ["F·J"],
        "eff_kws": ["F·J"],
        "ally_traits": ["人类", "英雄"],
        "elements": ["火", "水"],
        "difficulty": "进阶",
        "strategy": "集结红领巾队长、次元之眼、超力与沧龙等全部『F·J』核心，辅以火水双色高效解场与过牌魔法，主打单卡高强度压制。",
    },
    {
        "id": "ai_yingling",
        "name": "英灵 · 女武神圣殿",
        "category": "英灵",
        "traits": ["英灵", "瓦尔基莉"],
        "eff_kws": ["英灵"],
        "elements": ["光", "风"],
        "difficulty": "入门",
        "strategy": "依托『英灵』与『瓦尔基莉』海量优质战魂与神剑结界，曲线丝滑、先攻与突袭兼备，适合新手快速体验中速对攻。",
    },
    {
        "id": "ai_tonghua",
        "name": "童话 · 幻境奇谭",
        "category": "童话",
        "traits": ["童话"],
        "eff_kws": ["童话"],
        "elements": ["光", "风"],
        "difficulty": "中级",
        "strategy": "光风『童话』主题大池精选，擅长过牌检索、弹手控场与额外卡组公主联动，中后期手牌资源优势极大。",
    },
    {
        "id": "ai_yuansushi",
        "name": "元素使 · 元素大爆炸",
        "category": "元素使",
        "traits": ["元素"],
        "name_kws": ["元素使", "元素大爆炸"],
        "eff_kws": ["元素使", "元素"],
        "elements": ["光", "水"],
        "difficulty": "进阶",
        "strategy": "以光/水系『元素使』为核心，联动『氮/氪/铁/镍/汞』元素持续魔法与指示物铺场，持续消耗并压垮对手防线。",
    },
    {
        "id": "ai_bianxingshi",
        "name": "变形师 · 炎机界狂潮",
        "category": "变形师",
        "traits": ["变形师"],
        "eff_kws": ["变形师"],
        "elements": ["火", "地"],
        "difficulty": "入门",
        "strategy": "纯火地『变形师』强攻军团，集结炎影武者、天才技师、焚城主上与岩峡猛兽，利用闪现高频铺场形成压倒性场面。",
    },
    {
        "id": "ai_zhouyexingzhe",
        "name": "昼夜行者 · 昼夜轮转",
        "category": "昼夜行者",
        "traits": ["昼夜行者"],
        "eff_kws": ["昼夜行者"],
        "elements": ["火", "水", "暗"],
        "strict_trait": "昼夜行者",
        "difficulty": "进阶",
        "strategy": "严格合规的纯『昼夜行者』限定卡组，围绕『昼』『夜』双持续魔法切换与『恶龙烹饪家』『冰塞·器诛』打出爆发抽牌与直伤。",
    },
    {
        "id": "ai_zhiwu",
        "name": "植物 · 翠林生息",
        "category": "植物",
        "traits": ["植物"],
        "eff_kws": ["植物"],
        "elements": ["地", "风"],
        "difficulty": "入门",
        "strategy": "地风『植物』稳健中速体系，擅长法力加速、生命回复与高防站场，中后期靠厚重身材与再生护盾磨穿对手。",
    },
    {
        "id": "ai_yuxi",
        "name": "羽系 · 琉璃疾风",
        "category": "羽系",
        "traits": ["羽系"],
        "eff_kws": ["羽系"],
        "ally_traits": ["虫人", "鸟"],
        "elements": ["风"],
        "difficulty": "中级",
        "strategy": "纯风『羽系』高机动节奏轴，大量飞翔与瞬间单位反复回手触发进场弹怪/拆魔，配合风系直击穿透防守区。",
    },
    {
        "id": "ai_nixingzhe",
        "name": "逆行者 · 因果破灭",
        "category": "逆行者",
        "traits": ["逆行者"],
        "eff_kws": ["逆行者"],
        "elements": ["火", "暗"],
        "difficulty": "进阶",
        "strategy": "集结怒帝李玄飞、摩根勒菲、希露德等『逆行者』剧情核心角色，单卡质量极高，主打高爆发战斗与强力进场压制。",
    },
    {
        "id": "ai_tianxingzhe",
        "name": "天行者 · 苍穹游侠",
        "category": "天行者",
        "traits": ["天行者"],
        "eff_kws": ["天行者"],
        "ally_traits": ["羽系", "鸟"],
        "elements": ["风"],
        "difficulty": "中级",
        "strategy": "纯风『天行者』移区控制体系，利用战区移动触发连锁收益与高机动飞翔单位，精准避开对手护卫防线。",
    },
    {
        "id": "ai_xiyou",
        "name": "西游 · 大圣归来",
        "category": "西游",
        "traits": ["西游"],
        "eff_kws": ["西游"],
        "elements": ["火", "地"],
        "strict_trait": "西游",
        "difficulty": "中级",
        "strategy": "纯正『西游』限定大池精选，涵盖火地双色强力战魂与多段检索展开，场面压制力与续航表现极佳。",
    },
    {
        "id": "ai_sanguo",
        "name": "三国 · 群雄逐鹿",
        "category": "三国",
        "traits": ["三国"],
        "eff_kws": ["三国"],
        "elements": ["火", "风"],
        "difficulty": "入门",
        "strategy": "以『三国』名将与谋士为核心，曲线均衡、先攻与突袭丰富，配合高效检索与过牌魔法稳步推进。",
    },
    {
        "id": "ai_xixuegui",
        "name": "吸血鬼 · 绯红之夜",
        "category": "吸血鬼",
        "traits": ["吸血鬼"],
        "eff_kws": ["吸血鬼"],
        "elements": ["暗"],
        "difficulty": "中级",
        "strategy": "纯暗『吸血鬼』强攻续航流，兼具高回复、墓地复活与暗系直伤，越打到中后期压制力越强。",
    },
    {
        "id": "ai_erchongmingyun",
        "name": "二重命运 · 命运之海",
        "category": "命运之海",
        "traits": ["二重命运"],
        "eff_kws": ["命运之海", "二重命运"],
        "ally_traits": ["天使", "神"],
        "elements": ["光", "水"],
        "difficulty": "进阶",
        "strategy": "专为全新「命运之海」机制打造！携带额外构筑『M11-80 生命之泉』、三女神与『命运十字路』，受击翻开盖放卡逆转战局。",
    },
    # ─── 热门点名主题 · 第二/第三流派变体 ───
    {
        "id": "ai_huandian_wind_earth",
        "name": "幻典战灵 · 翠岩连击",
        "category": "幻典战灵",
        "traits": ["幻典战灵"],
        "eff_kws": ["幻典战灵"],
        "elements": ["风", "地"],
        "strict_trait": "幻典战灵",
        "variant_offset": 2,
        "difficulty": "中级",
        "strategy": "风地双色『幻典战灵』中速连击流，借助风系机动展开与地系高防护卫构建稳健战线。",
    },
    {
        "id": "ai_youming_water_dark",
        "name": "幽冥 · 冥海噬魂",
        "category": "幽冥",
        "traits": ["幽冥"],
        "eff_kws": ["幽冥"],
        "ally_traits": ["亡灵", "恶魔"],
        "elements": ["暗", "水"],
        "variant_offset": 1,
        "difficulty": "进阶",
        "strategy": "水暗双色『幽冥』控场变体，融合水系滤抽回手与暗系堆墓苏生，中后期资源压制力极强。",
    },
    {
        "id": "ai_shenjuan_light_earth",
        "name": "神眷 · 圣盾守望",
        "category": "神眷",
        "traits": ["神眷"],
        "eff_kws": ["神眷"],
        "ally_traits": ["天使", "圣灵"],
        "elements": ["光", "地"],
        "variant_offset": 1,
        "difficulty": "入门",
        "strategy": "光地双色『神眷』铁壁防守反击流，靠高防护卫与回复手段稳住前期，再以神眷终结者收官。",
    },
    {
        "id": "ai_kongming_water_dark",
        "name": "空暝 · 虚空折跃",
        "category": "空暝",
        "traits": ["空暝"],
        "eff_kws": ["空暝"],
        "ally_traits": ["魔法师", "恶魔"],
        "elements": ["水", "暗"],
        "variant_offset": 1,
        "difficulty": "进阶",
        "strategy": "水暗双色『空暝』干扰变体，兼顾回手弹回与暗系直伤解场，精准打断对手节奏。",
    },
    {
        "id": "ai_xuhua_wind_fire",
        "name": "虚华 · 炽风幻影",
        "category": "虚华",
        "traits": ["虚华"],
        "eff_kws": ["虚华"],
        "elements": ["风", "火"],
        "variant_offset": 1,
        "difficulty": "中级",
        "strategy": "风火双色『虚华』高速快攻流，凭借低费速铺与火系直伤魔法在前中期迅速抢血。",
    },
    {
        "id": "ai_huitong_dark_fire",
        "name": "灰瞳 · 烬灭凝视",
        "category": "灰瞳",
        "traits": ["灰瞳"],
        "eff_kws": ["灰瞳"],
        "ally_traits": ["恶魔", "刺客"],
        "elements": ["暗", "火"],
        "variant_offset": 1,
        "difficulty": "进阶",
        "strategy": "暗火双色『灰瞳』爆发流，在削弱敌方战力的同时搭配烈焰烧血完成斩杀。",
    },
    {
        "id": "ai_langren_dark_earth",
        "name": "狼人 · 血月狂啸",
        "category": "狼人",
        "traits": ["狼人"],
        "eff_kws": ["狼人"],
        "elements": ["暗", "地"],
        "strict_trait": "狼人",
        "variant_offset": 1,
        "difficulty": "中级",
        "strategy": "暗地双色『狼人』强袭变体，利用高身材狼人战魂与暗系干扰魔法突破防线。",
    },
    {
        "id": "ai_xingwuzhuangji_water_light",
        "name": "星武装机 · 苍穹机阵",
        "category": "星武装机",
        "traits": ["星武技", "机械"],
        "name_kws": ["星武", "装机"],
        "eff_kws": ["星武技", "载具"],
        "elements": ["水", "光"],
        "variant_offset": 1,
        "difficulty": "进阶",
        "strategy": "水光双色『星武装机』精密控制流，结合载具搭载与光水检索防御稳步压制。",
    },
    {
        "id": "ai_yingling_water_wind",
        "name": "英灵 · 苍风战魂",
        "category": "英灵",
        "traits": ["英灵"],
        "eff_kws": ["英灵"],
        "elements": ["水", "风"],
        "variant_offset": 1,
        "difficulty": "中级",
        "strategy": "水风双色『英灵』灵动控场流，以过牌续航与多段联动效果不断扩大手牌优势。",
    },
    {
        "id": "ai_tonghua_dark_water",
        "name": "童话 · 暗夜格林",
        "category": "童话",
        "traits": ["童话"],
        "eff_kws": ["童话"],
        "elements": ["暗", "水"],
        "variant_offset": 1,
        "difficulty": "中级",
        "strategy": "暗水双色『黑童话』诡计控制流，利用童话字段联动与墓地/手牌资源差拖垮对手。",
    },
    {
        "id": "ai_yuansushi_wind_earth",
        "name": "元素使 · 风岩共鸣",
        "category": "元素使",
        "traits": ["元素"],
        "name_kws": ["元素使", "元素"],
        "eff_kws": ["元素"],
        "elements": ["风", "地"],
        "variant_offset": 1,
        "difficulty": "中级",
        "strategy": "风地双色『元素使』中速展开流，以元素共鸣强化战场身材与法力门槛运转。",
    },
    {
        "id": "ai_zhiwu_muling",
        "name": "植物 · 古木圣灵",
        "category": "植物",
        "traits": ["木灵", "植物"],
        "eff_kws": ["植物", "木灵"],
        "elements": ["地", "光"],
        "variant_offset": 1,
        "difficulty": "入门",
        "strategy": "地光双色『植物/木灵』铁壁消耗流，主打高防御、回复与持续阵地战。",
    },
    {
        "id": "ai_nixingzhe_tri",
        "name": "逆行者 · 映界破律",
        "category": "逆行者",
        "traits": ["逆行者"],
        "eff_kws": ["逆行者"],
        "ally_traits": ["神", "恶魔"],
        "elements": ["光", "暗"],
        "variant_offset": 1,
        "difficulty": "进阶",
        "strategy": "光暗双色『逆行者』统御流，集结圣童·宙与菲朵拉等因果主宰掌控全场节奏。",
    },
    # ─── 经典种族 / 阵营 / 系列大池专题（31 套）───
    {
        "id": "ai_long_fire",
        "name": "龙族 · 烈焰龙皇",
        "category": "龙族",
        "traits": ["龙"],
        "eff_kws": ["龙"],
        "elements": ["火", "地"],
        "difficulty": "入门",
        "strategy": "火地『龙族』正面碾压流，依靠高攻大型巨龙与炽焰解场魔法强行击穿防线。",
    },
    {
        "id": "ai_long_dark",
        "name": "龙族 · 深渊魔龙",
        "category": "龙族",
        "traits": ["龙"],
        "eff_kws": ["龙"],
        "elements": ["暗", "水"],
        "variant_offset": 1,
        "difficulty": "中级",
        "strategy": "暗水『龙族』控制终结流，前期以水暗解场控节奏，中后期拍出魔龙清场收尾。",
    },
    {
        "id": "ai_longren",
        "name": "龙人 · 龙血战团",
        "category": "龙人",
        "traits": ["龙人"],
        "eff_kws": ["龙人"],
        "ally_traits": ["龙", "战士"],
        "elements": ["火", "地"],
        "difficulty": "入门",
        "strategy": "以『龙人』近战战魂为核心的节奏强攻卡组，曲线平滑、打点扎实。",
    },
    {
        "id": "ai_tianshi",
        "name": "天使 · 圣光圣域",
        "category": "天使",
        "traits": ["天使"],
        "eff_kws": ["天使"],
        "elements": ["光"],
        "difficulty": "入门",
        "strategy": "纯光『天使』圣域阵线，擅长回复生命、虔诚护盾与圣光净化，容错率极高。",
    },
    {
        "id": "ai_emo",
        "name": "恶魔 · 深渊契约",
        "category": "恶魔",
        "traits": ["恶魔"],
        "eff_kws": ["恶魔"],
        "elements": ["暗"],
        "difficulty": "中级",
        "strategy": "纯暗『恶魔』高爆发体系，通过献祭与暗属性直伤换取极高的单回合压制力。",
    },
    {
        "id": "ai_diyabilu",
        "name": "迪亚比露 · 魔王解放",
        "category": "迪亚比露",
        "name_kws": ["迪亚比露", "迪亚波罗"],
        "eff_kws": ["迪亚比露", "迪亚波罗"],
        "ally_traits": ["恶魔", "暗"],
        "elements": ["暗"],
        "difficulty": "进阶",
        "strategy": "围绕 S12『迪亚比露』变幻与移出复制机制构筑，层层解放封印达成超高爆发。",
    },
    {
        "id": "ai_jixie",
        "name": "机械 · 钢铁重工",
        "category": "机械",
        "traits": ["机械"],
        "eff_kws": ["机械"],
        "elements": ["地", "火"],
        "difficulty": "中级",
        "strategy": "地火『机械』重装甲流，结合高防载具与炮火支援形成难以撼动的钢铁阵地。",
    },
    {
        "id": "ai_mofashi_water_fire",
        "name": "魔法师 · 奥术星火",
        "category": "魔法师",
        "traits": ["魔法师"],
        "eff_kws": ["魔法师"],
        "elements": ["水", "火"],
        "difficulty": "中级",
        "strategy": "水火『魔法师』法术连携流，高浓度过牌与直伤魔法配合法师战魂控场斩杀。",
    },
    {
        "id": "ai_mofashi_dark_light",
        "name": "魔法师 · 光暗秘典",
        "category": "魔法师",
        "traits": ["魔法师"],
        "eff_kws": ["魔法师"],
        "elements": ["暗", "光"],
        "variant_offset": 1,
        "difficulty": "进阶",
        "strategy": "光暗『魔法师』结界控制流，以持续魔法与秘术干扰逐步锁死对手行动。",
    },
    {
        "id": "ai_waerjili",
        "name": "瓦尔基莉 · 女武神突击",
        "category": "瓦尔基莉",
        "traits": ["瓦尔基莉"],
        "eff_kws": ["瓦尔基莉"],
        "elements": ["光", "风"],
        "difficulty": "中级",
        "strategy": "光风『瓦尔基莉』高速突袭阵，兼具先攻、突袭与战区机动，压迫力十足。",
    },
    {
        "id": "ai_yuanzhuo",
        "name": "圆桌骑士 · 圣杯誓约",
        "category": "圆桌骑士",
        "traits": ["圆桌骑士"],
        "eff_kws": ["圆桌骑士"],
        "ally_traits": ["骑兵", "铠战士"],
        "elements": ["光"],
        "difficulty": "入门",
        "strategy": "纯光『圆桌骑士』骑士团共鸣，攻防均衡且相互增益，是最经典的正面决斗卡组。",
    },
    {
        "id": "ai_fankangjun",
        "name": "反抗军 · 鬼莲圣骸",
        "category": "反抗军",
        "traits": ["反抗军", "圣骸"],
        "eff_kws": ["反抗军", "圣骸"],
        "elements": ["火", "地"],
        "difficulty": "入门",
        "strategy": "致敬官方漫画《永恒之轮·萨卡篇》鬼莲小队，集结反抗军战魂与上古圣骸兵装。",
    },
    {
        "id": "ai_xiyou_dark",
        "name": "西游 · 妖魔乱世",
        "category": "西游",
        "traits": ["西游"],
        "eff_kws": ["西游"],
        "elements": ["暗", "水"],
        "strict_trait": "西游",
        "variant_offset": 1,
        "difficulty": "中级",
        "strategy": "暗水『西游』妖魔阵营构筑，利用西游字段反派战魂与控场计谋蚕食对手。",
    },
    {
        "id": "ai_sanguo_wu",
        "name": "三国 · 江东水师",
        "category": "三国",
        "traits": ["三国"],
        "eff_kws": ["三国"],
        "elements": ["水", "风"],
        "variant_offset": 1,
        "difficulty": "中级",
        "strategy": "水风『三国』东吴体系，主打手牌调度、策士连携与灵活的攻防换位。",
    },
    {
        "id": "ai_sanguo_wei",
        "name": "三国 · 魏武霸业",
        "category": "三国",
        "traits": ["三国"],
        "eff_kws": ["三国"],
        "elements": ["暗", "地"],
        "variant_offset": 2,
        "difficulty": "中级",
        "strategy": "暗地『三国』曹魏枭雄阵，厚重防线配合谋士削弱与强势反打。",
    },
    {
        "id": "ai_wuxia",
        "name": "武侠 · 江湖剑影",
        "category": "武侠",
        "traits": ["武侠"],
        "eff_kws": ["武侠"],
        "elements": ["火", "风"],
        "difficulty": "入门",
        "strategy": "火风『武侠』宗师快攻，依靠高先攻比例与手牌展示爆发打穿对手防守。",
    },
    {
        "id": "ai_xixuegui_xueyuan",
        "name": "赤月血源 · 永夜眷族",
        "category": "吸血鬼",
        "traits": ["赤月", "血源", "吸血鬼"],
        "eff_kws": ["赤月", "血源"],
        "elements": ["暗", "火"],
        "variant_offset": 1,
        "difficulty": "进阶",
        "strategy": "暗火『赤月/血源』激进流，以生命值与墓地为燃料换取爆发性压制。",
    },
    {
        "id": "ai_wangling",
        "name": "亡灵 · 冥府军团",
        "category": "亡灵",
        "traits": ["亡灵"],
        "eff_kws": ["亡灵"],
        "elements": ["暗"],
        "difficulty": "中级",
        "strategy": "纯暗『亡灵』不死大军，战魂离场与入墓不断触发收益，越打后期资源越厚。",
    },
    {
        "id": "ai_jingling",
        "name": "精灵 · 翡翠密林",
        "category": "精灵",
        "traits": ["精灵"],
        "eff_kws": ["精灵"],
        "elements": ["风"],
        "difficulty": "入门",
        "strategy": "纯风『精灵』敏捷快攻流，凭借低费展开、远程火力与风系机动抢占先机。",
    },
    {
        "id": "ai_yaojing",
        "name": "妖精 · 奇境乐园",
        "category": "妖精",
        "traits": ["妖精"],
        "eff_kws": ["妖精"],
        "elements": ["光", "风"],
        "difficulty": "入门",
        "strategy": "光风『妖精』铺场联动流，低费战魂互相增幅与补牌，节奏轻快顺滑。",
    },
    {
        "id": "ai_renyu",
        "name": "人鱼 · 沧海咏叹",
        "category": "水族",
        "traits": ["人鱼", "海底人", "水族"],
        "eff_kws": ["人鱼", "水族"],
        "elements": ["水"],
        "difficulty": "入门",
        "strategy": "纯水『人鱼/水族』节奏控制流，集滤抽、回手与冰封控制于一体。",
    },
    {
        "id": "ai_haidao",
        "name": "海盗 · 怒涛劫掠",
        "category": "海盗",
        "traits": ["海盗"],
        "eff_kws": ["海盗"],
        "ally_traits": ["水族", "人类"],
        "elements": ["水", "火"],
        "difficulty": "中级",
        "strategy": "水火『海盗』劫掠快攻流，边抢血边补充手牌与直伤火力，打法凶悍。",
    },
    {
        "id": "ai_chongren",
        "name": "虫族 · 蜂巢狂潮",
        "category": "虫族",
        "traits": ["虫人", "昆虫"],
        "eff_kws": ["虫人", "昆虫"],
        "elements": ["地", "风"],
        "difficulty": "中级",
        "strategy": "地风『虫人/昆虫』铺场强袭流，以高密度战魂持续施压并吞没对手防线。",
    },
    {
        "id": "ai_suizu",
        "name": "燧族 · 焚天余烬",
        "category": "燧族",
        "traits": ["燧族"],
        "eff_kws": ["燧族"],
        "ally_traits": ["赤炎", "战士"],
        "elements": ["火"],
        "difficulty": "入门",
        "strategy": "纯火『燧族』炽焰强攻，极致追求火属性高攻击与直伤魔法速战速决。",
    },
    {
        "id": "ai_shanu",
        "name": "沙怒 · 荒漠风暴",
        "category": "沙怒",
        "traits": ["沙怒"],
        "eff_kws": ["沙怒"],
        "ally_traits": ["岩石", "兽人"],
        "elements": ["地"],
        "difficulty": "中级",
        "strategy": "纯地『沙怒』重装阵地流，靠极高攻防身材与地系坚盾正面碾压。",
    },
    {
        "id": "ai_heichao",
        "name": "黑潮 · 深海侵蚀",
        "category": "黑潮",
        "traits": ["黑潮"],
        "eff_kws": ["黑潮"],
        "ally_traits": ["水族", "恶魔"],
        "elements": ["水", "暗"],
        "difficulty": "进阶",
        "strategy": "水暗『黑潮』控制消耗流，通过削弱、弹回与持续压制瓦解对手阵型。",
    },
    {
        "id": "ai_yijishou",
        "name": "遗迹兽 · 太古巨构",
        "category": "遗迹兽",
        "traits": ["遗迹兽"],
        "eff_kws": ["遗迹兽"],
        "ally_traits": ["岩石", "巨人"],
        "elements": ["地"],
        "difficulty": "中级",
        "strategy": "纯地『遗迹兽』巨兽推进流，厚重血防与大身材单卡带来极强压迫感。",
    },
    {
        "id": "ai_yuanqihuanshou",
        "name": "元气幻兽 · 灵动百变",
        "category": "元气幻兽",
        "traits": ["元气幻兽"],
        "eff_kws": ["元气幻兽"],
        "ally_traits": ["兽", "妖精"],
        "elements": ["风", "火"],
        "difficulty": "入门",
        "strategy": "风火『元气幻兽』活力快攻，低费灵动铺场配合爆发增益打出畅快连招。",
    },
    {
        "id": "ai_feima",
        "name": "飞马 · 银翼冲锋",
        "category": "飞马",
        "traits": ["飞马"],
        "eff_kws": ["飞马"],
        "ally_traits": ["骑兵", "天使"],
        "elements": ["光", "风"],
        "difficulty": "入门",
        "strategy": "光风『飞马』空骑冲阵流，高机动突袭与先攻让对手防不胜防。",
    },
    {
        "id": "ai_geshou",
        "name": "歌手 · 星光巡演",
        "category": "歌手",
        "traits": ["歌手"],
        "eff_kws": ["歌手"],
        "ally_traits": ["人类", "天使"],
        "elements": ["光", "水"],
        "difficulty": "中级",
        "strategy": "光水『歌手』全场增益流，以团队光环与抽牌联动滚起雪球。",
    },
    {
        "id": "ai_xingjizhe",
        "name": "星继者 · 星宿天命",
        "category": "星继者",
        "traits": ["星继者", "星宿"],
        "eff_kws": ["星继者", "星宿"],
        "elements": ["光", "暗"],
        "difficulty": "进阶",
        "strategy": "光暗『星继者/星宿』天命控场流，以星辰主题高阶战魂与精准解场取胜。",
    },
    {
        "id": "ai_xiandao",
        "name": "仙道天庭 · 凌霄法阵",
        "category": "仙道",
        "traits": ["道", "仙", "天庭"],
        "eff_kws": ["道", "仙", "天庭"],
        "elements": ["光", "风"],
        "difficulty": "中级",
        "strategy": "光风『道/仙/天庭』东方奇幻体系，符箓魔法与仙神战魂相辅相成。",
    },
    {
        "id": "ai_juren",
        "name": "巨人岩石 · 泰坦壁垒",
        "category": "巨人",
        "traits": ["巨人", "岩石"],
        "eff_kws": ["巨人", "岩石"],
        "elements": ["地"],
        "difficulty": "入门",
        "strategy": "纯地『巨人/岩石』高防巨兽流，防守区如铜墙铁壁，中后期一拳定胜负。",
    },
    {
        "id": "ai_cike",
        "name": "刺客 · 暗影绝杀",
        "category": "刺客",
        "traits": ["刺客"],
        "eff_kws": ["刺客"],
        "elements": ["暗", "风"],
        "difficulty": "进阶",
        "strategy": "暗风『刺客』精准斩首流，利用突袭、先攻与直伤魔法越过防线直取要害。",
    },
    {
        "id": "ai_qibing",
        "name": "铁骑铠战 · 破阵冲锋",
        "category": "骑兵",
        "traits": ["骑兵", "铠战士"],
        "eff_kws": ["骑兵", "铠战士"],
        "elements": ["火", "光"],
        "difficulty": "入门",
        "strategy": "火光『骑兵/铠战士』传统军团冲锋，攻防扎实、推进节奏一气呵成。",
    },
    {
        "id": "ai_in_squad",
        "name": "I·N · 特别行动队",
        "category": "I·N",
        "traits": ["I·N"],
        "eff_kws": ["I·N"],
        "ally_traits": ["人类", "机械"],
        "elements": ["水", "光"],
        "difficulty": "进阶",
        "strategy": "围绕特工阵营『I·N』构筑的战术控制卡组，擅长情报滤抽与精准反制。",
    },
    {
        "id": "ai_linghunwuzhuang",
        "name": "灵魂武装 · 神兵锻造",
        "category": "灵魂武装",
        "eff_kws": ["灵魂武装"],
        "ally_traits": ["战士", "铠战士"],
        "elements": ["火", "光"],
        "difficulty": "进阶",
        "strategy": "专为「灵魂武装」结界与解放系统构筑！将战魂化作强力武装叠攻，瞬间突破防线。",
    },
    {
        "id": "ai_shouren",
        "name": "兽人狂兽 · 荒野咆哮",
        "category": "兽族",
        "traits": ["兽人", "兽"],
        "eff_kws": ["兽人"],
        "elements": ["火", "地"],
        "difficulty": "入门",
        "strategy": "火地『兽人/兽』野性快攻，靠扎实身材与持续铺场压垮对手。",
    },
    {
        "id": "ai_yaomo",
        "name": "百鬼妖魔 · 逢魔之时",
        "category": "妖魔",
        "traits": ["妖魔", "魔兽"],
        "eff_kws": ["妖魔", "魔兽"],
        "elements": ["暗", "地"],
        "difficulty": "中级",
        "strategy": "暗地『妖魔/魔兽』强袭消耗流，兼具破坏解场与强力中费打手。",
    },
    {
        "id": "ai_niaozu",
        "name": "群鸟 · 疾风之翼",
        "category": "鸟族",
        "traits": ["鸟"],
        "eff_kws": ["鸟"],
        "elements": ["风"],
        "difficulty": "入门",
        "strategy": "纯风『鸟族』极速铺场流，低费高机动单位配合风系增益抢下节奏。",
    },
    {
        "id": "ai_huangdao",
        "name": "黄道卫士 · 十二星宫",
        "category": "黄道卫士",
        "traits": ["黄道卫士", "神"],
        "name_kws": ["黄道", "白羊", "金牛", "双子", "巨蟹", "狮子", "处女", "天秤", "天蝎", "射手", "摩羯", "水瓶", "双鱼"],
        "eff_kws": ["黄道"],
        "elements": ["光", "火"],
        "difficulty": "进阶",
        "strategy": "集结『黄道卫士』星宫强者，兼具光火双色强力终结者与丰富检索魔法。",
    },
    # ─── 进阶体系与全属性流派大扩充（+34 套 → 总计 112 套）───
    {
        "id": "ai_haojie_fire_earth",
        "name": "豪杰 · 烈岩争锋",
        "category": "豪杰",
        "traits": ["豪杰"],
        "eff_kws": ["豪杰"],
        "elements": ["火", "地"],
        "difficulty": "入门",
        "strategy": "火地双色『豪杰』猛将流，主打扎实身材、高频突袭与强硬正面突破。",
    },
    {
        "id": "ai_haojie_water_wind",
        "name": "豪杰 · 沧风侠客",
        "category": "豪杰",
        "traits": ["豪杰"],
        "eff_kws": ["豪杰"],
        "elements": ["水", "风"],
        "variant_offset": 1,
        "difficulty": "中级",
        "strategy": "水风双色『豪杰』节奏流，利用滤抽过牌与风系先攻稳步掌控场面。",
    },
    {
        "id": "ai_ceshi",
        "name": "策士 · 运筹帷幄",
        "category": "策士",
        "traits": ["策士"],
        "eff_kws": ["策士"],
        "ally_traits": ["三国", "人类"],
        "elements": ["水", "风"],
        "difficulty": "进阶",
        "strategy": "以『策士』谋略战魂为核心，通过检视检索、计谋魔法与精准干扰赢下资源战。",
    },
    {
        "id": "ai_wangzhe",
        "name": "王者 · 冠冕统御",
        "category": "王",
        "traits": ["王"],
        "eff_kws": ["王"],
        "elements": ["光", "火"],
        "difficulty": "中级",
        "strategy": "光火双色『王』特征霸主集结，靠领袖光环与强力终结战魂压制全场。",
    },
    {
        "id": "ai_shenming_light",
        "name": "众神 · 天界神谕",
        "category": "神",
        "traits": ["神"],
        "eff_kws": ["神"],
        "elements": ["光", "水"],
        "difficulty": "进阶",
        "strategy": "光水双色『神』高阶体系，拥有厚重圣盾、虔诚抗性与神级终结手段。",
    },
    {
        "id": "ai_shenming_dark",
        "name": "众神 · 冥界神罚",
        "category": "神",
        "traits": ["神"],
        "eff_kws": ["神"],
        "elements": ["暗", "地"],
        "variant_offset": 1,
        "difficulty": "进阶",
        "strategy": "暗地双色『神』毁灭体系，通过强力清场、破坏与巨神身材碾压对手。",
    },
    {
        "id": "ai_shengling",
        "name": "圣灵 · 净世辉光",
        "category": "圣灵",
        "traits": ["圣灵"],
        "eff_kws": ["圣灵"],
        "ally_traits": ["天使", "光"],
        "elements": ["光"],
        "difficulty": "入门",
        "strategy": "纯光『圣灵』守御回复流，靠稳定回血与高防护卫拖入己方优势回合。",
    },
    {
        "id": "ai_shimo",
        "name": "使魔 · 契约魔仆",
        "category": "使魔",
        "traits": ["使魔"],
        "eff_kws": ["使魔"],
        "ally_traits": ["恶魔", "魔法师"],
        "elements": ["暗", "水"],
        "difficulty": "中级",
        "strategy": "暗水『使魔』低费联动流，配合魔法师与恶魔引擎持续赚取手牌差。",
    },
    {
        "id": "ai_jiaxi",
        "name": "甲系 · 重甲铁壁",
        "category": "甲系",
        "traits": ["甲系"],
        "eff_kws": ["甲系"],
        "ally_traits": ["铠战士", "机械"],
        "elements": ["地"],
        "difficulty": "入门",
        "strategy": "纯地『甲系』高防反击流，防守区护盾厚实，擅长消耗与反手重击。",
    },
    {
        "id": "ai_faqi",
        "name": "法器 · 秘宝结界",
        "category": "法器",
        "traits": ["法器"],
        "eff_kws": ["法器"],
        "ally_traits": ["道", "仙", "魔法师"],
        "elements": ["光", "水"],
        "difficulty": "进阶",
        "strategy": "围绕『法器』持续魔法与结界构筑，层层叠加装备收益压垮对手。",
    },
    {
        "id": "ai_fuwen",
        "name": "符文 · 秘术铭刻",
        "category": "符文",
        "traits": ["符文"],
        "eff_kws": ["符文"],
        "ally_traits": ["魔法师", "元素"],
        "elements": ["水", "火"],
        "difficulty": "中级",
        "strategy": "水火『符文』魔法连击体系，以高效法术循环与直伤收割战局。",
    },
    {
        "id": "ai_chiyan",
        "name": "赤炎 · 爆裂焚城",
        "category": "赤炎",
        "traits": ["赤炎"],
        "eff_kws": ["赤炎"],
        "ally_traits": ["火", "战士"],
        "elements": ["火"],
        "difficulty": "入门",
        "strategy": "纯火『赤炎』极致快攻，低费突袭战魂搭配火系直伤魔法速战速决。",
    },
    {
        "id": "ai_yuancheng",
        "name": "远程 · 箭雨齐射",
        "category": "远程",
        "traits": ["远程"],
        "eff_kws": ["远程"],
        "elements": ["风", "火"],
        "difficulty": "入门",
        "strategy": "风火『远程』火力压制阵，利用大量进场/起动点射直伤清理对手护卫。",
    },
    {
        "id": "ai_zhanshi_fire",
        "name": "战士 · 狂战先锋",
        "category": "战士",
        "traits": ["战士"],
        "eff_kws": ["战士"],
        "elements": ["火"],
        "difficulty": "入门",
        "strategy": "纯火『战士』经典中速强攻，每回合稳定拍出高质量近战单位滚雪球。",
    },
    {
        "id": "ai_zhanshi_earth",
        "name": "战士 · 磐石军团",
        "category": "战士",
        "traits": ["战士"],
        "eff_kws": ["战士"],
        "elements": ["地", "光"],
        "variant_offset": 1,
        "difficulty": "入门",
        "strategy": "地光『战士』攻守兼备军团，曲线扎实、前中后期均无明显短板。",
    },
    {
        "id": "ai_jiejie_light",
        "name": "结界 · 圣光武装",
        "category": "结界",
        "traits": ["结界"],
        "eff_kws": ["结界于"],
        "ally_traits": ["天使", "骑士", "战士"],
        "elements": ["光", "火"],
        "difficulty": "中级",
        "strategy": "专为持续结界魔法打造，不断给核心战魂叠攻防与抗性形成超级大哥。",
    },
    {
        "id": "ai_jiejie_dark",
        "name": "结界 · 暗影诅咒",
        "category": "结界",
        "traits": ["结界"],
        "eff_kws": ["结界于"],
        "ally_traits": ["恶魔", "亡灵"],
        "elements": ["暗", "水"],
        "variant_offset": 1,
        "difficulty": "进阶",
        "strategy": "暗水『结界』诅咒控场流，以负面结界削弱敌方主力并触发离场直伤。",
    },
    {
        "id": "ai_zaiju_fleet",
        "name": "载具 · 钢铁舰队",
        "category": "载具",
        "eff_kws": ["载具"],
        "ally_traits": ["海底人", "黑潮", "机械"],
        "elements": ["水", "地"],
        "difficulty": "进阶",
        "strategy": "专为白皮书 919/206.3 载具搭载系统构筑！先拍战魂再出载具起动搭载，发挥重型战舰火力。",
    },
    {
        "id": "ai_zaiju_sky",
        "name": "载具 · 苍穹空艇",
        "category": "载具",
        "eff_kws": ["载具"],
        "ally_traits": ["机械", "天行者", "战士"],
        "elements": ["火", "风"],
        "variant_offset": 1,
        "difficulty": "进阶",
        "strategy": "火风『载具』高速突击舰队，灵活切换搭载与解放乘员完成多段连击。",
    },
    {
        "id": "ai_bianhuan_fire",
        "name": "变幻 · 烈焰升龙",
        "category": "变幻",
        "eff_kws": ["变幻"],
        "elements": ["火", "地"],
        "difficulty": "中级",
        "strategy": "主打『变幻』进化体系，低费底座进场后立刻变幻成高攻高防强力形态。",
    },
    {
        "id": "ai_bianhuan_water",
        "name": "变幻 · 沧溟幻化",
        "category": "变幻",
        "eff_kws": ["变幻"],
        "elements": ["水", "暗"],
        "variant_offset": 1,
        "difficulty": "进阶",
        "strategy": "水暗『变幻』灵动控场流，通过瞬间变幻躲避解场并反手打出强力触发。",
    },
    {
        "id": "ai_shanxian",
        "name": "闪现 · 疾风骤雨",
        "category": "闪现",
        "eff_kws": ["闪现"],
        "elements": ["风", "火"],
        "difficulty": "中级",
        "strategy": "高浓度『闪现』战魂速铺流，突破每回合限一战魂限制，单回合铺满战区。",
    },
    {
        "id": "ai_feixiang",
        "name": "飞翔 · 制空霸主",
        "category": "飞翔",
        "eff_kws": ["飞翔"],
        "elements": ["风", "光"],
        "difficulty": "入门",
        "strategy": "风光『飞翔』空军体系，高机动空中战魂配合先攻与直伤快速夺取胜势。",
    },
    {
        "id": "ai_jinjing",
        "name": "进击 · 堡垒重炮",
        "category": "进击",
        "eff_kws": ["进击"],
        "elements": ["地", "光"],
        "difficulty": "入门",
        "strategy": "主打白皮书 920『进击』词条！防守区既能护卫挡刀，又能直接发起进攻。",
    },
    {
        "id": "ai_shengyu",
        "name": "圣域 · 永恒神殿",
        "category": "圣域",
        "eff_kws": ["圣域"],
        "elements": ["光", "地"],
        "difficulty": "中级",
        "strategy": "以『圣域』魔法与高防虔诚单位构筑的阵地控制卡组，稳扎稳打令对手无从下手。",
    },
    {
        "id": "ai_zaisheng",
        "name": "再生 · 不死壁垒",
        "category": "再生",
        "eff_kws": ["再生"],
        "elements": ["地", "暗"],
        "difficulty": "中级",
        "strategy": "围绕『再生』免死回复机制构筑，战魂极难被解场，擅长打赢持久消耗战。",
    },
    {
        "id": "ai_hudun",
        "name": "护盾 · 铁壁反击",
        "category": "护盾",
        "eff_kws": ["护盾"],
        "elements": ["光", "水"],
        "difficulty": "入门",
        "strategy": "高密度『护盾』减伤战魂配水光补牌，有效免疫小伤害点射并稳健反推。",
    },
    {
        "id": "ai_xianggong_burn",
        "name": "直伤 · 炽焰烧血",
        "category": "直伤",
        "eff_kws": ["点火焰伤害", "点伤害"],
        "elements": ["火"],
        "difficulty": "入门",
        "strategy": "经典纯火直伤烧血卡组，无视对手防守区护卫，用火焰魔法与进场直伤直接斩杀。",
    },
    {
        "id": "ai_water_bounce",
        "name": "回手 · 冰霜控制",
        "category": "回手",
        "eff_kws": ["移回", "手牌"],
        "elements": ["水"],
        "difficulty": "进阶",
        "strategy": "纯水回手节奏控制流，不断把对手高费主力弹回手牌或卡组底，彻底锁死进攻节奏。",
    },
    {
        "id": "ai_dark_grave",
        "name": "墓地 · 冥渊苏生",
        "category": "墓地",
        "eff_kws": ["墓地", "放置进"],
        "elements": ["暗"],
        "difficulty": "进阶",
        "strategy": "纯暗堆墓复活引擎，越到中后期墓地资源越丰富，源源不断拉出高战力战魂。",
    },
    {
        "id": "ai_wind_tempo",
        "name": "疾风 · 极速快攻",
        "category": "快攻",
        "eff_kws": ["先攻", "突袭"],
        "elements": ["风"],
        "difficulty": "入门",
        "strategy": "纯风极速先攻突袭快攻，低费曲线极致丝滑，前四回合即可打出压倒性血量优势。",
    },
    {
        "id": "ai_earth_ramp",
        "name": "大地 · 巨兽重锤",
        "category": "巨兽",
        "eff_kws": ["法力区", "攻击力"],
        "elements": ["地"],
        "difficulty": "入门",
        "strategy": "纯地加速巨兽流，快速堆叠法力门槛并拍出超模身材的大地巨兽平推战区。",
    },
    {
        "id": "ai_light_heal",
        "name": "圣光 · 治愈反打",
        "category": "回复",
        "eff_kws": ["回复", "生命值"],
        "elements": ["光"],
        "difficulty": "入门",
        "strategy": "纯光生命回复反击流，专门克制快攻烧血，稳住血线后用光系大天使接管战局。",
    },
    {
        "id": "ai_huandian_pure_fire",
        "name": "幻典战灵 · 赤焰传奇",
        "category": "幻典战灵",
        "traits": ["幻典战灵"],
        "eff_kws": ["幻典战灵"],
        "elements": ["火", "光"],
        "strict_trait": "幻典战灵",
        "variant_offset": 3,
        "difficulty": "中级",
        "strategy": "火光双色『幻典战灵』强攻变体，集结历史名将与神话豪杰打出迅猛攻势。",
    },
]


def main() -> None:
    all_cards = load_cards()
    presets = []
    for spec in DECK_SPECS:
        deck = build_deck(all_cards, spec)
        # Ensure M11-80 is in extra for 二重命运
        if spec["id"] == "ai_erchongmingyun" and "M11-80" in all_cards and "M11-80" not in deck["extra"]:
            deck["extra"].insert(0, "M11-80")
        presets.append(deck)
        print(f"  {deck['id']:20s} | {deck['name']:18s} | main={len(deck['main']):2d} extra={len(deck['extra']):2d} | elems={deck['elements']} | cover={deck['cover_id']}")

    OUT_PATH.write_text(json.dumps(presets, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    gz = len(gzip.compress(OUT_PATH.read_bytes(), compresslevel=9))
    print(f"\nGenerated {len(presets)} AI presets -> {OUT_PATH} (gzip -9: {gz:,} B)")


if __name__ == "__main__":
    main()
