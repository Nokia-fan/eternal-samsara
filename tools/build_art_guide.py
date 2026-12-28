#!/usr/bin/env python3
"""Assemble the offline art book. Written captions and asset checks live in the project."""
from __future__ import annotations

import argparse
import hashlib
from html import escape
import json
from pathlib import Path
import struct
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "deliverables/画册"
TEMPLATE = ROOT / "docs/design/art_guide.html"
TITLES = {"stories/nightstar": "永夜星辉—罗尼亚", "stories/edict": "执刃—罗尼亚", "stories/origin": "执刃—阿尔法（原种）", "stories/clone": "执刃—阿尔法", "stories/oga": "执刃—奥迦",
          "stories/liyin": "离音", "stories/huanluo": "幻罗", "stories/four": "四象迎春", "realms/rebel": "岩柱间的长炮", "realms/mecha": "云上的鲲鹏",
          "realms/genki": "菌伞小径", "chapters/sanctuary": "云中回廊",
          "chapters/sortie": "破云出击", "chapters/mirror": "镜里与镜外"}
THEMES = {"samsara": "映界星穹", "rebel": "鬼莲小队", "sanctuary": "希望圣域",
          "mecha": "星武装机", "genki": "元气幻兽", "phantom": "幻典战灵"}
CATEGORIES = {"stories": "叙事插画", "heroes": "大厅主画", "chapters": "章节",
              "realms": "场景", "crests": "徽记", "packs": "系列封绘", "boxes": "陈列盒"}
PRODUCTS = {"m9": "product3", "m10": "product1", "m11": "product2", "m12": "product7",
            "ann": "m1anniv", "m1": "m1old", "m2": "m2_forum", "s7": "s7article",
            "first": "anniv1064", "goddess": "goddess", "sd": "ninth"}
MORE_SOURCES = {
    "stories/zhou": ["u17_2011"], "stories/emperor": ["u17_2011", "article458753"],
    "heroes/samsara": ["comic_forum", "u17_2011", "article458753", "u17_first",
                       "u17_yi2011", "u17_yi2012", "chuapp_yi", "zymk_1"],
    "heroes/sanctuary": ["zymk_1", "zymk_2", "dmzj_cover"],
    "stories/rivals": ["u17_first", "u17_2011", "u17_yi2012", "zymk_2", "dmzj_cover", "zymk_cover2"],
    "stories/village": ["zymk_1"],
    "stories/rescue": ["zymk_3"],
    "stories/awake": ["zymk_2"],
    "stories/rin": ["zymk_4"],
    "stories/trio": ["zymk_3"],
    "stories/swordmaster": ["zymk_3", "zymk_4"],
    "heroes/rebel": ["u17_2011"], "stories/four": ["anniv1064"],
    "packs/m1": ["article491526", "cards3384"], "packs/m2": ["article655360"],
    "packs/g1": ["novel5667"], "packs/s8": ["article688128"],
    "boxes/sd": ["goddess"], "boxes/goddess": ["ninth"],
    **{f"packs/s{i}": ["ninth", "goddess"] for i in (4, 5, 6)},
}
SERIAL = {"stories/valley": (1, 2), "stories/bamboo": (3, 4, 6, 7, 9), "stories/warform": (11, 12, 13)}


def image_path(key, lite=False):
    return f"../../assets/illustrations/{key}.webp" if lite else f"../../docs/design/art_sources/{key}.png"


def saga_index(book, lite=False):
    """Link each full composition to its spread, with navigation limited to this arc."""
    cells = []
    for number, p in enumerate(book, 1):
        if p["section"] != "萨卡篇":
            continue
        art, title = escape(p["art"]), escape(p["title"])
        volume = escape(p["source"].split("·")[-1].strip())
        cells.append(
            f'<a class="spread" href="index.html#saka/{art}">'
            f'<img src="{image_path(art, lite)}" alt="">'
            f'<span><i>{number:02d}</i><b>{title}</b><small>{volume}</small></span></a>')
    template = (TEMPLATE.parent / "saka_index.html").read_text(encoding="utf-8")
    if len(cells) != 6 or template.count("@@SPREADS@@") != 1:
        raise ValueError("Expected six illustrated spreads for 萨卡篇")
    return template.replace("@@SPREADS@@", "\n".join(cells))


def identity_index(guide, cards, sources, lite=False):
    """Keep the scans, their notes and the public records on the same spread."""
    sheets = data("docs/design/identity_sheets.json")
    nav, articles = [], []
    for key, row in sheets.items():
        name, title, line = (escape(row[k]) for k in ("name", "title", "line"))
        art, other = row["art"], row["other"]
        if other not in guide or len(row["prints"]) != 3 or not key.isalnum():
            raise ValueError("Invalid comparison sheet: " + key)
        for artwork in (art, other):
            guide[artwork]["sheet"] = key
        nav.append(f'<a href="#{key}">{name}</a>')
        pictures, entries, evidence = [], [], []
        for cid, heading, note in row["prints"]:
            if cid not in guide[art]["related"]:
                raise ValueError(f"{art} is missing the print {cid}")
            scan = f"../../archive/{cid}.webp"
            caption = escape(cards[cid]["title"])
            pictures.append(f'<a href="{scan}" target="_blank" rel="noopener">'
                            f'<img src="{scan}" alt="{caption}">{cid}</a>')
            entries.append(f'<div class="entry"><h2><small>{cid}</small>{escape(heading)}</h2>'
                           f'<p>{escape(note)}</p></div>')
        for sid, label in row["evidence"]:
            url = escape(sources[sid]["archive"])
            evidence.append(f'<a href="{url}" rel="noopener noreferrer" target="_blank">{escape(label)} ↗</a>')
        raw = image_path(art, lite)
        articles.append(f"""<article id="view-{key}">
<div class="text"><h1><span>{name}</span><i>　</i>{title}</h1><p>{line}</p></div>
<section aria-label="新绘与原卡"><a class="painting" href="{raw}" target="_blank" rel="noopener">
<img src="{raw}" alt="{escape(guide[art]['title'])}"></a>
<div class="prints">{''.join(pictures)}</div></section>
<div class="notes">{''.join(entries)}</div>
<footer><div class="links"><a class="story" href="index.html#{art}">读故事与实卡 ›</a>
<a href="index.html#{other}">{escape(row['other_label'])} ›</a></div>
<div class="links source">{''.join(evidence)}</div></footer></article>""")
    template = (TEMPLATE.parent / "identity_sheets.html").read_text(encoding="utf-8")
    return template.replace("@@NAV@@", "".join(nav)).replace("@@ARTICLES@@", "\n".join(articles))


def package_index(products):
    """A visual index in series order. The 60 entries must be covered exactly once."""
    groups = [
        ("main", "M 主线", "主线补充包", "M1 – M14", "", [f"m{i}" for i in range(1, 15)]),
        ("starter", "S 系列", "起始包与预组", "S1 – S13", "S5 仅供欣赏。各款画题不代表整套预组的印刷名称。",
         [f"s{i}" for i in range(1, 14)]),
        ("s7", "S7 六属性", "映界启程篇", "S7 / 六属性",
         "六款分色封绘共用同一组 S7 收录。", ["s7_" + name for name in ("light", "fire", "water", "wind", "earth", "dark")]),
        ("classic", "经典与黄金", "经典与黄金系列", "九个经典系列 · 三款黄金包", "",
         "sa wd as df fh qx ks mr gt st st2 st3".split()),
        ("special", "G、P 与主题", "系列与主题选览", "G1 – G2 · P1 – P3",
         "G1、G2 的副标题由项目拟定。幻典重骑和童话星辉是跨系列主题。", "g1 g2 p1 p2 p3 phantom fable".split()),
        ("cases", "陈列盒", "陈列盒与拼画", "主线 · 周年 · 套装", "点入陈列盒后，可在包装说明中查看盒顶插画或连续拼画。",
         "m9 m10 m11 m12 first ann goddess sd".split()),
    ]
    seen, nav, sections = set(), [], []
    for n, (group, tag, title, period, note, stems) in enumerate(groups, 1):
        nav.append(f'<a href="#{group}">{tag}</a>')
        tiles = []
        for stem in stems:
            key = ("boxes/" if group == "cases" else "packs/") + stem
            if key in seen:
                raise ValueError(f"Duplicate product {key}")
            seen.add(key)
            item = products[key]
            preview = Path(item["file"]).with_suffix(".webp")
            tiles.append(f'<a class="product" href="index.html#package/{key}">'
                         f'<img src="previews/{preview}" loading="lazy" alt="">'
                         f'<span class="label"><small>{escape(item["code"])}</small>'
                         f'<b>{escape(item["title"])}</b></span></a>')
        blurb = f'<p class="info">{note}</p>' if note else ""
        sections.append(f'<section id="{group}"><h2><i>{n:02}</i>{title}<span>{period}</span></h2>{blurb}'
                        f'<div class="lineup">{"".join(tiles)}</div></section>')
    if seen != set(products):
        raise ValueError(f"Missing products: {seen.symmetric_difference(products)}")
    template = (TEMPLATE.parent / "pack_index.html").read_text(encoding="utf-8")
    return template.replace("@@NAV@@", "".join(nav)).replace("@@SECTIONS@@", "\n".join(sections))


def data(name):
    return json.loads((ROOT / name).read_text(encoding="utf-8"))


def info(name):
    path = ROOT / name
    if not path.resolve().is_relative_to(ROOT):
        raise ValueError("Not a project file: " + name)
    raw = path.read_bytes()
    result = {"file": name, "sha256": hashlib.sha256(raw).hexdigest(), "bytes": len(raw)}
    if path.suffix == ".png":
        if raw[:8] != b"\x89PNG\r\n\x1a\n" or raw[12:16] != b"IHDR" or raw[-8:-4] != b"IEND":
            raise ValueError(f"Incomplete PNG {name}")
        result["width"], result["height"] = struct.unpack(">II", raw[16:24])
        if min(result["width"], result["height"]) < 500:
            raise ValueError(f"Small original {name}")
    elif raw[8:12] != b"WEBP" or int.from_bytes(raw[4:8], "little") + 8 != len(raw):
        raise ValueError(f"Invalid WebP {name}")
    elif raw[12:16] == b"VP8 ":
        result["width"], result["height"] = (d & 0x3fff for d in struct.unpack_from("<HH", raw, 26))
    elif raw[12:16] == b"VP8X":
        result["width"], result["height"] = (1 + int.from_bytes(raw[i:i+3], "little") for i in (24, 27))
    elif raw[12:16] == b"VP8L":
        bits = int.from_bytes(raw[21:25], "little")
        result["width"], result["height"] = 1 + (bits & 0x3fff), 1 + ((bits >> 14) & 0x3fff)
    else:
        raise ValueError("Unsupported WebP chunk " + name)
    return result


def write_volume(name, sources, entries):
    zip_path = OUT.parent / name
    redirect = '''<!doctype html><meta charset="utf-8"><title>永恒之轮</title>
<meta http-equiv="refresh" content="0;url=deliverables/画册/index.html">
<a href="deliverables/画册/index.html">打开永恒之轮画册</a>'''
    with tempfile.TemporaryDirectory(dir=OUT.parent) as tmp:
        working = Path(tmp) / name
        with zipfile.ZipFile(working, "w", compression=zipfile.ZIP_DEFLATED) as z:
            z.writestr("打开画册.html", redirect)
            for path, html in entries.items():
                z.writestr(path, html)
            for path in sorted(sources):
                method = zipfile.ZIP_STORED if path.endswith((".png", ".webp")) else zipfile.ZIP_DEFLATED
                z.write(ROOT / path, path, compress_type=method)
        expected = sources | set(entries) | {"打开画册.html"}
        with zipfile.ZipFile(working) as z:
            if z.testzip() or set(z.namelist()) != expected or len(z.namelist()) != len(expected):
                raise ValueError("Incomplete art book")
        working.replace(zip_path)
    print(zip_path.name, len(expected), "entries,", zip_path.stat().st_size, "bytes")


def build(portable=False, lite=False):
    roster = data("data/cards/illustration_cast.json")
    checks = data("docs/design/art_checks.json")
    audit = data("docs/cards/illustration_audit.json")
    book = data("data/cards/story_book.json")
    banners = data("data/cards/story_banners.json")
    products = data("deliverables/包装图录/index.json")
    sources = data("docs/worldview/official_source_index.json")["sources"]
    pages = {p["art"]: p for p in book}
    guide = {}
    inventory = {}
    files = set()
    links = set()
    if set(checks) != set(roster) or len(roster) != 113 or len(products) != 60 or len(book) != 36:
        raise ValueError("Check artwork, review and package indices")
    if len(pages) != len(book) or set(pages).difference(roster):
        raise ValueError("A story page was lost")
    if set(products) != {key for key in roster if key.split("/")[0] in ("boxes", "packs")}:
        raise ValueError("Package and painting inventories differ")
    # First the stories, then the range of products, then the companion pieces.
    keys = dict.fromkeys([*pages, *products, *roster])
    for key in keys:
        group, stem = key.split("/")
        page = pages.get(key, {})
        item = products.get(key, {})
        title = item.get("title") or page.get("title") or TITLES.get(key) or THEMES[stem]
        refs = [page.get("ref"), *MORE_SOURCES.get(key, ())]
        if item and stem in PRODUCTS:
            reference = PRODUCTS[stem]
            refs.append(reference)
            if "media_" + reference + "_0" in sources:
                refs.append("media_" + reference + "_0")
        if stem.startswith("s7_"):
            refs.append("s7article")
        if item.get("lid") and item["lid"] not in roster:
            raise ValueError("No lid painting for " + key)
        related = [r["id"] for r in roster[key] if r["id"]]
        related = list(dict.fromkeys(related + item.get("cards", []) + page.get("cards", [])))
        links.update(related)
        for record in roster[key]:
            if any(not record.get(k) for k in ("who", "where", "kind", "detail")):
                raise ValueError("Missing credit: " + key)
        guide[key] = {
            "title": title, "category": CATEGORIES[group], "theme": THEMES.get(stem, ""),
            "cast": roster[key], "related": related, "page": page, "pack": item,
            "chapters": SERIAL.get(key, ()),
            "check": checks[key], "refs": list(dict.fromkeys(r for r in refs if r)),
            "projectTitle": key in {"packs/g1", "packs/g2", "packs/m3", "packs/phantom", "packs/fable"},
        }
        saved = {"original": info(f"docs/design/art_sources/{key}.png"),
                 "game": info(f"assets/illustrations/{key}.webp")}
        if item:
            saved["package"] = info("deliverables/包装图录/" + item["file"])
            saved["thumbnail"] = info("deliverables/画册/previews/" + item["file"].replace(".png", ".webp"))
            if any(saved["package"][field] != item[field] for field in ("width", "height")):
                raise ValueError("Incorrect package size for " + key)
        files.update(asset["file"] for asset in saved.values())
        inventory[key] = {**saved, "subjects": len(roster[key]), "print_ids": related}
        guide[key]["dims"] = [saved["original"]["width"], saved["original"]["height"]]
    for record in banners.values():
        links.update([record["id"], *record["related"]])
    if links.difference(audit):
        raise ValueError(f"Unreviewed cards: {sorted(links.difference(audit))}")
    slim = {}
    for cid, row in audit.items():
        path = f"archive/{cid}.webp"
        if row["archive_sha256"] != info(path)["sha256"]:
            raise ValueError("Original print has changed. Check captions for " + cid)
        files.add(path)
        slim[cid] = {k: row[k] for k in ("title", "text", "status", "note", "source") if row.get(k)}
    refs = set(k for v in guide.values() for k in v["refs"])
    refs.update(banners)
    refs.update(v["ref"] for v in banners.values())
    refs.update(["background", "comic_forum", "m1anniv", "adjust"])
    source_list = {key: {k: sources[key][k] for k in ("title", "archive")} for key in sorted(refs)}
    if not all(x["archive"].startswith("https://web.archive.org/") for x in source_list.values()):
        raise ValueError("Unexpected source host")
    if len({s["original"]["sha256"] for s in inventory.values()}) != len(inventory):
        raise ValueError("Repeated source painting")
    totals = {"paintings": len(guide), "notes": sum(len(x["cast"]) for x in guide.values()),
              "packages": len(products), "stories": len(book), "related_prints": len(links),
              "reviewed_prints": len(audit), "banners": len(banners)}
    OUT.mkdir(parents=True, exist_ok=True)
    template = TEMPLATE.read_text(encoding="utf-8")
    if template.count("@@BOOK@@") != 1:
        raise ValueError("Missing template marker")
    files.update(["docs/design/identity_sheets.json", "docs/design/art_checks.json",
                  "docs/cards/illustration_audit.json", "docs/worldview/official_source_index.json",
                  "data/cards/illustration_cast.json", "data/cards/story_book.json", "data/cards/story_banners.json"])
    shelf = package_index(products)
    print(json.dumps(totals))
    for compact in ([False, True] if lite else [False]):
        listing = inventory
        if compact:
            listing = {key: {k: v for k, v in row.items() if k not in ("original", "package")}
                       for key, row in inventory.items()}
            for key, item in guide.items():
                saved = listing[key]
                item["dims"] = [saved["game"]["width"], saved["game"]["height"]]
                if "thumbnail" in saved:
                    preview = saved["thumbnail"]
                    item["pack"] = {**item["pack"], "width": preview["width"], "height": preview["height"],
                                    "file": Path(preview["file"]).name}
        entries = {"deliverables/画册/造型对照.html": identity_index(guide, slim, source_list, compact),
                   "deliverables/画册/萨卡篇.html": saga_index(book, compact),
                   "deliverables/画册/包装图录.html": shelf}
        payload = json.dumps({"items": guide, "cards": slim, "banners": banners, "sources": source_list,
                              "totals": totals, "lite": compact},
                             ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
        entries["deliverables/画册/index.html"] = template.replace("@@BOOK@@", payload)
        entries["deliverables/画册/manifest.json"] = json.dumps(
            {"summary": totals, "lite": compact, "files": listing}, ensure_ascii=False, indent=2) + "\n"
        if compact:
            write_volume("永恒之轮-轻量画册.zip", {f for f in files if not f.endswith(".png")}, entries)
        else:
            for name, html in entries.items():
                (ROOT / name).write_text(html, encoding="utf-8")
            if portable:
                write_volume("永恒之轮-画册.zip", files | {"deliverables/包装图录/index.json"}, entries)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--zip", action="store_true", help="produce and check the self-contained archive")
    parser.add_argument("--lite", action="store_true", help="use runtime WebP art and retain every original card scan")
    args = parser.parse_args()
    build(args.zip, args.lite)
