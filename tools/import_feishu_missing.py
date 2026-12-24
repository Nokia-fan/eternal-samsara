#!/usr/bin/env python3
"""Import missing series/cards from the exported Feishu .base snapshot and
extract matching fallback card images from the local checker xlsx archive.

Never overwrites existing high-resolution PDF/V3.3 WebP images in archive/.
"""

from __future__ import annotations

import base64
import gzip
import io
import json
import re
import sys
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
FEISHU_BASE = ROOT / "docs" / "cards" / "sources" / "feishu" / "永恒之轮卡面收集.base"
CHECKER_XLSX = ROOT / "docs" / "cards" / "sources" / "永恒之轮查卡器_按系列分表 2.xlsx"
ARCHIVE_DIR = ROOT / "archive"
OUT_JSON = ROOT / "docs" / "cards" / "lookup" / "feishu_missing_cards.json"
OUT_MANIFEST = ROOT / "docs" / "cards" / "lookup" / "feishu_missing_images.json"

META_TABLES = {
    "00 收集总览",
    "待确认归属",
    "01 待你核验",
    "02 原始素材与识别线索",
    "03 逐卡区域与交叉核验",
    "04 卡牌工艺总览",
}

NS_MAIN = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
NS_REL = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
NS_XDR = "http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing"
NS_A = "http://schemas.openxmlformats.org/drawingml/2006/main"


def norm_card_id(raw: str) -> str:
    s = str(raw or "").strip().upper()
    s = s.replace("—", "-").replace("–", "-").replace(" ", "")
    m = re.match(r"^([A-Z0-9]+)-0*(\d+)([A-Z0-9]*)$", s)
    if m:
        prefix, num, suffix = m.group(1), int(m.group(2)), m.group(3)
        return f"{prefix}-{num:02d}{suffix}"
    return s


def cell_text(cell, field: dict | None = None) -> str:
    if not cell or not isinstance(cell, dict):
        return ""
    val = cell.get("value")
    if val is None:
        return ""
    if isinstance(val, list):
        return "".join(x.get("text", "") if isinstance(x, dict) else str(x) for x in val).strip()
    if isinstance(val, str) and field and field.get("type") == 3:
        for opt in (field.get("property") or {}).get("options") or []:
            if opt.get("id") == val:
                return str(opt.get("name") or val).strip()
    return str(val).strip()


def parse_cost(text: str) -> dict[str, int]:
    cost: dict[str, int] = {}
    if not text:
        return cost
    for m in re.finditer(r"(\d+)\s*(火|水|风|地|光|暗|无)", text):
        el, n = m.group(2), int(m.group(1))
        cost[el] = cost.get(el, 0) + n
    if not cost:
        for m in re.finditer(r"(火|水|风|地|光|暗|无)\s*(\d+)", text):
            el, n = m.group(1), int(m.group(2))
            cost[el] = cost.get(el, 0) + n
    return cost


def parse_int_or_none(text: str) -> int | None:
    text = str(text or "").strip()
    m = re.match(r"^(-?\d+)$", text)
    return int(m.group(1)) if m else None


def parse_traits(text: str) -> list[str]:
    if not text:
        return []
    parts = re.split(r"[\s|｜/／·,，、]+", text.strip())
    out: list[str] = []
    for p in parts:
        p = re.sub(r"^\[([^\]]+)\]专用$", r"『\1』专用", p)
        if p and p not in out:
            out.append(p)
    return out


def parse_effect(text: str) -> tuple[list[str], list[dict[str, str]], str]:
    """Split Feishu effect text into keywords, skills, and optional flavor."""
    if not text:
        return [], [], ""
    lines = [ln.strip() for ln in text.splitlines() if ln.strip()]
    keywords: list[str] = []
    skills: list[dict[str, str]] = []
    kw_pat = re.compile(
        r"^(?:场上唯一|[『「【][^』」】]+[』」】]\s*唯一|瞬间|闪现|突袭|防守|先攻|飞翔|进击|持续|灵魂武装|额外构筑|魔法抗性\s*[（(]?\d*[）)]?|再生\s*[（(]?\d*[）)]?|限定|[\s·\d①②③④⑤火水风地光暗无]*变幻\s*[『「【][^』」】]+[』」】]|载具\s*[（(]\s*\d+\s*[）)])+$"
    )
    skill_pat = re.compile(r"^[（(\[【]?\s*(触发|起动\s*\d*|自动|规则|灵石)\s*[）)\]】]?[：:·\s—\-→]*(.*)$")
    for ln in lines:
        sm = skill_pat.match(ln)
        if sm:
            kind, body = sm.group(1).strip(), sm.group(2).strip()
            skills.append({"kind": kind, "text": body or ln})
        elif kw_pat.match(ln.replace(" ", "")):
            for tok in re.findall(
                r"场上唯一|[『「【][^』」】]+[』」】]\s*唯一|瞬间|闪现|突袭|防守|先攻|飞翔|进击|持续|灵魂武装|额外构筑|魔法抗性\s*[（(]?\d*[）)]?|再生\s*[（(]?\d*[）)]?|限定|变幻\s*[『「【][^』」】]+[』」】]|载具\s*[（(]\s*\d+\s*[）)]",
                ln,
            ):
                if tok not in keywords:
                    keywords.append(tok)
        elif not skills and len(ln) <= 18 and not re.search(r"[，。；：！？]", ln) and re.search(
            r"(瞬间|闪现|突袭|防守|先攻|飞翔|进击|持续|唯一|变幻|载具|限定|再生|抗性)", ln
        ):
            keywords.append(ln)
        else:
            skills.append({"kind": "效果", "text": ln})
    return keywords, skills, ""


def extract_checker_images(needed_ids: set[str]) -> tuple[dict[str, dict], dict[str, dict]]:
    """Extract fallback images & metadata from the local checker xlsx.

    Returns:
      - images_by_id: {norm_id: {"image_file": ..., "width": ..., "height": ..., "sheet": ...}}
      - meta_by_id:   {norm_id: {"name": ..., "type": ..., "element": ..., "rarity": ..., "cost": ..., "ap": ..., "dp": ..., "traits": ..., "effect": ..., "flavor": ..., "series": ...}}
    """
    images_by_id: dict[str, dict] = {}
    meta_by_id: dict[str, dict] = {}
    skip_sheets = {"系列统计", "卡牌总表", "提取明细", "未关联素材"}
    saved_count = 0

    with zipfile.ZipFile(CHECKER_XLSX) as z:
        wb = ET.fromstring(z.read("xl/workbook.xml"))
        wb_rels = ET.fromstring(z.read("xl/_rels/workbook.xml.rels"))
        rmap = {el.attrib["Id"]: el.attrib["Target"].lstrip("/") for el in wb_rels}
        names = set(z.namelist())

        for sh_el in wb.findall(f".//{{{NS_MAIN}}}sheet"):
            sname = sh_el.attrib.get("name", "")
            if sname in skip_sheets:
                continue
            rid = sh_el.attrib.get(f"{{{NS_REL}}}id", "")
            target = rmap.get(rid, "")
            if not target.startswith("xl/"):
                target = "xl/" + target.lstrip("/")
            if target not in names:
                continue

            # Parse sheet rows
            sh_root = ET.fromstring(z.read(target))
            rows_data: dict[int, dict[str, str]] = {}
            header: dict[str, str] = {}
            for row_el in sh_root.findall(f".//{{{NS_MAIN}}}sheetData/{{{NS_MAIN}}}row"):
                rnum = int(row_el.attrib["r"])
                vals: dict[str, str] = {}
                for c_el in row_el.findall(f"{{{NS_MAIN}}}c"):
                    ref = c_el.attrib.get("r", "")
                    col = re.match(r"([A-Z]+)", ref).group(1)
                    is_el = c_el.find(f"{{{NS_MAIN}}}is")
                    v_el = c_el.find(f"{{{NS_MAIN}}}v")
                    if is_el is not None:
                        val = "".join(t.text or "" for t in is_el.iter(f"{{{NS_MAIN}}}t"))
                    elif v_el is not None and v_el.text is not None:
                        val = v_el.text
                    else:
                        val = ""
                    vals[col] = val.strip()
                if rnum == 1:
                    header = {v: k for k, v in vals.items() if v}
                else:
                    rows_data[rnum] = vals

            col_code = header.get("卡号", "C")
            col_name = header.get("卡名", "D")
            col_series = header.get("系列代码", "A")
            col_type = header.get("种类", "F")
            col_el = header.get("属性", "G")
            col_rar = header.get("罕贵度", "H")
            col_cost = header.get("费用", "I")
            col_ap = header.get("攻击力", "J")
            col_dp = header.get("防守力", "K")
            col_traits = header.get("特征", "L")
            col_eff = header.get("效果") or header.get("效果原文") or ""
            col_flav = header.get("风味文字") or header.get("注释") or ""

            # Record metadata for any row
            row_to_id: dict[int, str] = {}
            for rnum, vals in rows_data.items():
                raw_code = vals.get(col_code, "")
                if not raw_code:
                    continue
                cid = norm_card_id(raw_code)
                row_to_id[rnum] = cid
                if cid not in meta_by_id:
                    meta_by_id[cid] = {
                        "series": vals.get(col_series, sname).strip().upper(),
                        "name": vals.get(col_name, "").strip(),
                        "type": vals.get(col_type, "").strip(),
                        "element": vals.get(col_el, "").strip(),
                        "rarity": vals.get(col_rar, "").strip(),
                        "cost": parse_cost(vals.get(col_cost, "")),
                        "ap": parse_int_or_none(vals.get(col_ap, "")),
                        "dp": parse_int_or_none(vals.get(col_dp, "")),
                        "traits": parse_traits(vals.get(col_traits, "")),
                        "effect": vals.get(col_eff, "").strip() if col_eff else "",
                        "flavor": vals.get(col_flav, "").strip() if col_flav else "",
                    }

            # Map drawing anchors -> media files
            srel_path = f"xl/worksheets/_rels/{target.split('/')[-1]}.rels"
            if srel_path not in names:
                continue
            srels = ET.fromstring(z.read(srel_path))
            drawing_target = None
            for rel in srels:
                if "drawing" in rel.attrib.get("Type", ""):
                    drawing_target = rel.attrib["Target"].lstrip("/")
                    if not drawing_target.startswith("xl/"):
                        drawing_target = "xl/" + drawing_target.lstrip("/")
                    break
            if not drawing_target or drawing_target not in names:
                continue
            drel_path = f"xl/drawings/_rels/{drawing_target.split('/')[-1]}.rels"
            if drel_path not in names:
                continue
            drels = {el.attrib["Id"]: el.attrib["Target"].lstrip("/") for el in ET.fromstring(z.read(drel_path))}
            d_root = ET.fromstring(z.read(drawing_target))

            for anchor in d_root:
                tag = anchor.tag.split("}")[-1]
                if tag not in ("oneCellAnchor", "twoCellAnchor"):
                    continue
                frm = anchor.find(f"{{{NS_XDR}}}from")
                if frm is None:
                    continue
                r_el = frm.find(f"{{{NS_XDR}}}row")
                if r_el is None:
                    continue
                rnum = int(r_el.text) + 1  # 0-based anchor -> 1-based Excel row
                cid = row_to_id.get(rnum)
                if not cid or cid not in needed_ids:
                    continue
                blip = anchor.find(f".//{{{NS_A}}}blip")
                if blip is None:
                    continue
                embed_id = blip.attrib.get(f"{{{NS_REL}}}embed")
                if not embed_id or embed_id not in drels:
                    continue
                media_path = drels[embed_id]
                if not media_path.startswith("xl/"):
                    media_path = "xl/" + media_path.lstrip("/")
                if media_path not in names:
                    continue

                out_webp = ARCHIVE_DIR / f"{cid}.webp"
                if out_webp.is_file():
                    continue
                raw_bytes = z.read(media_path)
                try:
                    with Image.open(io.BytesIO(raw_bytes)) as im:
                        rgb = im.convert("RGB")
                        w, h = rgb.size
                        rgb.save(out_webp, format="WEBP", quality=88, method=6)
                except Exception as exc:
                    print(f"WARN failed converting {cid} from {media_path}: {exc}", file=sys.stderr)
                    continue
                images_by_id[cid] = {
                    "image": f"/archive/{cid}.webp",
                    "width": w,
                    "height": h,
                    "source": f"checker_xlsx:{sname}/{media_path}",
                }
                saved_count += 1

    print(f"Checker xlsx: extracted {saved_count} new fallback WebP images, parsed {len(meta_by_id)} metadata rows.")
    return images_by_id, meta_by_id


def main() -> None:
    # Load existing IDs so we NEVER duplicate or overwrite high-res PDF/V3.3 cards
    prints = json.loads((ROOT / "data" / "cards" / "prints.json").read_text(encoding="utf-8"))
    exp = json.loads((ROOT / "data" / "cards" / "expansion.json").read_text(encoding="utf-8"))
    pdf_arch = json.loads((ROOT / "docs" / "cards" / "pdf_archive.json").read_text(encoding="utf-8"))
    existing_ids = {norm_card_id(c["id"]) for c in prints}
    existing_ids |= {norm_card_id(c["id"]) for c in exp}
    existing_ids |= {norm_card_id(c["id"]) for c in pdf_arch}
    existing_raw_ids = {c["id"].upper() for c in prints} | {c["id"].upper() for c in exp} | {c["id"].upper() for c in pdf_arch}
    print(f"Existing structured+archive IDs: {len(existing_ids)} (raw: {len(existing_raw_ids)})")

    # Parse Feishu .base snapshot
    base_json = json.loads(FEISHU_BASE.read_text(encoding="utf-8"))
    snap = json.loads(gzip.decompress(base64.b64decode(base_json["gzipSnapshot"])))
    tmap = snap[0]["schema"]["tableMap"]

    # Collect missing cards from all 65 series tables
    missing_cards: dict[str, dict] = {}
    for item in snap:
        tbl = item["schema"]["data"]["table"]
        tid = tbl["meta"]["id"]
        tname = tmap[tid]["name"]
        if tname in META_TABLES:
            continue
        fmap = tbl["fieldMap"]
        by_name = {f["name"]: (fid, f) for fid, f in fmap.items()}
        rmap = item["schema"]["data"]["recordMap"]
        table_series = tname.split()[0].upper()

        def get(rec, fname):
            pair = by_name.get(fname)
            if not pair:
                return ""
            return cell_text(rec.get(pair[0]), pair[1])

        for rec in rmap.values():
            raw_code = get(rec, "卡号")
            if not raw_code:
                continue
            cid = norm_card_id(raw_code)
            if cid in existing_ids or cid in existing_raw_ids:
                continue
            # Also skip if it's clearly an alternate key matching an existing ID like M1-1
            if raw_code.strip().upper() in existing_raw_ids:
                continue
            name = get(rec, "卡名")
            if not name:
                continue
            series = (get(rec, "系列代码") or table_series).strip().upper()
            eff_raw = get(rec, "效果原文")
            keywords, skills, flavor = parse_effect(eff_raw)
            traits = parse_traits(get(rec, "特征"))
            # Heuristic: some SA/old rows place traits on the last line of effect text
            if not traits and skills and len(skills[-1]["text"]) <= 12 and not re.search(r"[，。；：！？]", skills[-1]["text"]):
                last_txt = skills[-1]["text"]
                if not re.search(r"(抽|破坏|选择|攻击|防守|战魂|魔法|回合|场)", last_txt):
                    traits = parse_traits(last_txt)
                    skills = skills[:-1]

            card = {
                "id": cid,
                "printed_id": raw_code.strip(),
                "name": name,
                "series": series,
                "series_name": get(rec, "系列名称"),
                "type": get(rec, "种类"),
                "element": get(rec, "属性"),
                "cost": parse_cost(get(rec, "费用")),
                "cost_text": get(rec, "费用"),
                "rarity": get(rec, "罕贵度"),
                "ap": parse_int_or_none(get(rec, "攻击力")),
                "dp": parse_int_or_none(get(rec, "防守力")),
                "traits": traits,
                "keywords": keywords,
                "skills": skills,
                "effect_raw": eff_raw,
                "flavor": flavor,
                "note": get(rec, "备注"),
                "source_urls": get(rec, "来源网址"),
                "source": f"飞书收集表/{tname}",
                "image": "",
                "image_kind": "missing",
            }
            if cid not in missing_cards:
                missing_cards[cid] = card

    print(f"Found {len(missing_cards)} unique missing cards in Feishu .base snapshot.")

    # Extract matching fallback images and fill missing fields from checker xlsx
    needed_ids = set(missing_cards.keys())
    checker_imgs, checker_meta = extract_checker_images(needed_ids)

    # Also check if checker xlsx has any card not yet in Feishu or existing
    added_from_checker = 0
    for cid, meta in checker_meta.items():
        if cid in existing_ids or cid in existing_raw_ids or cid in missing_cards:
            continue
        if not meta.get("name"):
            continue
        # Only take valid series-code IDs
        if not re.match(r"^[A-Z0-9]+-\d+", cid):
            continue
        eff_raw = meta.get("effect", "")
        keywords, skills, _ = parse_effect(eff_raw)
        missing_cards[cid] = {
            "id": cid,
            "printed_id": cid,
            "name": meta["name"],
            "series": meta["series"],
            "series_name": "",
            "type": meta["type"],
            "element": meta["element"],
            "cost": meta["cost"],
            "cost_text": "",
            "rarity": meta["rarity"],
            "ap": meta["ap"],
            "dp": meta["dp"],
            "traits": meta["traits"],
            "keywords": keywords,
            "skills": skills,
            "effect_raw": eff_raw,
            "flavor": meta["flavor"],
            "note": "",
            "source_urls": "",
            "source": "旧查卡器1.48",
            "image": "",
            "image_kind": "missing",
        }
        needed_ids.add(cid)
        added_from_checker += 1

    if added_from_checker:
        print(f"Added {added_from_checker} extra cards from checker xlsx; extracting their images...")
        extra_imgs, _ = extract_checker_images(needed_ids)
        checker_imgs.update(extra_imgs)

    # Merge checker metadata gaps + image links into missing_cards
    with_img = 0
    for cid, card in missing_cards.items():
        cm = checker_meta.get(cid)
        if cm:
            if not card["type"] and cm["type"]:
                card["type"] = cm["type"]
            if not card["element"] and cm["element"]:
                card["element"] = cm["element"]
            if not card["cost"] and cm["cost"]:
                card["cost"] = cm["cost"]
            if not card["rarity"] and cm["rarity"]:
                card["rarity"] = cm["rarity"]
            if card["ap"] is None and cm["ap"] is not None:
                card["ap"] = cm["ap"]
            if card["dp"] is None and cm["dp"] is not None:
                card["dp"] = cm["dp"]
            if not card["traits"] and cm["traits"]:
                card["traits"] = cm["traits"]
            if not card["flavor"] and cm["flavor"]:
                card["flavor"] = cm["flavor"]
        img_info = checker_imgs.get(cid)
        local_webp = ARCHIVE_DIR / f"{cid}.webp"
        if img_info:
            card["image"] = img_info["image"]
            card["image_kind"] = "checker_thumb"
            with_img += 1
        elif local_webp.is_file():
            card["image"] = f"/archive/{cid}.webp"
            card["image_kind"] = "archive"
            with_img += 1

    # Write sorted outputs
    ordered = [missing_cards[k] for k in sorted(missing_cards.keys())]
    OUT_JSON.write_text(json.dumps(ordered, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    OUT_MANIFEST.write_text(json.dumps(checker_imgs, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    from collections import Counter
    sc = Counter(c["series"] for c in ordered)
    print(f"Wrote {len(ordered)} missing cards ({with_img} with fallback images) across {len(sc)} series:")
    for s, n in sorted(sc.items()):
        n_img = sum(1 for c in ordered if c["series"] == s and c["image"])
        print(f"  {s:8s}: {n:3d} cards ({n_img:3d} with image)")


if __name__ == "__main__":
    main()
