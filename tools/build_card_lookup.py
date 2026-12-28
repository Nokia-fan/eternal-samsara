#!/usr/bin/env python3
"""Build a standalone, read-only Eternal Samsara card lookup site."""

from __future__ import annotations

import json
import hashlib
import os
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "docs" / "cards" / "lookup"
OUTPUT = SOURCE / "dist"
IMAGE_DIR = OUTPUT / "images"
_RAPID_OCR_ENGINE = None
_RAPID_OCR_TRIED = False


def read_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def series_for(card_id: str, source: str = "") -> str:
    if card_id.upper().startswith("GG20"):
        return "GG"
    if source and "/" in source:
        parts = source.split("/")
        head = parts[0].strip()
        if head.upper() == "V3.3" and len(parts) >= 2:
            head = parts[1].strip()
        if head and head not in ("特殊编号", "PN系列", "PA系列", "CB系列"):
            return head.upper()
    match = re.match(r"([A-Za-z0-9]+?)-", card_id)
    return match.group(1).upper() if match else card_id.split("-", 1)[0].upper()


_NOISE_OCR_LINE = re.compile(
    r"^(?:ILLUS.*|©?\s*20\d{2}.*|QIANQI.*|CHINAANIMATION.*|ETERNAL\s*SAMSARA.*|GLANDI.*|WAR\s*SOU[LI]|WAR|ANNIVERSARY|[456G]?TH|NO\.?\s*\d+|[:;]?\s*[A-Z]{1,3}\d{2,4}|\d{1,3}%|\d{2,4}|(?:M\d+|G\d+|S\d+|P\d+|SP|SS|GG|JX|SX|SD|PA|PN|BX|CB|EL|T\d|TW|YY|4TH|5TH|6TH|NOID)-[A-Z]?\d+.*)$",
    re.IGNORECASE,
)

_TRAILING_BOILERPLATE = re.compile(
    r"(?:ILLUS|QIANQI|CHINAANIMATION|GLANDI|ANIMATION|HTSRESERVED|RESERVED|CORLLLTO|CO\.?,?\s*LTD|©?\s*20\d{2}千|C\s*20\d{2}|0201\d-|C:\s*\d+\s*\d+|千[年智蒙照]动|英社|版权)",
    re.IGNORECASE,
)

_APDP_LINE = re.compile(r"^\s*(\d{1,2})\s*/\s*(\d{1,2})\s*$")
_TRAIT_WHITELIST: set[str] = set()


def set_trait_whitelist(cards: list[dict]) -> None:
    _TRAIT_WHITELIST.clear()
    traits_file = SOURCE / "known_traits.json"
    if traits_file.is_file():
        for trait in read_json(traits_file):
            trait = str(trait).strip()
            if trait:
                _TRAIT_WHITELIST.add(trait)
    for card in cards:
        for trait in card.get("traits") or []:
            trait = str(trait).strip()
            if len(trait) >= 2:
                _TRAIT_WHITELIST.add(trait)


_KEYWORD_LINE_RE = re.compile(
    r"(?:场上唯一|[『「【][^』」】]+[』」】]\s*唯一|瞬间|闪现|突袭|防守|先攻|飞翔|进击|持续|灵魂武装|额外构筑|魔法抗性\s*[（(]?\d*[）)]?|再生\s*[（(]?\d*[）)]?|变幻\s*[「『【][^」』】]+[」』】]?|限定|载具\s*[（(]\s*\d+\s*[）)])"
)
_KEYWORD_TOKEN_RE = re.compile(
    r"(?:场上唯一|[『「【][^』」】]+[』」】]\s*唯一|[『「【][^』」】]+[』」】]\s*载具\s*[（(]\s*\d+\s*[）)]|载具\s*[（(]\s*\d+\s*[）)]|[①②③④⑤⑥⑦⑧⑨⑩\d〇○●·\-\s]*变幻\s*[『「【]?[^』」】\s]+[』」】]|魔法抗性\s*[（(]?\d*[）)]?|再生\s*[（(]?\d*[）)]?|灵魂武装|额外构筑|瞬间|闪现|突袭|防守|先攻|飞翔|进击|持续|限定)"
)


def split_keywords(lines: list[str]) -> list[str]:
    """Split glued keyword lines like '场上唯一瞬间先攻突袭' into discrete badges."""
    result: list[str] = []
    for raw_line in lines:
        line = str(raw_line or "").strip()
        if not line:
            continue
        matches = [m.group(0).strip() for m in _KEYWORD_TOKEN_RE.finditer(line)]
        if matches:
            for token in matches:
                # Normalize trailing unmatched opening/closing brackets on shift keyword
                token = re.sub(r"([『「【][^』」】\s]+)$", lambda m: m.group(1) + ("』" if m.group(1)[0] == "『" else "」" if m.group(1)[0] == "「" else "】") if not re.search(r"[』」】]$", m.group(1)) else m.group(1), token)
                if len(token) and "变幻" in token and not re.search(r"变幻[『「【]", token):
                    token = re.sub(r"变幻([^』」】]+)([』」】])$", lambda m: "变幻" + ("『" if m.group(2) == "』" else "「" if m.group(2) == "」" else "【") + m.group(1) + m.group(2), token)
                token = re.sub(r"[\s·○]+变幻", "变幻", token)
                if token and token not in result:
                    result.append(token)
        elif len(line) <= 20:
            if line not in result:
                result.append(line)
    return result


def load_overrides(*names: str) -> dict[str, dict]:
    merged: dict[str, dict] = {}
    override_dir = SOURCE / "overrides"
    for name in names:
        path = override_dir / name
        if path.is_file():
            data = read_json(path)
            if isinstance(data, dict):
                for cid, entry in data.items():
                    if isinstance(entry, dict):
                        merged[cid] = entry
    return merged
_SKILL_START_RE = re.compile(
    r"^[（(\[【]?\s*(触发|起动\s*\d*|自动|规则|灵石)\s*[）)\]】]?[：:·\s—\-→]*"
)
_SKILL_ONLY_HEADER_RE = re.compile(
    r"^[（(\[【]?\s*(触发|起动\s*\d*|自动|规则|灵石)\s*[）)\]】]?[：:·\s]*$"
)


def split_concatenated_traits(text: str) -> list[str]:
    """Split concatenated trait text like '人类武将三国' using longest-match."""
    if not text or not _TRAIT_WHITELIST:
        return []
    ordered = sorted(_TRAIT_WHITELIST, key=len, reverse=True)
    result: list[str] = []
    compact = re.sub(r"[\s/·、，,]+", "", text)
    i = 0
    matched_chars = 0
    while i < len(compact):
        hit = None
        for trait in ordered:
            if compact.startswith(trait, i):
                # Avoid splitting a single-char trait out of random prose
                if len(trait) == 1 and len(compact) > 6 and not result:
                    continue
                hit = trait
                break
        if hit:
            if hit not in result:
                result.append(hit)
            i += len(hit)
            matched_chars += len(hit)
        else:
            i += 1
    # Require that matched traits explain most of the line to prevent false hits.
    if compact and (matched_chars / len(compact)) < 0.65:
        return []
    return result


def parse_card_sections(ocr: str, known_name: str = "") -> dict:
    """Split OCR text into structured card sections:
    keywords, skills ([{kind, text}]), flavor (bottom story line), traits (list).
    """
    lines = [line.strip() for line in (ocr or "").splitlines() if line.strip()]
    if not lines:
        return {"keywords": [], "skills": [], "flavor": "", "traits": [], "ap": None, "dp": None}

    # 1. Strip bottom AP/DP, rarity tags, and any artist name line after a rarity badge.
    ap, dp = extract_ap_dp(ocr)
    work = list(lines)
    _RARITY_ONLY_RE = re.compile(r"^(?:PR|SP|SR|UR|HR|RR|CR|R|C|U|EX|SE)$", re.IGNORECASE)
    # If a rarity badge appears near the bottom (within last 3 lines), drop it and everything after it (artist/copyright).
    if len(work) >= 4:
        for r_idx in range(len(work) - 1, max(1, len(work) - 4), -1):
            if _RARITY_ONLY_RE.match(work[r_idx]) and (r_idx == len(work) - 1 or len(work[r_idx + 1]) <= 14):
                work = work[:r_idx]
                break
    while work and (
        _APDP_LINE.match(work[-1])
        or _RARITY_ONLY_RE.match(work[-1])
        or _NOISE_OCR_LINE.match(work[-1])
        or (not re.search(r"[\u3400-\u9fff]", work[-1]) and len(work[-1]) <= 24)
    ):
        work.pop()

    # 2. Extract bottom trait lines (one or more consecutive lines that cleanly tokenize as traits),
    # and handle cards where AP/DP sits above the trait line (like M2-01, S12-C01).
    traits: list[str] = []
    for _ in range(2):
        while work:
            last = work[-1]
            if _APDP_LINE.match(last) or re.match(r"^(?:PR|SP|SR|UR|HR|RR|CR|R|C|U|EX|SE)$", last, re.IGNORECASE):
                work.pop()
                continue
            if len(last) <= 18 and not re.search(r"[。！？；，、\"'“”]", last) and not _SKILL_START_RE.match(last):
                candidate = last.replace("垦夜行者", "昼夜行者")
                tokens = split_concatenated_traits(candidate)
                if tokens:
                    for tok in reversed(tokens):
                        if tok not in traits:
                            traits.insert(0, tok)
                    work.pop()
                    continue
            break

    # 3. Drop leading card name line(s) if we're parsing from the top.
    idx = 0
    if work and (
        (known_name and len(work[0]) <= max(18, len(known_name) + 4))
        or (not _SKILL_START_RE.match(work[0]) and not _KEYWORD_LINE_RE.search(work[0]) and len(work[0]) <= 18)
    ):
        idx = 1
        # Handle 2-line titles like '迪亚比露' + '（封印解除23%）'
        if idx < len(work) and re.match(r"^[（(].+[）)]?$", work[idx]) and len(work[idx]) <= 16:
            idx += 1

    # 4. Collect keyword/restriction/shift lines before the first skill block.
    keywords: list[str] = []
    while idx < len(work):
        line = work[idx]
        if _SKILL_START_RE.match(line):
            break
        if _KEYWORD_LINE_RE.search(line) and not re.search(r"(?:此卡进场|此卡受到|此卡攻击|此卡免疫|可以把|然后，|抽[一二三\d]张|造成\d|破坏对方)", line):
            keywords.append(line)
            idx += 1
            continue
        break

    # 5. Collect skill blocks and separate trailing flavor text (short story / quote).
    body_lines = work[idx:]
    skills: list[dict] = []
    flavor_lines: list[str] = []

    # Separate trailing flavor lines from the bottom up.
    rule_hint_re = re.compile(
        r"(?:此卡|我方|对方|回合|抽[一二三四\d]张|造成\d|破坏|移出游戏|移回|放置进|检视|舍弃|治疗|法力费用|战斗伤害|不能被|免疫|→|->|\+\d|-\d|触发|起动|自动|规则|灵石|效果|魔法抗性|卡牌为|战魂[，,。]|魔法[，,。]|额外卡组|主卡组)"
    )
    while body_lines:
        last = body_lines[-1]
        if _SKILL_START_RE.match(last) or rule_hint_re.search(last):
            break
        if len(last) >= 5 and len(last) <= 42 and re.search(r"[。！？…”\"」』?？]$", last):
            flavor_lines.insert(0, last)
            body_lines.pop()
            continue
        if flavor_lines and len(last) >= 4 and len(last) <= 42 and not rule_hint_re.search(last):
            # Do not pull a short wrap-around ending like '果。' from the previous skill line
            if len(last) <= 4 and re.search(r"[。！？]$", last):
                break
            flavor_lines.insert(0, last)
            body_lines.pop()
            continue
        break

    # Merge skill body into distinct labeled blocks.
    pending_kind: str | None = None
    for line in body_lines:
        header_only = _SKILL_ONLY_HEADER_RE.match(line)
        if header_only:
            pending_kind = re.sub(r"\s+", "", header_only.group(1))
            continue
        skill_match = _SKILL_START_RE.match(line)
        if skill_match:
            kind = re.sub(r"\s+", "", skill_match.group(1))
            rest = line[skill_match.end():].strip()
            if rest:
                skills.append({"kind": kind, "text": rest})
                pending_kind = None
            else:
                pending_kind = kind
            continue
        if pending_kind:
            skills.append({"kind": pending_kind, "text": line})
            pending_kind = None
        elif skills:
            skills[-1]["text"] += line
        else:
            skills.append({"kind": "效果", "text": line})

    # 5b. Fix OCR vertical-center badge drift:
    # In Eternal Samsara cards the left-column badge ([触发]/[起动1]/[自动]/[规则]) is
    # vertically centered against a 2-3 line effect block, so OCR Y-sorting frequently
    # places the badge BETWEEN line 1 and line 2 of the same sentence (e.g. M4-67).
    def _looks_like_new_skill_start(text: str) -> bool:
        t = text.strip()
        if re.match(r"^(?:[①②③④⑤⑥⑦⑧⑨⑩\d]+[\s①②③④⑤⑥⑦⑧⑨⑩]*→|→|#|灵石|若我方|若对方|若此卡|此卡(?!的|以|进|受|造)|我方(?!玩家\s*$|场\s*$)|对方(?!玩家\s*$)|把我方|把对方|把我方墓|把此卡|把我方手|从手牌|回合开始|结界于)", t):
            return True
        return False

    def _is_clearly_incomplete_ending(text: str) -> bool:
        t = text.strip()
        if not t or re.search(r"[。！？；”」』）】]$", t):
            return False
        if re.search(r"[，、,：:]$", t):
            return True
        # Ends mid-phrase on characters that virtually never terminate a rule sentence
        if re.search(r"(?:的|以|为|于|将|把|被|与|和|或|并|向|从|在|玩|征|特|卡|张|合|计|费|效|果|游|戏|手|墓|战|区|组|顶|底|上|下|中|内|外|之|其|此|该|本|每|各|若|则|能|可|不|均|都|仍|只|先|再|后)$", t):
            return True
        return False

    def _is_clearly_continuation_start(text: str) -> bool:
        t = text.strip()
        if re.match(r"^(?:然后|并且|并把|并将|并抽|并可|否则|下[，,。]|上[，,。]|中[，,。]|家|牌|魂|魔法|载具|卡牌|战魂|的|『|「|【|从卡组|移出|移回|放置|破坏|造成|治疗|舍弃|得到|失去|时[，,。]|后[，,。])", t):
            return True
        return False

    def _is_mid_badge_split(prev_sk: dict, cur_sk: dict) -> bool:
        pk, pt = prev_sk.get("kind", ""), prev_sk.get("text", "").strip()
        ck, ct = cur_sk.get("kind", ""), cur_sk.get("text", "").strip()
        if ck not in ("触发", "起动1", "起动2", "起动3", "自动", "规则", "灵石") or not pt or not ct:
            return False
        if re.search(r"[。！？；]$", pt):
            return False
        if _looks_like_new_skill_start(ct):
            # Only merge if the previous line literally ends mid-word with a comma or particle
            if not re.search(r"[，、,的以]$", pt):
                return False
        if _is_clearly_incomplete_ending(pt):
            return True
        if pk == "效果" and _is_clearly_continuation_start(ct):
            return True
        # When prev is an unlabeled fragment immediately followed by a short ending fragment
        if pk == "效果" and len(ct) <= 18 and re.search(r"[。！？]$", ct) and not _looks_like_new_skill_start(ct):
            return True
        return False

    merged_skills: list[dict] = []
    for sk in skills:
        if merged_skills and _is_mid_badge_split(merged_skills[-1], sk):
            prev = merged_skills[-1]
            # Reattach the drifted badge onto the unlabeled first line (e.g. M4-67).
            if prev["kind"] == "效果":
                prev["kind"] = sk["kind"]
            elif prev["kind"] == "灵石" and sk["kind"] in ("触发", "起动1", "起动2", "起动3", "自动", "规则"):
                prev["kind"] = sk["kind"]
                if not prev["text"].startswith("灵石"):
                    prev["text"] = "灵石：" + prev["text"]
            prev["text"] = prev["text"].rstrip() + sk["text"].lstrip()
        else:
            merged_skills.append(sk)
    skills = merged_skills

    # 6. Post-clean the last skill if OCR fused trailing flavor sentences after a rule period.
    if not flavor_lines and skills:
        last_text = skills[-1]["text"].strip()
        # Look for a sentence boundary where the trailing sentence(s) have no rule terminology.
        parts = re.split(r"(?<=[。！？])", last_text)
        parts = [p for p in parts if p.strip()]
        if len(parts) >= 2:
            tail_flavor: list[str] = []
            while len(parts) >= 2 and not rule_hint_re.search(parts[-1]) and len(parts[-1].strip()) <= 50:
                if re.search(r"^[「『“\"]?.{3,}[。！？…”\"」』]$", parts[-1].strip()):
                    tail_flavor.insert(0, parts.pop().strip())
                else:
                    break
            if tail_flavor and "".join(parts).strip():
                skills[-1]["text"] = "".join(parts).strip()
                flavor_lines = tail_flavor

    return {
        "keywords": split_keywords(keywords),
        "skills": skills,
        "flavor": "\n".join(flavor_lines).strip(),
        "traits": traits,
        "ap": ap,
        "dp": dp,
    }


_INLINE_TAIL_FOOTER_RE = re.compile(
    r"(?:(?:UR|SR|PR|RR|CR|HR|EX|SE|RIQ|RI|R|C|U)?\s*(?:M\d+|G\d+|S\d+|P\d+|SP|SS|GG|JX|SX|SD|PA|PN|BX|CB|EL|T\d|TW|YY|4TH|5TH|6TH|NOID)[-,]\s*[A-Z]?\d+.*|(?:UR|SR|PR|RR|CR)?\s*(?:[I1T]LLUS|TLLUS|CNLLUS|IANQI|JON\.LTD|QIANQI|QIANYUA|QIANSI|CHINAANIMATION|ANIMATION|©\s*20\d{2}|O?201[0-9]|0201[0-9]).*)$",
    re.IGNORECASE,
)


def strip_ocr_noise(value: str) -> str:
    lines = [line.strip() for line in (value or "").splitlines() if line.strip()]
    cleaned = []
    seen_cjk = False
    for line in lines:
        has_cjk = bool(re.search(r"[\u3400-\u9fff]", line))
        # Drop pure watermark/print-mark lines before the first Chinese line.
        if not seen_cjk and _NOISE_OCR_LINE.match(line):
            continue
        if not has_cjk and re.match(r"^(?:LT\d+|[:;]LT\d+|\d{2,3}%?|WAR\s*SOU[LI]|WAR|NO\.?\s*\d+)$", line, re.IGNORECASE):
            continue
        # Strip inline card-ID/rarity/ILLUS footer fused onto the end of a Chinese line
        # (even when OCR fused it without any preceding space).
        if seen_cjk:
            m_tail = _INLINE_TAIL_FOOTER_RE.search(line)
            if m_tail:
                prefix = line[:m_tail.start()].strip()
                if prefix:
                    line = prefix
                else:
                    continue
        if has_cjk:
            seen_cjk = True
        cleaned.append(line)
    # Trim trailing illustrator / copyright / duplicate card-number boilerplate lines.
    while cleaned:
        last = cleaned[-1]
        if _TRAILING_BOILERPLATE.search(last) or _NOISE_OCR_LINE.match(last):
            cleaned.pop()
            continue
        break
    return "\n".join(cleaned)


def extract_auto_name(ocr: str) -> str:
    lines = [line.strip() for line in (ocr or "").splitlines() if line.strip()]
    for idx, line in enumerate(lines[:4]):
        if not line or len(line) < 2 or len(line) > 28:
            continue
        if re.match(r"^(?:NO\.?\s*\d+|WAR\s*SOU[LI]|WAR|SP|PR|UR|SR|RR|CR)$", line, re.IGNORECASE):
            continue
        # Skip standalone keyword/header lines (avoid dropping real names like '防守反击').
        if re.match(r"^(?:场上唯一|瞬间|闪现|突袭|防守|先攻|飞翔|进击|持续|埋伏|触发|起动\d*|自动|规则|灵石|额外构筑|魔法抗性[（(]?\d*[）)]?|再生[（(]?\d*[）)]?|[「『【][^」』】]+[」』】]限定|\s)+$", line):
            continue
        # Skip obvious effect prose lines.
        if re.search(r"(?:^[\"'`\\|<>{}\[\]^_~=）)]|此卡|我方|对方|回合|使用中|攻击力|防御力|法力费用|造成\d|抽[一二三四\d]张|检视|舍弃|移出游戏|移回手牌|放置进|破坏对方|得到[+\-]|失去[其所])", line):
            continue
        # Prefer line 0/1 even when it contains English letters, digits, dashes or !
        # (fixes F·R-狄图伊, T36-座头鲸, WAKE-UP!, 永生之鞘-Annwyn, 雷神之锤-Mjolnir).
        has_cjk = bool(re.search(r"[\u3400-\u9fff]", line))
        is_latin_title = bool(re.match(r"^[A-Z][A-Za-z0-9\s\-·!?.]{2,20}$", line)) and idx == 0
        if has_cjk or is_latin_title:
            # Close a missing trailing Chinese parenthesis if OCR clipped the right edge.
            if line.count("（") == 1 and line.count("）") == 0:
                line += "）"
            # Append a parenthesized subtitle on the next line (e.g. '执刃—阿尔法' + '（原种）').
            if idx + 1 < len(lines) and re.match(r"^[（(][^）)]{1,12}[）)]$", lines[idx + 1]):
                line += lines[idx + 1]
            return line
    return ""


def extract_ap_dp(ocr: str) -> tuple[int | None, int | None]:
    lines = [line.strip() for line in (ocr or "").splitlines() if line.strip()]
    # Search near the bottom of the card text first (where stats are printed).
    for line in reversed(lines[-6:]):
        match = _APDP_LINE.match(line)
        if match:
            ap, dp = int(match.group(1)), int(match.group(2))
            if 0 <= ap <= 30 and 0 <= dp <= 30:
                return ap, dp
    return None, None


def extract_auto_traits(ocr: str) -> list[str]:
    """Conservative fallback: only tokenize short trailing lines without sentence punctuation.
    Never mine traits from flavor prose like '龙人族的守护神兽之一，受到神灵的护佑'.
    """
    if not _TRAIT_WHITELIST:
        return []
    lines = [line.strip() for line in (ocr or "").splitlines() if line.strip()]
    found: list[str] = []
    for line in reversed(lines[-4:]):
        if len(line) > 16 or re.search(r"[。！？；，、,：:“”\"'（）()→]|的|了|与|和|在|是|被|把|将|此卡|我方|对方", line):
            continue
        tokens = split_concatenated_traits(line)
        if tokens:
            for tok in tokens:
                if tok not in found:
                    found.append(tok)
            if len(found) >= 4:
                break
    return found


def extract_auto_type(terms: str, ocr: str, is_landscape: bool = False, ap: int | None = None, dp: int | None = None) -> str:
    head = "\n".join((ocr or "").splitlines()[:6])
    combined = f"{head}\n{terms[:120]}"
    if "持续" in combined or "结界于我方场上" in ocr[:160] or "结界于场上" in ocr[:160]:
        return "持续魔法"
    # Vehicle capacity marker (e.g. '『三国』载具(1)') must be checked BEFORE AP/DP!
    if re.search(r"载具\s*[（(]\s*\d+\s*[）)]", combined) or re.search(r"(?:^|\n)\s*搭载", ocr[:120]):
        return "载具"
    if "灵魂武装" in head and (ap is None or dp is None):
        return "灵魂武装"
    if ap is not None and dp is not None:
        return "战魂"
    if re.search(r"WAR\s*SOU[LI]", ocr[:80], re.IGNORECASE):
        return "战魂"
    if re.search(r"(?:唯一|变幻|突袭|防守|先攻|飞翔|进击|闪现|再生|魔法抗性)", head):
        return "战魂"
    if is_landscape:
        return "阵型"
    if "触发" in head or "起动" in head:
        # Unit/permanent keywords strongly indicate a War Soul over a one-shot Spell
        if re.search(r"(?:进场时|攻击时|被移出游戏时|战魂免疫)", ocr[:200]):
            return "战魂"
    if re.search(r"(?:^|\n)\s*瞬间\s*(?:\n|$)", head) and re.search(r"(?:抽|造成|破坏|移回|检索|治疗|舍弃|放回)", ocr[:220]):
        return "魔法"
    return ""


def normalize_text(value: str) -> str:
    return re.sub(r"[\s，。；：、\"'「」『』【】\[\]()（）·—\-_/]+", "", value or "").casefold()


def has_card_ocr_text(value: str) -> bool:
    return len(re.findall(r"[\u3400-\u9fff]", value or "")) >= 5


def clean_ocr(value: str) -> str:
    lines = []
    for line in (value or "").splitlines():
        line = line.strip()
        line = re.sub(r"(?<=[\u3400-\u9fff])\s+(?=[\u3400-\u9fffA-Za-z0-9「『【])", "", line)
        line = re.sub(r"(?<=[A-Za-z0-9])\s+(?=[\u3400-\u9fff「『【])", "", line)
        line = re.sub(r"\s+([，。；：、\]\)」』】])", r"\1", line)
        line = re.sub(r"([「『【\[\(])\s+", r"\1", line)
        if line:
            lines.append(line)
    return "\n".join(lines)


def get_rapid_ocr_engine():
    global _RAPID_OCR_ENGINE, _RAPID_OCR_TRIED
    if _RAPID_OCR_TRIED:
        return _RAPID_OCR_ENGINE
    _RAPID_OCR_TRIED = True
    try:
        import rapidocr_onnxruntime.utils as rapid_utils
        original_inference_session = rapid_utils.InferenceSession
        if not getattr(original_inference_session, "_card_lookup_thread_limited", False):
            thread_count = max(1, min(8, int(os.environ.get("CARD_LOOKUP_OCR_THREADS", "2"))))

            def bounded_inference_session(model_path, *args, **kwargs):
                options = kwargs.get("sess_options")
                if options is not None:
                    options.intra_op_num_threads = thread_count
                    options.inter_op_num_threads = 1
                return original_inference_session(model_path, *args, **kwargs)

            bounded_inference_session._card_lookup_thread_limited = True
            rapid_utils.InferenceSession = bounded_inference_session
        from rapidocr_onnxruntime import RapidOCR
        _RAPID_OCR_ENGINE = RapidOCR()
    except Exception as error:
        if os.environ.get("CARD_LOOKUP_OCR_ENGINE", "auto") == "rapidocr":
            print(f"RapidOCR 不可用，将回退到 Tesseract：{error}", file=sys.stderr, flush=True)
    return _RAPID_OCR_ENGINE


def rapid_ocr_text(image_path: Path, engine) -> str:
    try:
        result, _ = engine(str(image_path))
    except Exception:
        return ""
    if not result:
        return ""
    lines = []
    for box, text, score in result:
        text = str(text or "").strip()
        if not text:
            continue
        points = box.tolist() if hasattr(box, "tolist") else box
        y = sum(float(point[1]) for point in points) / len(points)
        x = sum(float(point[0]) for point in points) / len(points)
        lines.append((y, x, text))
    return "\n".join(text for _, _, text in sorted(lines))


def make_ocr(image_path: Path) -> str:
    rapid = get_rapid_ocr_engine()
    if rapid:
        recognized = rapid_ocr_text(image_path, rapid)
        if recognized:
            return recognized
    if not shutil.which("tesseract"):
        return ""
    if not shutil.which("ffmpeg"):
        return ""

    try:
        dimensions = subprocess.run(
            [
                "ffprobe", "-v", "error", "-select_streams", "v:0",
                "-show_entries", "stream=width,height", "-of", "csv=s=x:p=0",
                str(image_path),
            ],
            capture_output=True,
            check=True,
            text=True,
        ).stdout.strip()
        width, height = (int(value) for value in dimensions.split("x", 1))
        # The card series use two very different text layouts. Landscape cards
        # put the effect over the middle of the art; portrait cards usually put
        # it in a lower text box. Keep both complete regions in the OCR input.
        if width >= height:
            y, region_height = 0.29, 0.56
        else:
            y, region_height = 0.48, 0.48
        crop = subprocess.run(
            [
                "ffmpeg", "-hide_banner", "-loglevel", "error", "-i", str(image_path),
                "-vf", f"crop=iw*0.92:ih*{region_height}:iw*0.04:ih*{y},format=gray,eq=contrast=1.35:brightness=0.01,scale=iw*3:ih*3:flags=lanczos",
                "-frames:v", "1", "-f", "image2pipe", "-vcodec", "png", "pipe:1",
            ],
            capture_output=True,
            check=True,
        ).stdout
        result = subprocess.run(
            ["tesseract", "stdin", "stdout", "-l", "chi_sim+eng", "--psm", "6", "-c", "preserve_interword_spaces=1"],
            input=crop,
            capture_output=True,
            check=True,
        )
    except (OSError, subprocess.CalledProcessError):
        return ""
    return result.stdout.decode("utf-8", errors="replace").strip()


def write_json_atomic(path: Path, value: dict) -> None:
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temporary.replace(path)


def cost_text(cost: dict) -> str:
    cost = cost or {}
    return " ".join(f"{element}{amount}" for element, amount in cost.items())


def print_annotations():
    # Match CardDatabase's precedence when the same ID occurs in two ledgers.
    text = {}
    for name in ("flavor_prints", "flavor_extra", "flavor_m1"):
        text.update(read_json(ROOT / "data" / "cards" / f"{name}.json"))
    notes = read_json(ROOT / "data" / "cards" / "illustration_notes.json")
    for cid, item in notes.items():
        if "empty" in item:
            text[cid] = ""
        elif "flavor" in item:
            text[cid] = item["flavor"]
    return text, notes


def edition_note(info: dict, existing: str = "") -> str:
    return "\n".join(filter(None, (existing, info.get("empty"), info.get("note"))))


def make_card_records(archive_ids: set[str]):
    printed = read_json(ROOT / "data" / "cards" / "prints.json")
    expansion = read_json(ROOT / "data" / "cards" / "expansion.json")
    flavors, notes = print_annotations()

    rows = []
    m8_overrides = load_overrides("m8.json")
    card_fixes_path = SOURCE / "card_ocr_fixes.json"
    card_fixes = read_json(card_fixes_path) if card_fixes_path.is_file() else {}
    ocr_cache_path = SOURCE / "ocr_cache.json"
    if ocr_cache_path.is_file():
        ocr_cache = read_json(ocr_cache_path)
    else:
        previous_cards = OUTPUT / "cards.json"
        ocr_cache = {}
        if previous_cards.is_file():
            ocr_cache = {
                item["id"]: item.get("ocr_text", "")
                for item in read_json(previous_cards)
                if item.get("ocr_text")
            }
    image_sources = ROOT / "assets" / "prints" / "webp"
    jpeg_sources = ROOT / "assets" / "prints"
    for raw in printed + expansion:
        card_id = raw["id"]
        webp_source = image_sources / f"{card_id}.webp"
        jpeg_source = jpeg_sources / f"{card_id}.jpg"
        if webp_source.is_file():
            image_source = webp_source
        elif jpeg_source.is_file():
            image_source = jpeg_source
        else:
            raise FileNotFoundError(f"Missing card image: {card_id}")

        image_target = IMAGE_DIR / f"{card_id}.webp"
        if image_source.suffix.lower() == ".webp":
            shutil.copy2(image_source, image_target)
        else:
            if shutil.which("ffmpeg"):
                subprocess.run(
                    [
                        "ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(image_source),
                        "-frames:v", "1", "-c:v", "libwebp", "-quality", "88", "-compression_level", "6",
                        str(image_target),
                    ],
                    check=True,
                )
            else:
                try:
                    from PIL import Image
                except ImportError as error:
                    raise RuntimeError("ffmpeg or Pillow is required to compress expansion card JPEGs to WebP") from error
                with Image.open(image_source) as image:
                    image.convert("RGB").save(image_target, "WEBP", quality=88, method=6)

        effect = str(raw.get("effect", "") or "").strip()
        needs_ocr = "完整效果见卡面" in effect
        regenerate_ocr = os.environ.get("CARD_LOOKUP_REOCR") == "1"
        effect_keywords = re.sub(r"\s*完整效果见卡面\s*", "", effect).strip() if needs_ocr else ""
        ocr = clean_ocr(make_ocr(image_target) if regenerate_ocr else (ocr_cache.get(card_id) or make_ocr(image_target))) if needs_ocr else ""
        if ocr:
            ocr_cache[card_id] = ocr
        display_ocr = strip_ocr_noise(ocr) if ocr else ""
        # Completed transcriptions have no OCR source to correct.
        for old, new in (card_fixes.get(card_id, []) if needs_ocr else ()):
            if old not in display_ocr:
                raise ValueError(f"Card OCR fix source text not found for {card_id}: {old}")
            display_ocr = display_ocr.replace(old, new)
        parsed = parse_card_sections(display_ocr, known_name=raw.get("name") or "") if needs_ocr and display_ocr else None
        ov = m8_overrides.get(card_id) or {}
        if ov:
            parsed = {
                "keywords": ov.get("keywords", parsed["keywords"] if parsed else []),
                "skills": ov.get("skills", parsed["skills"] if parsed else []),
                "flavor": ov.get("flavor", parsed["flavor"] if parsed else ""),
                "traits": ov.get("traits", raw.get("traits") or []),
            }
        final_traits = ov.get("traits") if ("traits" in ov and ov["traits"] is not None) else (raw.get("traits") or [])
        info = notes.get(card_id, {})
        final_flavor = flavors.get(card_id, ov.get("flavor") or (parsed["flavor"] if parsed else ""))
        if needs_ocr:
            text_status = "review" if ov else "ocr"
        elif raw.get("review"):
            text_status = "review"
        else:
            text_status = "transcribed"

        item = {
            "id": card_id,
            "printed_id": raw.get("printed_id") or card_id,
            "name": raw.get("name") or card_id,
            "series": series_for(card_id, raw.get("source", "")),
            "type": raw.get("type") or "",
            "element": raw.get("element") or "",
            "cost": raw.get("cost") or {},
            "ap": raw.get("ap"),
            "dp": raw.get("dp"),
            "printed_stats": raw.get("printed_stats") or "",
            "side_limit": raw.get("side_limit") or "",
            "traits": final_traits,
            "effect": effect_keywords if needs_ocr else effect,
            "effect_is_partial": needs_ocr,
            "effect_keywords": effect_keywords,
            "parsed_keywords": parsed["keywords"] if parsed else [],
            "parsed_skills": parsed["skills"] if parsed else [],
            "flavor": final_flavor,
            "flavor_is_auto": bool(card_id not in flavors and not ov.get("flavor") and parsed and parsed["flavor"]),
            "note": edition_note(info, raw.get("note") or ""),
            "review": raw.get("review") or "",
            "deck_restriction": raw.get("deck_restriction") or "",
            "extra": raw.get("extra", False),
            "text_status": text_status,
            "ocr_text": display_ocr,
            "image": f"./images/{card_id}.webp",
            "archive_image": f"/archive/{card_id}.webp" if card_id in archive_ids else "",
            "source": raw.get("source", ""),
            "source_sha256": raw.get("pdf_sha256", raw.get("sha256", "")),
        }
        item["search_text"] = normalize_text(
            " ".join(
                [
                    item["id"],
                    item["printed_id"],
                    item["name"],
                    item["series"],
                    item["type"],
                    item["element"],
                    cost_text(item["cost"]),
                    " ".join(item["traits"]),
                    item["effect"],
                    item["flavor"],
                    item["note"],
                    item["review"],
                    item["deck_restriction"],
                    item["printed_stats"],
                    item["ocr_text"],
                ]
            )
        )
        rows.append(item)

    if ocr_cache:
        ocr_cache_path.write_text(json.dumps(ocr_cache, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    ids = [item["id"] for item in rows]
    if len(ids) != len(set(ids)):
        raise ValueError("Duplicate card IDs in lookup data")
    return rows


def detect_element_from_badge(image_path: Path) -> str:
    """Detect card element from the fixed lower-left emblem using HSV sampling.
    Verified accuracy: 260/267 (97.4%) on portrait ground-truth cards, 22/22 (100%)
    on overlapping archive scans.
    """
    try:
        import colorsys
        import numpy as np
        from PIL import Image
        with Image.open(image_path) as im:
            w, h = im.size
            if w > h:
                return ""
            box = (int(w * 0.05), int(h * 0.84), int(w * 0.18), int(h * 0.94))
            arr = np.asarray(im.convert("RGB").crop(box), dtype=np.float32) / 255.0
    except Exception:
        return ""
    r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    sat = np.where(mx > 0, (mx - mn) / (mx + 1e-6), 0.0)
    col = (sat > 0.25) & (mx > 0.20)
    if float(col.mean()) >= 0.08:
        med = np.median(arr[col], axis=0)
        hh, _, _ = colorsys.rgb_to_hsv(float(med[0]), float(med[1]), float(med[2]))
        deg = hh * 360.0
        if 252 <= deg <= 335:
            return "暗"
        if deg >= 335 or deg <= 18:
            return "火"
        if 18 < deg <= 68:
            return "地"
        if 68 < deg <= 165:
            return "风"
        return "水"
    return "光" if float(mx.mean()) > 0.55 else "无"


def clean_wangdao_effect(text: str) -> str:
    """Remove two literal rich-text prefixes emitted by the early viewer."""
    return re.sub(r"(?:&ampampquotline-height: quot=>|line-height: 0px>)", "", text).replace("\ufeff", "").strip()


def make_scan_records():
    rows = read_json(ROOT / "docs" / "cards" / "pdf_archive.json")
    index_terms = read_json(ROOT / "data" / "cards" / "terms.json")
    corrections_path = SOURCE / "scan_ocr_fixes.json"
    corrections = read_json(corrections_path) if corrections_path.is_file() else {}
    cache_path = SOURCE / "scan_ocr_cache.json"
    cached_data = read_json(cache_path) if cache_path.is_file() else {}
    if cached_data.get("schema") == 2 and isinstance(cached_data.get("records"), dict):
        cache = cached_data["records"]
    else:
        # The old cache used terms.json fragments as if they were OCR. Do not
        # carry those values forward as recognized card text.
        cache = {}
    reocr = os.environ.get("CARD_LOOKUP_REOCR_SCANS") == "1"
    scan_root = ROOT / "archive"
    pending = []
    for raw in rows:
        card_id = raw["id"]
        image_path = scan_root / f"{card_id}.webp"
        if not image_path.is_file():
            raise FileNotFoundError(f"Missing PDF archive image: {card_id}")
        if reocr or card_id not in cache:
            pending.append((card_id, image_path))

    if pending:
        rapid = get_rapid_ocr_engine()
        if rapid:
            workers = max(1, min(10, int(os.environ.get("CARD_LOOKUP_OCR_WORKERS", "8"))))
            print(f"重新识别扫描卡面：{len(pending)} 张，RapidOCR，{workers} 个并行任务", file=sys.stderr, flush=True)
            with ThreadPoolExecutor(max_workers=workers) as pool:
                futures = {
                    pool.submit(rapid_ocr_text, image_path, rapid): card_id
                    for card_id, image_path in pending
                }
                completed = 0
                for future in as_completed(futures):
                    cache[futures[future]] = clean_ocr(future.result())
                    completed += 1
                    if completed % 50 == 0 or completed == len(pending):
                        write_json_atomic(cache_path, {"schema": 2, "engine": "RapidOCR", "records": cache})
                        print(f"OCR 进度：{completed}/{len(pending)}", file=sys.stderr, flush=True)
        else:
            workers = max(1, min(10, int(os.environ.get("CARD_LOOKUP_OCR_WORKERS", "8"))))
            print(f"重新识别扫描卡面：{len(pending)} 张，{workers} 个并行任务", file=sys.stderr, flush=True)
            with ThreadPoolExecutor(max_workers=workers) as pool:
                futures = {
                    pool.submit(lambda image: clean_ocr(make_ocr(image)), image_path): card_id
                    for card_id, image_path in pending
                }
                completed = 0
                for future in as_completed(futures):
                    cache[futures[future]] = future.result()
                    completed += 1
                    if completed % 50 == 0 or completed == len(pending):
                        write_json_atomic(cache_path, {"schema": 2, "engine": "Tesseract", "records": cache})
                        print(f"OCR 进度：{completed}/{len(pending)}", file=sys.stderr, flush=True)

    output = []
    scan_overrides = load_overrides("scan_skills.json", "scan_names_traits.json", "manual_verified.json")
    versions = load_overrides("print_versions.json")
    # A checked bottom line does not verify OCR names, stats, types or rule text.
    checked_flavor, notes = print_annotations()
    wangdao_path = SOURCE / "wangdao_cards.json"
    wangdao = read_json(wangdao_path) if wangdao_path.is_file() else {}
    for raw in rows:
        card_id = raw["id"]
        # The old OCR cache and search terms can describe a different scan of this number.
        recovered = notes.get(card_id, {}).get("recovered", False)
        ocr = "" if recovered else str(cache.get(card_id, "") or "")
        terms = "" if recovered else str(index_terms.get(card_id, "") or "")
        card_corrections = [] if recovered else corrections.get(card_id, [])
        for old, new in card_corrections:
            if old not in ocr:
                raise ValueError(f"OCR correction source text not found for {card_id}: {old}")
            ocr = ocr.replace(old, new)
        ocr = strip_ocr_noise(ocr)
        has_card_text = has_card_ocr_text(ocr)
        series = series_for(card_id, raw.get("source", ""))
        image_path = scan_root / f"{card_id}.webp"
        is_landscape = False
        try:
            from PIL import Image
            with Image.open(image_path) as im:
                is_landscape = im.size[0] > im.size[1]
        except Exception:
            pass
        ap, dp = extract_ap_dp(ocr) if (has_card_text and not is_landscape) else (None, None)
        auto_name = extract_auto_name(ocr) if has_card_text else ""
        auto_type = extract_auto_type(terms, ocr, is_landscape=is_landscape, ap=ap, dp=dp) if has_card_text else ""
        auto_element = "" if (is_landscape or not has_card_text) else detect_element_from_badge(image_path)
        parsed = parse_card_sections(ocr, known_name=auto_name) if has_card_text else {"keywords": [], "skills": [], "flavor": "", "traits": []}
        auto_traits = parsed["traits"] if parsed["traits"] else (extract_auto_traits(ocr) if has_card_text else [])
        wd_cost: dict = {}
        wd_rarity = ""
        wd_source = False

        # Identical numbers on different prints do not imply identical cards.
        info = notes.get(card_id, {})
        wd = wangdao.get(card_id.upper()) or wangdao.get(re.sub(r"V\d+$", "", card_id.upper()))
        if info.get("other_print"):
            wd = None
            terms = ""
        if wd:
            wd_source = True
            if wd.get("name"):
                auto_name = wd["name"]
            if wd.get("type"):
                auto_type = wd["type"]
            if wd.get("element"):
                auto_element = wd["element"]
            if isinstance(wd.get("cost"), dict):
                wd_cost = wd["cost"]
            if wd.get("rarity"):
                wd_rarity = wd["rarity"]
            if wd.get("ap") is not None:
                ap = wd["ap"]
            if wd.get("dp") is not None:
                dp = wd["dp"]
            if isinstance(wd.get("traits"), list):
                auto_traits = wd["traits"]
            if isinstance(wd.get("keywords"), list):
                parsed["keywords"] = [clean_wangdao_effect(word) for word in wd["keywords"]]
            if isinstance(wd.get("skills"), list) and wd["skills"]:
                parsed["skills"] = [
                    {**item, "text": clean_wangdao_effect(item["text"])}
                    for item in wd["skills"]
                ]
            if wd.get("flavor") is not None:
                parsed["flavor"] = wd["flavor"]

        # Priority 2: Manual per-card overrides (verified directly against local scans)
        ov = dict(scan_overrides.get(card_id) or {})
        ov.update(versions.get(card_id, {}))
        if ov:
            if "rarity" in ov:
                wd_rarity = ov["rarity"]
            if "auto_name" in ov and ov["auto_name"] is not None:
                auto_name = str(ov["auto_name"]).strip()
            if "type" in ov and ov["type"] is not None:
                auto_type = str(ov["type"]).strip()
            if "element" in ov and ov["element"] is not None:
                auto_element = str(ov["element"]).strip()
            if isinstance(ov.get("cost"), dict):
                wd_cost = ov["cost"]
            if "ap" in ov:
                ap = ov["ap"]
            if "dp" in ov:
                dp = ov["dp"]
            if "traits" in ov and isinstance(ov["traits"], list):
                auto_traits = ov["traits"]
            if "keywords" in ov and isinstance(ov["keywords"], list):
                parsed["keywords"] = ov["keywords"]
            if "skills" in ov and isinstance(ov["skills"], list):
                parsed["skills"] = ov["skills"]
            if "flavor" in ov and ov["flavor"] is not None:
                parsed["flavor"] = str(ov["flavor"]).strip()

        auto_name = info.get("title", auto_name)
        auto_traits = info.get("traits", auto_traits)
        if card_id in checked_flavor:
            parsed["flavor"] = checked_flavor[card_id]
        # A two-part printed stat such as 3/2 must never become a spreadsheet date.
        if any(isinstance(n, (int, float)) and n >= 10000 for n in (ap, dp)):
            raise ValueError(f"Check the printed stats for {card_id}: {ap}, {dp}")
        is_curated = bool(ov.get("skills")) or wd_source or card_id in scan_overrides
        output.append(
            {
                "id": card_id,
                "series": series,
                "source": raw.get("source", ""),
                "rarity": wd_rarity,
                "auto_name": auto_name,
                "type": auto_type,
                "type_is_auto": bool(auto_type) and not is_curated,
                "element": auto_element,
                "element_is_auto": bool(auto_element) and not is_curated,
                "cost": wd_cost,
                "ap": ap,
                "dp": dp,
                "stats_is_auto": ap is not None and dp is not None and not is_curated,
                "printed_stats": ov.get("printed_stats", ""),
                "note": edition_note(info),
                "traits": auto_traits,
                "traits_is_auto": bool(auto_traits) and not is_curated and "traits" not in info,
                "parsed_keywords": parsed["keywords"],
                "parsed_skills": parsed["skills"],
                "flavor": parsed["flavor"],
                "flavor_is_auto": bool(parsed["flavor"]) and not is_curated and card_id not in checked_flavor,
                "section_reviewed": is_curated,
                "index_terms": terms,
                "ocr_text": ocr,
                "ocr_has_card_text": has_card_text or is_curated,
                "ocr_has_manual_fixes": bool(card_corrections),
                "text_status": "review" if is_curated else ("ocr" if has_card_text else "missing"),
                "image": f"/archive/{card_id}.webp",
                "search_text": normalize_text(
                    " ".join(
                        [
                            card_id,
                            series,
                            raw.get("source", ""),
                            auto_name,
                            auto_type,
                            auto_element,
                            wd_rarity,
                            " ".join(auto_traits),
                            " ".join(parsed["keywords"]),
                            " ".join(sk.get("text", "") for sk in parsed["skills"]),
                            parsed["flavor"],
                            terms,
                            ocr,
                        ]
                    )
                ),
            }
        )
    if len(output) != len({item["id"] for item in output}):
        raise ValueError("Duplicate scan IDs in PDF archive index")
    return output


def normalize_feishu_fields(f: dict) -> tuple[str, str, str, list[str], list[dict], str]:
    """Normalize Feishu / legacy checker fields:
    - Map numeric type codes (3=阵型, 4=载具, 5=指示物, 0=战魂 when unit stats/traits exist)
    - Clear element '0' and space-separate glued dual elements (e.g. '风暗' -> '风 暗')
    - Strip bogus numeric rarities ('0', '7')
    - Split traits on | / ｜ / whitespace and drop duplicate trait-only rows from skills
    - Clean internal Feishu batch notes so player-facing notes stay concise
    """
    raw_type = str(f.get("type") or "").strip()
    type_map = {"3": "阵型", "4": "载具", "5": "指示物"}
    if raw_type in type_map:
        card_type = type_map[raw_type]
    elif raw_type == "0":
        card_type = "战魂" if (f.get("ap") is not None or f.get("dp") is not None or f.get("traits")) else ""
    else:
        card_type = raw_type

    raw_el = str(f.get("element") or "").strip()
    if raw_el == "0":
        element = ""
    elif raw_el and " " not in raw_el and len(raw_el) > 1 and all(ch in "火水风地光暗无" for ch in raw_el):
        element = " ".join(raw_el)
    else:
        element = raw_el

    raw_rarity = str(f.get("rarity") or "").strip()
    rarity = "" if raw_rarity in ("0", "7") else raw_rarity

    traits: list[str] = []
    seen_tr: set[str] = set()
    for t in f.get("traits") or []:
        for part in re.split(r"[\s|｜/／·,，、]+", str(t).strip()):
            part = re.sub(r"^\[([^\]]+)\]专用$", r"『\1』专用", part)
            if part and part not in seen_tr:
                seen_tr.add(part)
                traits.append(part)

    tr_norm = re.sub(r"[\s|｜/／·,，、\[\]『』]+", "", "".join(traits))
    skills: list[dict] = []
    for sk in f.get("skills") or []:
        kind = str(sk.get("kind") or "效果").strip()
        txt = str(sk.get("text") or "").strip()
        if not txt:
            continue
        if kind == "效果":
            txt_norm = re.sub(r"[\s|｜/／·,，、\[\]『』]+", "", txt)
            if (tr_norm and txt_norm == tr_norm) or (
                ("|" in txt or "｜" in txt)
                and len(txt) <= 40
                and not re.search(r"[，。；：！？→]", txt)
            ):
                continue
        skills.append({"kind": kind, "text": txt})

    raw_note = str(f.get("note") or "")
    keep_lines = []
    for ln in raw_note.splitlines():
        s = ln.strip()
        if not s:
            continue
        if "本行仅为代表记录" in s or "官方卡表字段拆分" in s or "王道卡表与新增卡图_" in s:
            continue
        keep_lines.append(s)
    cleaned_note = "；".join(keep_lines)
    return card_type, element, rarity, traits, skills, cleaned_note


def build_unified_catalog(cards: list[dict], scans: list[dict]) -> list[dict]:
    """Merge structured cards and scans into one uniform card schema (2,634 cards)."""
    scan_by_id = {item["id"]: item for item in scans}
    unified: list[dict] = []
    seen_ids: set[str] = set()

    for c in cards:
        cid = c["id"]
        seen_ids.add(cid)
        s = scan_by_id.get(cid) or {}
        if c.get("effect_is_partial"):
            keywords = c.get("parsed_keywords") or (
                c.get("effect_keywords", "").split() if c.get("effect_keywords") else []
            )
            skills = c.get("parsed_skills") or []
        else:
            keywords = c.get("parsed_keywords") or []
            skills = [{"kind": "效果", "text": c["effect"]}] if c.get("effect") else []

        status = "verified" if (c.get("text_status") == "transcribed") else "reviewed"
        if c.get("effect_is_partial") and not c.get("parsed_skills"):
            status = "ocr"

        if cid == "M1-34":
            alt_note = "同号 SP 异画另列于 M1-34SP，可按该编号查看异画与卡底小字。"
            prev_note = c.get("note") or ""
            if "M1-34SP" not in prev_note:
                c["note"] = (prev_note + "\n" + alt_note).strip()
        unified.append(
            {
                "id": cid,
                "printed_id": c.get("printed_id") or cid,
                "name": c.get("name") or cid,
                "series": c.get("series") or "",
                "type": c.get("type") or "",
                "element": c.get("element") or "",
                "cost": c.get("cost") or {},
                "ap": c.get("ap"),
                "dp": c.get("dp"),
                "printed_stats": c.get("printed_stats") or "",
                "traits": c.get("traits") or [],
                "keywords": keywords,
                "skills": skills,
                "flavor": c.get("flavor") or "",
                "note": c.get("note") or "",
                "review": c.get("review") or "",
                "deck_restriction": c.get("deck_restriction") or "",
                "side_limit": c.get("side_limit") or "",
                "image": c.get("image") or s.get("image") or "",
                "original_image": c.get("archive_image") or c.get("image") or s.get("image") or "",
                "ocr_text": c.get("ocr_text") or s.get("ocr_text") or "",
                "source": c.get("source") or s.get("source") or "",
                "has_card_text": True,
                "data_status": status,
                "search_text": c.get("search_text") or "",
            }
        )

    for s in scans:
        cid = s["id"]
        if cid in seen_ids:
            continue
        seen_ids.add(cid)
        has_text = bool(s.get("ocr_has_card_text"))
        skills = s.get("parsed_skills") or (
            [{"kind": "效果", "text": s["ocr_text"]}] if (has_text and s.get("ocr_text")) else []
        )
        status = "missing" if not has_text else ("reviewed" if s.get("section_reviewed") else "ocr")
        img_url = s.get("image") or ""
        if img_url.startswith("/archive/") and cid.startswith("C1-"):
            # Bust 30-day browser cache for re-sliced C1 single-card images.
            local_img = ROOT / "archive" / f"{cid}.webp"
            if local_img.is_file():
                img_url = f"{img_url}?v={hashlib.sha256(local_img.read_bytes()).hexdigest()[:8]}"
        unified.append(
            {
                "id": cid,
                "printed_id": cid,
                "name": s.get("auto_name") or cid,
                "series": s.get("series") or "",
                "type": s.get("type") or "",
                "element": s.get("element") or "",
                "cost": s.get("cost") or {},
                "rarity": s.get("rarity") or "",
                "ap": s.get("ap"),
                "dp": s.get("dp"),
                "printed_stats": s.get("printed_stats") or "",
                "traits": s.get("traits") or [],
                "keywords": s.get("parsed_keywords") or [],
                "skills": skills,
                "flavor": s.get("flavor") or "",
                "note": s.get("note") or "",
                "review": "",
                "deck_restriction": "",
                "side_limit": "",
                "image": img_url,
                "original_image": img_url,
                "ocr_text": s.get("ocr_text") or "",
                "source": s.get("source") or "",
                "has_card_text": has_text,
                "data_status": status,
                "search_text": s.get("search_text") or "",
            }
        )

    feishu_path = SOURCE / "feishu_missing_cards.json"
    if feishu_path.is_file():
        feishu_rows = read_json(feishu_path)
        flavors, notes = print_annotations()
        for f in feishu_rows:
            cid = f["id"]
            if cid in seen_ids:
                continue
            seen_ids.add(cid)
            img_url = f.get("image") or ""
            if img_url and not (ROOT / "archive" / f"{cid}.webp").is_file():
                img_url = ""
            f_type, f_element, f_rarity, f_traits, f_skills, f_note = normalize_feishu_fields(f)
            info = notes.get(cid, {})
            f_traits = info.get("traits", f_traits)
            f_note = edition_note(info, f_note)
            title = info.get("title", f.get("name") or cid)
            flavor = flavors.get(cid, f.get("flavor") or "")
            has_text = bool(f.get("effect_raw") or f_skills or f_traits)
            note_parts = [f_note]
            if f.get("image_kind") == "checker_thumb":
                note_parts.append("参考图取自旧查卡器 1.48（106×149 缩略图，待补高清原图）")
            elif not img_url:
                note_parts.append("暂无卡图（文字信息源自飞书收集表）")
            note_text = "；".join(p.strip() for p in note_parts if p and p.strip())
            unified.append(
                {
                    "id": cid,
                    "printed_id": f.get("printed_id") or cid,
                    "name": title,
                    "series": f.get("series") or "",
                    "type": f_type,
                    "element": f_element,
                    "cost": f.get("cost") or {},
                    "rarity": f_rarity,
                    "ap": f.get("ap"),
                    "dp": f.get("dp"),
                    "printed_stats": "",
                    "traits": f_traits,
                    "keywords": f.get("keywords") or [],
                    "skills": f_skills,
                    "flavor": flavor,
                    "note": note_text,
                    "review": "",
                    "deck_restriction": "",
                    "side_limit": "",
                    "image": img_url,
                    "original_image": img_url,
                    "ocr_text": "",
                    "source": f.get("source") or "",
                    "has_card_text": has_text,
                    "data_status": "reviewed" if has_text else "missing",
                    "search_text": normalize_text(
                        " ".join(
                            [
                                cid,
                                f.get("printed_id") or "",
                                title,
                                f.get("series") or "",
                                f.get("series_name") or "",
                                f_type,
                                f_element,
                                f_rarity,
                                " ".join(f_traits),
                                " ".join(f.get("keywords") or []),
                                " ".join(sk.get("text", "") for sk in f_skills),
                                f.get("effect_raw") or "",
                                flavor,
                            ]
                        )
                    ),
                }
            )

    alt_arts_path = SOURCE / "overrides" / "alt_arts.json"
    if alt_arts_path.is_file():
        alt_rows = read_json(alt_arts_path)
        by_id = {row["id"]: row for row in unified}
        for alt in alt_rows:
            cid = str(alt.get("id") or "").strip()
            if not cid or cid in seen_ids:
                continue
            seen_ids.add(cid)
            printed_id = str(alt.get("printed_id") or cid).strip()
            img_url = str(alt.get("image") or "")
            if img_url.startswith("/archive/") and not (ROOT / "archive" / f"{cid}.webp").is_file():
                tracked_alt = SOURCE / "overrides" / "alt_arts" / f"{cid}.webp"
                if tracked_alt.is_file():
                    (ROOT / "archive").mkdir(parents=True, exist_ok=True)
                    shutil.copy2(tracked_alt, ROOT / "archive" / f"{cid}.webp")
            if printed_id in by_id and printed_id != cid:
                ref_note = f"同号异画另列于 {cid}，可按该编号查看。"
                prev_note = str(by_id[printed_id].get("note") or "")
                if cid not in prev_note:
                    by_id[printed_id]["note"] = (prev_note + "\n" + ref_note).strip()
            alt_skills = alt.get("skills") or []
            alt_keywords = alt.get("keywords") or []
            alt_traits = alt.get("traits") or []
            alt_flavor = alt.get("flavor") or ""
            alt_entry = {
                "id": cid,
                "printed_id": printed_id,
                "name": alt.get("name") or cid,
                "series": alt.get("series") or series_for(cid),
                "type": alt.get("type") or "",
                "element": alt.get("element") or "",
                "cost": alt.get("cost") or {},
                "rarity": alt.get("rarity") or "",
                "ap": alt.get("ap"),
                "dp": alt.get("dp"),
                "printed_stats": alt.get("printed_stats") or "",
                "traits": alt_traits,
                "keywords": alt_keywords,
                "skills": alt_skills,
                "flavor": alt_flavor,
                "note": alt.get("note") or "",
                "review": alt.get("review") or "",
                "deck_restriction": alt.get("deck_restriction") or "",
                "side_limit": alt.get("side_limit") or "",
                "image": img_url,
                "original_image": img_url,
                "ocr_text": alt.get("ocr_text") or "",
                "source": alt.get("source") or "",
                "has_card_text": bool(alt.get("has_card_text", True)),
                "data_status": alt.get("data_status") or "reviewed",
                "search_text": normalize_text(
                    " ".join(
                        [
                            cid,
                            printed_id,
                            alt.get("name") or "",
                            alt.get("series") or "",
                            alt.get("type") or "",
                            alt.get("element") or "",
                            alt.get("rarity") or "",
                            " ".join(alt_traits),
                            " ".join(alt_keywords),
                            " ".join(sk.get("text", "") for sk in alt_skills),
                            alt_flavor,
                            alt.get("note") or "",
                        ]
                    )
                ),
            }
            unified.append(alt_entry)
            by_id[cid] = alt_entry
    return unified


def main():
    if OUTPUT.exists():
        shutil.rmtree(OUTPUT)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    IMAGE_DIR.mkdir(parents=True, exist_ok=True)
    for filename in ("index.html", "app.css", "app.js", "logo.svg", "favicon.svg"):
        shutil.copy2(SOURCE / filename, OUTPUT / filename)

    archive_ids = {row["id"] for row in read_json(ROOT / "docs" / "cards" / "pdf_archive.json")}
    set_trait_whitelist(read_json(ROOT / "data" / "cards" / "prints.json") + read_json(ROOT / "data" / "cards" / "expansion.json"))
    cards = make_card_records(archive_ids)
    set_trait_whitelist(cards)
    scans = make_scan_records()
    catalog = build_unified_catalog(cards, scans)
    thumbs_dir = ROOT / "thumbs"
    revisions = read_json(ROOT / "data" / "cards" / "recovered_images.json")
    slim_catalog = []
    for row in catalog:
        item = dict(row)
        item.pop("search_text", None)
        if item.get("original_image") == item.get("image"):
            item.pop("original_image", None)
        cid = item["id"]
        if (thumbs_dir / f"{cid}.webp").is_file():
            item["thumb"] = f"/thumbs/{cid}.webp"
        if cid in revisions:
            for key in ("image", "original_image", "thumb"):
                if item.get(key, "").startswith(("/archive/", "/thumbs/")):
                    item[key] += "?v=" + revisions[cid]
        # Drop empty strings/dicts/lists only where safe for UI defaults
        for k in ("printed_stats", "note", "review", "deck_restriction", "side_limit", "ocr_text", "flavor"):
            if item.get(k) == "":
                item.pop(k, None)
        slim_catalog.append(item)
    structured_ids = {item["id"] for item in cards}
    unified_count = len(slim_catalog)
    series_count = len({item["series"] for item in slim_catalog})
    catalog_bytes = json.dumps(slim_catalog, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    (OUTPUT / "catalog.json").write_bytes(catalog_bytes)
    (OUTPUT / "cards.json").write_text(json.dumps(cards, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    (OUTPUT / "scans.json").write_text(json.dumps(scans, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    # Stamp app.js / app.css / catalog.json URLs with content hash to bust mobile browser caches.
    ver = hashlib.sha256(catalog_bytes).hexdigest()[:10]
    app_js = (OUTPUT / "app.js").read_text(encoding="utf-8")
    app_js = app_js.replace('fetch("./catalog.json")', f'fetch("./catalog.json?v={ver}")')
    (OUTPUT / "app.js").write_text(app_js, encoding="utf-8")
    index_html = (OUTPUT / "index.html").read_text(encoding="utf-8")
    index_html = index_html.replace('href="./app.css"', f'href="./app.css?v={ver}"').replace('src="./app.js"', f'src="./app.js?v={ver}"')
    (OUTPUT / "index.html").write_text(index_html, encoding="utf-8")
    # Generate SEO metadata, prerendered series pages, sitemap.xml, robots.txt and IndexNow key.
    from build_lookup_seo import generate_seo_assets
    seo_stats = generate_seo_assets(slim_catalog, SOURCE, OUTPUT)
    # Pre-compress static text assets for Nginx gzip_static (zero runtime CPU).
    import gzip
    for name in ("catalog.json", "app.js", "app.css", "index.html"):
        raw_path = OUTPUT / name
        (OUTPUT / f"{name}.gz").write_bytes(gzip.compress(raw_path.read_bytes(), compresslevel=9))
    image_bytes = sum(path.stat().st_size for path in IMAGE_DIR.glob("*.webp"))
    manifest = {
        "unified_records": unified_count,
        "series_count": series_count,
        "card_records": len(cards),
        "scan_records": len(scans),
        "card_images": len(list(IMAGE_DIR.glob("*.webp"))),
        "card_image_bytes": image_bytes,
        "ocr_card_records": sum(bool(item["ocr_text"]) for item in cards),
        "partial_effect_cards": sum(bool(item["effect_is_partial"]) for item in cards),
        "missing_ocr_card_records": sum(item["text_status"] == "ocr" and not item["ocr_text"] for item in cards),
        "ocr_scan_records": sum(item["ocr_has_card_text"] for item in scans),
        "missing_ocr_scan_records": sum(not item["ocr_has_card_text"] for item in scans),
        "raw_scan_ocr_records": sum(bool(item["ocr_text"]) for item in scans),
        "scan_index_term_records": sum(bool(item["index_terms"]) for item in scans),
        "scan_ocr_manual_fix_records": sum(item["ocr_has_manual_fixes"] for item in scans),
        **seo_stats,
    }
    (OUTPUT / "build_manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    files = sorted(path for path in OUTPUT.rglob("*") if path.is_file() and path.name != "site.sha256")
    lines = []
    for path in files:
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        lines.append(f"{digest}  {path.relative_to(OUTPUT).as_posix()}")
    (OUTPUT / "site.sha256").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(json.dumps(manifest, ensure_ascii=False))


if __name__ == "__main__":
    main()
