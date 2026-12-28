#!/usr/bin/env python3
"""把实测记录与逐印抄件关联，拒绝缺案、重复、错版的导出。仅使用 Python 标准库。"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import re
from collections import Counter
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
EXCLUDE = {"prints", "evidence", "scenarios", "ui_expect"}
CASES = ["setup", "actions", "plan", "expected"]
COLUMNS = [
    "id", "name", "color", "emblem", "cost", "category", "attack",
    "defense", "traits", "keywords", "text", "flavor", "reprint"
]
EVIDENCE = ["id", "picture", "picture_sha", "sheet", "pdf", "pdf_sha", "archive_sha", "proof", "variant"]
DEST = ROOT / "deliverables" / "M2M3逐卡检验"


def check(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def split_rows(path: Path) -> list[list[str]]:
    with path.open(encoding="utf-8-sig", newline="") as stream:
        lines = csv.reader(stream, delimiter="\t" if path.suffix == ".tsv" else "|", quoting=csv.QUOTE_NONE)
        size = len(next(lines))
        result = []
        for row in lines:
            if not row or not row[0].strip() or row[0].startswith("#"):
                continue
            check(len(row) == size, f"{path.name} 第 {lines.line_num} 行列数不符")
            result.append(row)
        return result


def read(path: Path) -> list[dict]:
    result = json.loads(path.read_bytes())
    check(isinstance(result, list), f"{path.name} 应为数组")
    return result


def keyed(records: list[dict], *keys: str) -> dict:
    index = {}
    for row in records:
        key = tuple(row[k] for k in keys)
        check(key not in index, "试次键重复 " + str(key))
        index[key] = row
    return index


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def pairs_for(code: str, old: dict, new: dict) -> list[list[Any]]:
    checks = []
    prior = old["checks"]
    check(len(prior) == len(new["checks"]) or old["issues"] == ["修复前缺卡"], f"原版断言数改变 {code}")
    for i, item in enumerate(new["checks"]):
        before = None
        if prior:
            check(prior[i]["test"] == item["test"] and prior[i]["want"] == item["want"],
                  f"两次判据不一致 {code} 第 {i + 1} 项")
            before = prior[i]["got"]
        checks.append([item["test"], item["want"], before, item["got"]])
    return checks


def cards_from_files() -> dict[str, dict]:
    cards = {}
    grades = {row[0]: row[1:] for row in split_rows(HERE / "confidence.tsv")}
    details = {row[0]: dict(zip(EVIDENCE, row, strict=True)) for row in split_rows(HERE / "evidence.psv")}
    for row in split_rows(HERE / "prints.psv"):
        code = row[0]
        check(code not in cards, f"印号重复 {code}")
        card = dict(zip(COLUMNS, row, strict=True))
        card.update(details[code])
        card["grade"], card["caveat"] = grades.get(code, ["高", ""])
        card["front"] = []
        card["cases"] = []
        card["gestures"] = []
        cards[code] = card
    check(len(cards) == 242 and set(cards) == set(details) and set(grades) <= set(cards), "印号数或核对表不一致")
    return cards


def merge_gestures(cards: dict[str, dict]) -> None:
    scheduled = set()
    for actions, tests in [
        (HERE / "scenarios.psv", HERE / "ui_expect.psv"),
        (ROOT / "tests/pack_review/more_units.psv", ROOT / "tests/pack_review/more_expect.psv"),
    ]:
        goals = {r[0]: r[1:] for r in split_rows(tests)}
        for r in split_rows(actions):
            code = r[0].split(".")[0]
            if code not in cards:
                continue
            check(r[0] not in scheduled and r[0] in goals, f"手势预期重复或缺失 {r[0]}")
            scheduled.add(r[0])
            cards[code]["gestures"].append(r + goals[r[0]])
    check(all(c["gestures"] for c in cards.values()), "有印号缺少定向手势")


def merge_front(cards: dict[str, dict], baseline: list[dict], current: list[dict]) -> None:
    prior = keyed(baseline, "id", "label")
    final = keyed(current, "id", "label")
    check(prior.keys() <= final.keys(), "新版缺少旧版实测项")
    for key, item in final.items():
        code, label = key
        before = prior.get(key)
        if before:
            check(item["want"] == before["want"], f"卡面判据变更 {key}")
        else:
            check(code == "M2-106", f"旧卡面漏项 {key}")
        check(item["ok"] and item["want"] == item["got"], f"卡面复核未过 {key}")
        cards[code]["front"].append([
            item["kind"], label, item["want"], before["got"] if before else None, item["got"]
        ])
    check(all(c["front"] for c in cards.values()), "卡面验证有漏号")


def merge_cases(cards: dict[str, dict], baseline: list[dict], current: list[dict], effect_map: Path) -> None:
    # 只有归类时读取效果索引。通过条件来自手写试次。
    mirrors = dict(re.findall(r'"(G2-\d+)"\s*:\s*"(M[23]-\d+)"', effect_map.read_text()))
    old = keyed(baseline, "id")
    new = keyed(current, "id")
    seen = set()
    for f in sorted(HERE.glob("*.psv")):
        if f.stem in EXCLUDE:
            continue
        for row in split_rows(f):
            name = row[0]
            key = (name,)
            check(key not in seen, f"试次重复 {name}")
            seen.add(key)
            b, a = old[key], new[key]
            for item in [b, a]:
                if item.get("issues") == ["修复前缺卡"]:
                    check(name.startswith("M2-106."), f"非缺号出现缺卡 {name}")
                else:
                    check([item[k] for k in CASES] == row[1:5], f"开局、操作或预期不符 {name}")
            check(a["ok"] and not a["issues"] and a["checks"] and all(t["ok"] for t in a["checks"]), f"复核未过 {name}")
            code = name.split(".")[0]
            parent = mirrors.get(code, code)
            cards[parent]["cases"].append({
                "id": name, "group": f.stem, "setup": row[1], "action": row[2],
                "plan": row[3], "reason": row[5], "other": code != parent,
                "prior": b["ok"], "issues": b["issues"],
                "trace": [[t["actor"], t["kind"], t["got"]] for t in a["trace"]],
                "checks": pairs_for(name, b, a)
            })
    check(old.keys() == seen == new.keys(), "存在未核验的试次")
    check(all(any(not t["other"] for t in c["cases"]) for c in cards.values()), "个别印号缺少本号独立试次")


def report_totals(cards: list[dict]) -> dict:
    trials = [t for c in cards for t in c["cases"]]
    checks = [r for c in cards for r in c["front"]]
    return {
        "prints": len(cards), "confidence": dict(Counter(c["grade"] for c in cards)),
        "source_note": sum(bool(c["variant"]) for c in cards), "source_reason": sum(bool(c["proof"]) for c in cards),
        "photos": sum(bool(c["picture"]) for c in cards), "pdf": sum(bool(c["pdf"]) for c in cards),
        "sheet": sum(bool(c["sheet"]) for c in cards),
        "front": len(checks), "front_prior": sum(r[3] is not None for r in checks),
        "front_prior_diff": sum(r[2] != r[3] for r in checks if r[3] is not None),
        "front_prior_cards": sum(any(r[2] != r[3] for r in c["front"] if r[3] is not None) for c in cards),
        "trials": len(trials), "assertions": sum(len(t["checks"]) for t in trials),
        "direct": sum(not t["other"] for t in trials), "reprints": sum(t["other"] for t in trials),
        "prior_pass": sum(t["prior"] for t in trials),
        "prior_fail": sum(not t["prior"] for t in trials),
        "prior_changed": sum(any(not t["prior"] for t in c["cases"] if not t["other"]) for c in cards),
        "ui_plans": sum(len(c["gestures"]) for c in cards)
    }


def build(args: argparse.Namespace) -> None:
    cards = cards_from_files()
    baseline = [r for p in args.before for r in read(p)]
    current = read(args.after)
    before_cards = read(args.print_before)
    after_cards = read(args.print_after)
    merge_gestures(cards)
    merge_front(cards, before_cards, after_cards)
    merge_cases(cards, baseline, current, args.effect_map)
    groups = {series: report_totals([c for c in cards.values() if c["id"].startswith(series)])
              for series in ["", "M2", "M3"]}
    files = [*sorted(HERE.glob("*.psv")), HERE / "confidence.tsv", HERE / "run.gd", HERE / "trial.gd", HERE / "printing.gd"]
    hashes = {p.name: sha(p) for p in files}
    hashes["M23Effects.gd"] = sha(args.effect_map)
    bundle = {
        "totals": groups, "files": hashes, "front": {"before": before_cards, "after": after_cards},
        "trials": {"before": baseline, "after": current}
    }
    if args.superseded:
        bundle["superseded"] = json.loads(args.superseded.read_bytes())
    directory = args.out
    directory.mkdir(exist_ok=True, parents=True)
    summary = {"cards": list(cards.values()), "total": groups[""]}
    layout = (HERE / "report_template.html").read_text(encoding="utf-8")
    check(layout.count("__M23_DATA__") == 1, "模板缺少数据位置")
    payload = json.dumps(summary, ensure_ascii=False, separators=(",", ":")).replace("<", r"\u003c")
    (directory / "index.html").write_text(layout.replace("__M23_DATA__", payload), encoding="utf-8")
    (directory / "判据与实测.json").write_text(json.dumps(bundle, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    with (directory / "逐卡汇总.tsv").open("w", encoding="utf-8-sig", newline="") as fp:
        writer = csv.writer(fp, delimiter="\t", lineterminator="\n")
        writer.writerow("编号 名称 属性 法力石徽章 费用 类型 攻 防 特征 关键词 效果 注释 同版索引 证据等级 核对说明 异文 待核 卡面实测项 卡面旧版差异项 本号试次 本号旧版未达 本号现版通过 G2对照试次 定向手势方案".split())
        for c in cards.values():
            direct = [t for t in c["cases"] if not t["other"]]
            writer.writerow([c[x] for x in COLUMNS] + [
                c["grade"], c["proof"], c["variant"], c["caveat"], len(c["front"]),
                sum(r[2] != r[3] for r in c["front"] if r[3] is not None), len(direct),
                sum(not t["prior"] for t in direct), len(direct), len(c["cases"]) - len(direct),
                len(c["gestures"])
            ])
    print(json.dumps(groups, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--before", nargs="+", type=Path, required=True, help="旧版逐效记录，分批时可传多份且不能重号")
    parser.add_argument("--after", type=Path, required=True, help="复测版逐效记录")
    parser.add_argument("--print-before", type=Path, required=True, help="旧版卡面及通用行为记录")
    parser.add_argument("--print-after", type=Path, required=True, help="复测版卡面及通用行为记录")
    parser.add_argument("--superseded", type=Path, help="已重测并替换的旧判据和实值，仅作审计")
    parser.add_argument("--effect-map", type=Path, default=ROOT / "core/M23Effects.gd")
    parser.add_argument("--out", type=Path, default=DEST)
    build(parser.parse_args())
