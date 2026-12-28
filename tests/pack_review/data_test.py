#!/usr/bin/env python3
"""隔离重建八包字段。仅读取本地来源，不改实卡表、图鉴、图片或编译结果。"""
import argparse
import json
from collections import Counter
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
COUNTS = {"G1": 84, "G2": 261, "S1": 6, "S2": 6, "S3": 6, "M1": 151, "M2": 122, "M3": 120}
INPUT = ("g1g2", "classic_and_packs", "prints", "m_series", "expansion")
EXPORTS = ("export_g1g2_playable", "export_m_series_playable", "export_classic_and_packs", "compile_card_effects")
sys.path.insert(0, str(ROOT / "tools"))
import reviewed_prints


def read(root, name):
    rows = json.loads((root / f"data/cards/{name}.json").read_text(encoding="utf-8"))
    if isinstance(rows, list):
        table = {c["id"]: c for c in rows}
        assert len(table) == len(rows), "重复印号 " + name
        rows = table
    return {k: v for k, v in rows.items() if k.partition("-")[0] in COUNTS}


def catalog(root):
    rows = {}
    for table in INPUT:
        group = read(root, table)
        assert not group.keys() & rows.keys(), "跨表重复 " + table
        rows.update(group)
    assert Counter(k.partition("-")[0] for k in rows) == COUNTS
    return rows


def check_cards(root):
    cards = catalog(root)
    assert cards["M2-106"]["name"] == "生灵涂炭"
    assert cards["M3-19"]["name"] == cards["G2-45"]["name"] == "黄道卫士—玛莉蒂丝"
    assert cards["G2-38"]["name"] == cards["M3-29"]["name"] == "最强·最恶·无敌旗舰—真·海煞号"
    assert cards["G2-52"]["name"] != cards["M3-24"]["name"]
    assert cards["G1-10-SP37"]["cost"] == cards["G1-10"]["cost"] == {"火": 1, "无": 1}
    assert cards["S1-02"]["cost"] == {"风": 3, "无": 2}
    assert cards["S2-02"]["type"] == "战魂" and cards["S3-06"]["dp"] == 7
    assert not cards["S2-06"].get("reprint_of")
    for key in ("S2-06", "M3-29", "M3-115"):
        assert key not in read(root, "reprints"), key
    for code, row in cards.items():
        assert row["name"] and row["type"], code
        if row["cost"] is None:
            assert row["type"] == "阵型", code
        else:
            assert all((isinstance(x, int) and x >= 0) or (color == "无" and x == "X")
                       for color, x in row["cost"].items()), code
    print("实卡总数", len(cards), "各包", COUNTS)
    return cards


def rebuild(dst, sources):
    (dst / "tools").mkdir()
    (dst / "data/cards").mkdir(parents=True)
    for file in (ROOT / "data/cards").glob("*.json"):
        shutil.copyfile(file, dst / "data/cards" / file.name)
    for name in (*[e + ".py" for e in EXPORTS], "reviewed_prints.py", "reviewed_prints.json"):
        shutil.copyfile(ROOT / "tools" / name, dst / "tools" / name)
    for path in ("docs/cards/lookup/dist/catalog.json", "docs/cards/m1/cards.json", "docs/cards/m8/cards.json"):
        (dst / path).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(sources / path, dst / path)
    (dst / "archive").symlink_to((sources / "archive").resolve(strict=True), target_is_directory=True)
    # 照原导入器只选有图的 148 张。这里不调用 PDF/图像导入和转码。
    all_m1 = json.loads((dst / "docs/cards/m1/cards.json").read_text(encoding="utf-8"))
    current = read(ROOT, "prints")
    m1 = [v for v in all_m1 if v["id"] in current]
    assert len(m1) == len(current) == 148
    for card in m1:
        if card["type"] == "魔法" and "持续" in card["effect"].splitlines()[0]:
            card["type"] = "持续魔法"
    reviewed_prints.apply(m1, "prints")
    m1 = {v["id"]: v for v in m1}
    target = dst / "data/cards/prints.json"
    rows = json.loads(target.read_text(encoding="utf-8"))
    target.write_text(json.dumps([m1.get(v["id"],v) for v in rows], ensure_ascii=False), encoding="utf-8")
    for tool in EXPORTS:
        job = subprocess.run([sys.executable, "-B", "tools/" + tool + ".py"], cwd=dst,
                             text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=180)
        if job.returncode:
            raise RuntimeError(tool + "\n" + job.stdout[-1700:])
    for name in (*INPUT, "reprints", "compiled_effects"):
        live, generated = read(ROOT, name), read(dst, name)
        changed = [k for k in sorted(live.keys() | generated.keys()) if live.get(k) != generated.get(k)]
        if changed:
            for code in changed[:6]:
                a, b = live.get(code), generated.get(code)
                keys = sorted(k for k in a.keys() | b.keys() if a.get(k) != b.get(k)) if isinstance(a,dict) and isinstance(b,dict) else "整条"
                print(code, keys)
            raise ValueError(f"{name} 再生成差异 {len(changed)} 项")
        print("复核一致", name, len(live))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sources", type=Path, default=ROOT, help="提供本地 docs/cards 及 archive 的工程")
    parser.add_argument("--simple", action="store_true", help="只验收游戏数据，不执行隔离重建")
    args = parser.parse_args()
    check_cards(ROOT)
    if not args.simple:
        (ROOT / ".runtime").mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(dir=ROOT / ".runtime", prefix="pack-data-") as folder:
            rebuild(Path(folder), args.sources)
