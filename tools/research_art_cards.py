#!/usr/bin/env python3
"""只读检索美术相关卡文。默认输出分组统计，--list 列候选，--card 查分源文本。"""

import argparse
import base64
import gzip
import html
import json
import os
import re
import sys
import unicodedata
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "data/cards"
LOOKUP = ROOT / "docs/cards/lookup"
RESEARCH = ROOT / "docs/worldview/art_card_research.md"
COLLECTION = LOOKUP.parent / "sources/feishu/永恒之轮卡面收集.base"
# 只允许已有公开存档的页面格式，不能把收集表中的其他网址、账户或图片地址写进报告。
OFFICIAL_ARCHIVE = re.compile(
    r"https://web\.archive\.org/web/[0-9]{14}/http://(?:"
    r"cncgcg\.com:80/card_season\.asp\?seid=[0-9]+|"
    r"www\.cncgcg\.com:80/el/card/[0-9]+(?:/edit)?|"
    r"www\.eltcg\.cn/showtopic-[0-9]+\.aspx|"
    r"el\.cncgcg\.com/(?:search\.php\?act=details&id=[0-9]+|"
    r"static/uploadfiles/(?:album/[0-9]{8}/[0-9]{14}\.png|[0-9]{6}/[0-9]{2}/[a-z0-9]{22}\.jpg)))"
)

# 主题可以交叉，分组内部按编号去重。特意保留实印异文的分别检索。
GROUPS = {
    "萨卡": ("萨卡", "薩卡"),
    "乌玛": ("乌玛", "烏瑪", "乌马", "鸟玛"),
    "菲尼斯": ("菲尼斯", "菲尼丝"),
    "轩辕星轮": ("轩辕星轮", "星轮", "星輪"),
    "蘑菇狗": ("蘑菇狗", "巨菇之尾"),
    "未梦": ("未梦", "未夢"),
    "反抗军": ("反抗军", "鬼莲"),
    "鬼莲": ("鬼莲",),
    "圣骸": ("圣骸", "聖骸"),
    "业火": ("业火",),
    "亚火": ("亚火",),
    "神键": ("神键", "神鍵"),
    "神眷": ("神眷",),
    "伊甸天枢": ("伊甸天枢", "天枢鬼王"),
    "伊甸天壁": ("伊甸天壁", "伊句天壁"),  # M6-65 的底字和 OCR 错形
    "腐坏指针": ("腐坏指针",),
    "腐败指针": ("腐败指针",),
    "星武": ("星武", "星继者", "河图", "S·E·R·S"),
    "元气幻兽": ("元气幻兽", "元氣幻獸"),
    "幻典": ("幻典", "幻想阅读器", "体感幻界", "Fantasy Device"),
    "幻想阅读器": ("幻想阅读器",),
    "幻界": ("幻界",),
    "映界": ("映界",),
}
LAYERS = ("卡名", "风味", "特征", "规则", "OCR")
GAME_SETS = ("prints", "expansion", "g1g2", "m_series", "precons",
             "classic_and_packs", "s4_s7_gt", "catalog_cards")


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def normalized(text):
    return "".join(unicodedata.normalize("NFKC", text).casefold().split())


def card_order(cid):
    return tuple(int(p) if i % 2 else p for i, p in enumerate(re.split(r"(\d+)", cid)))


def official_refs():
    """本地收集表是原页的索引。只读卡号和来源网址，不访问网页。"""
    def field_text(cell):
        value = (cell or {}).get("value") or []
        return "".join(chunk.get("text", "") for chunk in value
                       if isinstance(chunk, dict)).strip()

    snapshot = json.loads(gzip.decompress(base64.b64decode(load(COLLECTION)["gzipSnapshot"])))
    pages = defaultdict(set)
    for item in snapshot:
        data = item["schema"]["data"]
        fields = {v["name"]: k for k, v in data["table"]["fieldMap"].items()}
        if not {"卡号", "来源网址", "效果原文"} <= fields.keys():
            continue
        for record in data["recordMap"].values():
            cid = field_text(record.get(fields["卡号"]))
            if not re.fullmatch(r"[A-Z0-9]{1,8}-[A-Z0-9]{1,12}", cid):
                continue
            for url in field_text(record.get(fields["来源网址"])).split():
                if OFFICIAL_ARCHIVE.fullmatch(url):
                    pages[url].add(cid)
    return pages


def card_fields(row):
    """仅索引卡面字段。排除资料备注、攻略、文件名和网页拼接搜索串。"""
    rules = [row.get("effect"), row.get("effect_raw"), *row.get("keywords", [])]
    rules += [s["text"] for s in row.get("skills", []) if s.get("text")]
    return {
        "卡名": row.get("name") or row.get("auto_name"),
        "风味": row.get("flavor"),
        "特征": " / ".join(row.get("traits") or []),
        "规则": "\n".join(dict.fromkeys(s for s in rules if s)),
    }


def build_index():
    """由源数据构造编号全集，不依赖卡查 dist、Godot、网络或第三方包。"""
    records = defaultdict(list)
    names = {}
    images = {}
    variants = defaultdict(set)

    def add(cid, path, fields, ocr=False):
        for field, value in fields.items():
            if value:
                records[cid].append((field if not ocr else "OCR", field,
                                     path.relative_to(ROOT).as_posix(), value))

    def ingest(path, rows):
        for cid, row in rows:
            data = card_fields(row)
            if data["卡名"]:
                names.setdefault(cid, data["卡名"])
            add(cid, path, data, row.get("data_status") == "ocr")
            if row.get("reprint_of"):
                variants[cid].add(row["reprint_of"])

    for name in GAME_SETS:
        path = GAME / (name + ".json")
        ingest(path, ((c["id"], c) for c in load(path)))
    path = LOOKUP / "feishu_missing_cards.json"
    ingest(path, ((c["id"], c) for c in load(path)))
    for row in load(LOOKUP.parent / "pdf_archive.json"):
        records.setdefault(row["id"], [])

    # 保留同一编号的多份风味和校录差异，不让补充表新增孤立编号。
    for name in ("flavor_m1", "flavor_extra", "flavor_prints"):
        path = GAME / (name + ".json")
        for cid, value in load(path).items():
            if cid in records:
                add(cid, path, {"风味": value})
    for name in ("wangdao_cards", "overrides/m8", "overrides/manual_verified", "overrides/print_versions"):
        path = LOOKUP / (name + ".json")
        ingest(path, ((cid, row) for cid, row in load(path).items() if cid in records))
    path = GAME / "illustration_notes.json"
    for cid, value in load(path).items():
        if cid in records:
            add(cid, path, card_fields({**value, "name": value.get("title")}))
    for path in (LOOKUP / "ocr_cache.json", LOOKUP / "scan_ocr_cache.json", GAME / "terms.json"):
        data = load(path)
        for cid, value in data.get("records", data).items():
            if cid in records:
                add(cid, path, {"OCR": value})
    for cid, base in load(GAME / "reprints.json").items():
        variants[cid].add(base)
    for cid in list(variants):
        for base in list(variants[cid]):
            variants[base].add(cid)
    # 批量枚举，避免共享盘上每个编号分别检查三条路径。
    for folder, ext in (("archive", ".webp"), ("assets/prints/webp", ".webp"),
                        ("assets/prints", ".jpg")):
        if (ROOT / folder).is_dir():
            with os.scandir(ROOT / folder) as entries:
                for entry in entries:
                    cid = entry.name.removesuffix(ext)
                    if entry.name.endswith(ext) and cid in records and entry.is_file():
                        images.setdefault(cid, f"{folder}/{entry.name}")
    return records, names, images, variants


def search(records, groups):
    hits = {key: {} for key in groups}
    words = {key: tuple(map(normalized, terms)) for key, terms in groups.items()}
    for cid in sorted(records, key=card_order):
        # 不拼接字段，避免一个字段末尾加上另一个开头构成假命中。
        entries = [(normalized(r[3]), r) for r in records[cid]]
        for key, terms in words.items():
            matched = [r for text, r in entries if any(t in text for t in terms)]
            if matched:
                hits[key][cid] = sorted(matched, key=lambda r: LAYERS.index(r[0]))
    return hits


def summary(hits, images):
    lines = ["| 组别 | 卡名 | 风味 | 特征 | 规则 | OCR | 合计 | 有图 |",
             "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |"]
    for key, group in hits.items():
        counts = Counter(rows[0][0] for rows in group.values())
        totals = [counts[label] for label in LAYERS] + [len(group), len(images.keys() & group.keys())]
        lines.append("| " + key + " | " + " | ".join(map(str, totals)) + " |")
    return "\n".join(lines)


def flavor_differences(candidates, records, names, images):
    """列出结构化风味的不同版本。无风味字段的卡可能仍有底部印文。"""
    print("编号", "卡名", "需核对", "图", "分源文案", sep="\t")
    for cid in sorted(candidates, key=card_order):
        texts = defaultdict(list)
        in_game = False
        for layer, field, source, value in records[cid]:
            if field == "风味":
                texts[" ".join(value.split())].append(source)
                in_game |= source.startswith("data/cards/") and layer != "OCR"
        if len(texts) <= 1 and in_game:
            continue
        reasons = []
        if not in_game:
            reasons.append("游戏无非OCR风味")
        if len(texts) > 1:
            reasons.append("多种录文")
        refs = [f"{','.join(sources)}={text}" for text, sources in texts.items()]
        print(cid, names.get(cid, "待识别"), "、".join(reasons), images.get(cid, "无图"),
              " | ".join(refs) or "未见分栏风味，需查图", sep="\t")



def html_text(fragment):
    return " ".join(html.unescape(re.sub(r"<[^>]+>", " ", fragment)).split())


def archive_rows(path):
    """读取旧站的三种卡表。只读另存的 HTML，保留原卡号和同号异文。"""
    raw = path.read_bytes()
    try:
        page = raw.decode("utf-8-sig")
    except UnicodeDecodeError:
        page = raw.decode("gb18030")
    if "系列卡表" in page and "news_type" in page:
        # 2009 老站。每张卡有四格 news_type，第二格标题，第三格末行特征。
        cells = re.findall(r'<td[^>]*class="news_type"[^>]*>(.*?)</td>', page, re.I | re.S)
        if len(cells) % 4:
            raise ValueError(f"{path.name} 的旧卡表行不完整")
        for header, rules in zip(cells[1::4], cells[2::4]):
            hit = re.match(r"([A-Z]+-\d+)\(([^)]*)\)<([^>]+)>", html.unescape(header).strip())
            if not hit or "<br>" not in rules:
                raise ValueError(f"{path.name} 的标题或特征行无法定位")
            cid, rarity, name = hit.groups()
            yield cid, name, html_text(rules.rsplit("<br>", 1)[1]), rarity
    elif "卡牌特征" in page:
        # 2010 至 2012 版。跳过表头之前的整站下拉列表。
        for body in re.findall(r"<tr[^>]*>(.*?)</tr>", page.rsplit("卡牌特征", 1)[1], re.I | re.S):
            cells = [html_text(td) for td in re.findall(r"<td[^>]*>(.*?)</td>", body, re.I | re.S)]
            if cells and re.fullmatch(r"[A-Z0-9]+-\d+", cells[0]):
                if len(cells) != 9:
                    raise ValueError(f"{path.name} {cells[0]} 列数有异")
                yield cells[0], cells[1], cells[8], cells[3]
    else:
        # 2016 版 P3 单卡页。
        found = re.search(r"卡查 (\S+) 编号： ([A-Z0-9]+-[A-Z]?\d+) 系列： \S+ 罕贵度： (\S+)"
                          r" 种类： .+? 特征： (.+?) 攻击力：", html_text(page))
        if found:
            name, cid, rarity, traits = found.groups()
            yield cid, name, traits.replace(" ", "｜"), rarity


def compare_classic(paths):
    """官网卡表对本地可玩目录。卡查补录只作旁证，不代替游戏表。"""
    def comparable(text):
        return re.sub(r"[\s‐‑―–—.·・-]", "", normalized(text)).replace("[", "『").replace("]", "』")

    def traits(text):
        return sorted(comparable(t) for t in re.split(r"[、,，|｜_]", text) if comparable(t))

    games = {row["id"]: row for key in GAME_SETS for row in load(GAME / f"{key}.json")}
    extra = {row["id"]: row for row in load(LOOKUP / "feishu_missing_cards.json")}
    print("快照", "原号", "编号", "旧站名", "旧站特征", "稀有度", "本地表", "本地名", "本地特征", "核对", sep="\t")
    for path in paths:
        rows = list(archive_rows(path))
        if not rows:
            raise ValueError(f"{path.name} 未读出卡表")
        for code, name, old, rarity in rows:
            prefix, sub = code.split("-")
            cid = f"{prefix}-{sub.zfill(2)}"
            card = games.get(cid) or extra.get(cid) or {}
            source = "游戏" if cid in games else "卡查" if card else "未见"
            actual = "｜".join(card.get("traits") or [])
            label = card.get("name") or ""
            flags = []
            if card:
                if comparable(name) != comparable(label):
                    flags.append("名异")
                plain = re.sub(r"^特征[:：](.+?)[（(]法力色[:：].+?[）)]$", r"\1", actual)
                if traits(old) != traits(plain):
                    flags.append("特征异")
                elif plain != actual:
                    flags.append("残留标签")
            else:
                flags.append("缺编号")
            print(path.name, code, cid, name, old, rarity, source, label, actual,
                  "、".join(flags) or "相符", sep="\t")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    which = parser.add_mutually_exclusive_group()
    which.add_argument("--group", action="append", choices=GROUPS, help="选择预设组，可重复")
    which.add_argument("--query", action="append", help="单独搜索字面词，可重复")
    which.add_argument("--card", action="append", help="核对卡号全部来源，可重复")
    which.add_argument("--official-refs", action="store_true", help="从本地收集表列出旧官网与论坛公开存档线索")
    which.add_argument("--compare-classic", type=Path, nargs="+", metavar="HTML",
                       help="逐行对照离线旧站卡表与游戏卡名和特征")
    which.add_argument("--check", action="store_true", help="检查研究文档的统计和卡图引用")
    report = parser.add_mutually_exclusive_group()
    report.add_argument("--list", action="store_true", help="逐卡列出命中出处、关联卡号和本地图片")
    report.add_argument("--flavor-diff", action="store_true", help="列出风味异文或游戏表无非 OCR 风味的候选")
    args = parser.parse_args()
    if (args.check or args.card or args.official_refs or args.compare_classic) and (args.list or args.flavor_diff):
        parser.error("--card、--check、--compare-classic 或 --official-refs 不能与 --list 或 --flavor-diff 同用")
    if args.compare_classic:
        try:
            compare_classic(args.compare_classic)
        except (OSError, ValueError) as error:
            parser.error(str(error))
        return 0
    if args.official_refs:
        if not COLLECTION.is_file():
            parser.error("未找到本地永恒之轮卡面收集表，其他命令仍可使用")
        pages = official_refs()
        print("公开存档线索", "关联数", "收集表原编号", sep="\t")
        for page, ids in sorted(pages.items()):
            print(page, len(ids), ",".join(sorted(ids, key=card_order)), sep="\t")
        return 0
    records, names, images, versions = build_index()
    if args.card:
        for cid in args.card:
            if cid not in records:
                parser.error(f"未收录编号 {cid}")
            print(cid, names.get(cid, ""), images.get(cid, "无图"), *sorted(versions[cid], key=card_order))
            for layer, field, source, value in records[cid]:
                label = field if layer == field else f"{layer}/{field}"
                print(f"  {source} [{label}] {value}")
        return 0
    groups = {k: GROUPS[k] for k in args.group or GROUPS}
    if args.query:
        if not all(normalized(q) for q in args.query):
            parser.error("检索词不能为空")
        groups = {q: (q,) for q in args.query}
    hits = search(records, groups)
    table = summary(hits, images)
    union = set().union(*hits.values())
    totals = f"编号 {len(records)}，有图 {len(images)}，命中并集 {len(union)}，其中有图 {len(union & images.keys())}"
    if args.check:
        doc = RESEARCH.read_text(encoding="utf-8")
        links = {s for s in re.findall(r"\]\(([^)]+)\)", doc) if not s.startswith("https://")}
        missing = [s for s in sorted(links) if not (RESEARCH.parent / s).is_file()]
        if missing or table not in doc or totals not in doc:
            if missing:
                print("失效链接", missing, file=sys.stderr)
            if table not in doc or totals not in doc:
                print("卡文或本地图片状态与归档统计不一致，请比对当前结果。", file=sys.stderr)
                print(totals)
                print(table)
            return 1
        scans = sum(s.startswith("../../archive/") and s.endswith(".webp") for s in links)
        print(f"{totals}。统计与文档相符，{len(links)} 条不同的文件链接均有效，其中 {scans} 张归档图。")
    elif args.flavor_diff:
        flavor_differences(union, records, names, images)
    elif args.list:
        print("组别", "编号", "卡名", "首个命中层", "图", "重印关联", "命中字段", sep="\t")
        for key, group in hits.items():
            for cid, rows in group.items():
                refs = dict.fromkeys(f"{s}:{f}" for _, f, s, _ in rows)
                print(key, cid, names.get(cid, "待识别"), rows[0][0],
                      images.get(cid, "无图"), ",".join(sorted(versions[cid], key=card_order)) or "—",
                      " ".join(refs), sep="\t")
    else:
        print(totals)
        print(table)
    return 0


if __name__ == "__main__":
    sys.exit(main())
