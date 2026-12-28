"""只读核对八包交付。检查编号、场景、图像映射、重测、原始证据和本地链接。"""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
from urllib.parse import unquote
from zipfile import ZipFile

from manual import catalog


DEFAULT = Path(__file__).resolve().parents[2] / "deliverables/八包逐卡复测"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def read_js(text, name):
    marker = "window." + name + "="
    body = text.split(marker, 1)[1]
    value, end = json.JSONDecoder().raw_decode(body)
    require(body[end] == ";", "数据末尾有误 " + name)
    return value


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, nargs="?", default=DEFAULT)
    parser.add_argument("--sha256", action="store_true", help="逐个重读文件并比对交付清单")
    args = parser.parse_args()
    root = args.root.resolve()
    data = (root / "cards.js").read_text(encoding="utf-8")
    db, web = read_js(data, "DB"), read_js(data, "EVIDENCE")
    cards = {c["id"]: c for c in db["cards"]}
    require(db["final"] and len(cards) == len(db["cards"]) == 756, "卡表不完整")
    plan = catalog()
    media, scenes = set(), {}
    for code, card in cards.items():
        require(card["cases"] and card["images"], "缺场景或图 " + code)
        for image in card["images"]:
            media.add(image["src"])
        for t in card["cases"]:
            key = t["key"]
            require(key.partition(".")[0] == code and key not in scenes, "场景归属或重复 " + key)
            require(plan[key][1:] == [t["setup"], t["commands"], t["prefer"], t["aim"]], "布阵变动 " + key)
            scenes[key] = t
            for record in (t["old"], t["live"]):
                if record:
                    require(record["pictures"], "无截图 " + key)
                    media.update(f for f, _ in record["pictures"])
    require(set(scenes) == set(plan) and len(plan) == 1825, "场景目录不一致")
    for key, groups in web["shots"].items():
        require(key in scenes or key.startswith("detail-") and key[7:] in cards, "浏览器映射错误 " + key)
        media.update(f for group in groups for f, _ in group["pictures"])
    special = {k for k, t in scenes.items() if not t["base"] and not t["legacy"]}
    require(len(special) == 925 and special <= web["shots"].keys(), "缺少专项浏览器结果")
    for d in web["g1"].values():
        require(d.keys() <= scenes.keys(), "G1 补测入口有误")
    for f in sorted(media):
        require(f.split("/")[0] in ("shots", "old", "cards", "web") and ".." not in f
                and (root / f).is_file() and (root / f).stat().st_size > 0, "图片缺失 " + f)
    totals = Counter(p.split("/")[0] for p in media)
    require((totals["cards"], totals["shots"], totals["old"]) == (1478, 5886, 5101), "图片数异常")
    for p in root.glob("*.md"):
        for ref in re.findall(r"\]\(([^)]+)\)", p.read_text(encoding="utf-8")):
            if "://" in ref:
                continue
            name, _, anchor = unquote(ref).partition("#")
            require(not name or (root / name).is_file(), "缺少链接 " + ref)
            if name == "index.html" and anchor not in ("", "pending", "home"):
                code, _, key = anchor.partition("/")
                require(code in cards and (not key or key in scenes and key.partition(".")[0] == code),
                        "缺少印号或用例 " + ref)
    with ZipFile(root / "八包复测用例.xlsx") as book:
        require(book.testzip() is None, "工作簿压缩数据损坏")
    with ZipFile(root / "原始记录.zip") as archive:
        get = lambda n: json.loads(archive.read(n))
        require(archive.testzip() is None and len(set(archive.namelist())) == len(archive.namelist()),
                "原始记录损坏或重名")
        raw = get("cases.json")
        require(raw.keys() == scenes.keys() and get("web/index.json") == web["shots"], "实录索引有误")
        require(get("web/summary.json")["web_images"] == totals["web"], "浏览器图片数有误")
        require(get("verification/manual.json")["layouts"] == len(plan), "手动入口数量有误")
        require(get("automatic/compare.json")["different"] == get("release/candidateUI.json")["different"] == 0,
                "输入对照有差异")
        for name, field in (("current", "live"), ("before", "old")):
            for k, t in scenes.items():
                f = name + "/" + k + ".json"
                if not t[field]:
                    require(f not in archive.NameToInfo and raw[k]["id"] == "M2-106", "旧版缺卡有误 " + k)
                else:
                    record = get(f)
                    require(record["pic"] == t[field]["pictures"] and record["dt"]["trial"] == t["trial"],
                            "现场图不匹配 " + k)
        for prefix in ("automatic/", "headless/", "release/headless/"):
            for k, t in scenes.items():
                if not t["legacy"]:
                    require(get(prefix + k + ".json")["trial"] == t["trial"], "记录编号有误 " + prefix + k)
    if args.sha256:
        listed = set()
        for line in (root / "SHA256SUMS.txt").read_text(encoding="utf-8").splitlines():
            digest, name = line.split("  ", 1)
            require(not Path(name).is_absolute() and ".." not in Path(name).parts and name not in listed,
                    "无效路径 " + name)
            require(hashlib.sha256((root / name).read_bytes()).hexdigest() == digest, "哈希有误 " + name)
            listed.add(name)
        require(media <= listed and {"index.html","cards.js","review.js","review.css","八包复测用例.xlsx",
                                    "原始记录.zip","待核与异文.md","G1判据复核.md","复测说明.md","阅读说明.txt"} <= listed,
                "清单不完整")
    print(f"核对完成。{len(cards)} 个印号，{len(scenes)} 个场景，{len(media)} 张图片。", dict(totals))


if __name__ == "__main__":
    main()
