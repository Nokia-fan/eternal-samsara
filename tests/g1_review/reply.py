#!/usr/bin/env python3
"""G1-50、61 交战响应补测。取同一局面，主动打出法拉度或萤火虫。"""
from argparse import ArgumentParser
from pathlib import Path
import csv
import os
import sys
import tempfile

import replay as r

KEYS = ["50", "61", "61.high", "50.revive"]
CODES = ["50", "61"]


def assess(row):
    k = row["trial"]
    rose = k.startswith("50")
    card, title = ("G1-51", "法拉度") if rose else ("G1-07", "萤火虫")
    p, q = row["after"]["sides"]
    units = {u["id"]: u for u in p["units"]}
    eligible = any(x["phase"] == "COMBAT_SUB" and x["priority"] == 0 and title in x["pick"]
                   for x in row["menus"])
    checks = [(f"交战中选择{title}", True, eligible)]
    if not eligible:
        return checks
    checks.extend([
        (title + "使用进场并留在战区", True, card in units and card not in p["hand"]),
        ("战斗结束，回到行动阶段", ["ACTION", -1, 0],
         [row["after"]["phase"], row["after"]["priority"], row["after"]["chain"]]),
    ])
    if rose:
        checks.append(("己方空手，白玫瑰留墓，不能从墓地自我复活",
                       [0, True, False], [len(p["hand"]), "G1-50" in p["grave"], "G1-50" in units]))
    else:
        checks.extend([
            ("使用萤火虫后的手牌数", 1 if k == "61" else 2, len(p["hand"])),
            ("达尔文德完成一次攻击", 1, units.get("G1-61", {}).get("attacks", 0)),
            ("实际造成战斗伤害时手牌至多两张，另按攻击力追加3伤", 24, q["hp"]),
        ])
    return checks


def record(out, compare=False):
    rows, issues = [], []
    for k in KEYS:
        item = r.e.load_ui(out / "mouse", k)
        if r.e.summarize(item) or any(not hit[-1] for hit in item["hits"]):
            issues.append([k, "界面读数或坐标"])
        if compare:
            other = r.e.load_ui(out / "touch", k)
            fields = r.changes(item, other)
            if fields or r.e.summarize(other) or any(not hit[-1] for hit in other["hits"]):
                issues.append([k, "输入方式差异", fields])
        for name, want, got in assess(item):
            rows.append(dict(trial=k, test=name, want=want, got=got, ok=want == got))
    r.save(out / "reply.json", dict(checks=rows, issues=issues))
    with (out / "reply.csv").open("w", encoding="utf-8-sig", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["原局", "主动响应后的检查", "预期", "实测", "结果"])
        for row in rows:
            writer.writerow([row["trial"], row["test"], r.format_value(row["want"]),
                             r.format_value(row["got"]), "符合" if row["ok"] else "差异"])
    bad = sum(not s["ok"] for s in rows)
    print(f"主动响应 4 局，{len(rows)} 项比对，{bad} 项差异，{len(issues)} 项界面问题")
    return bool(bad or issues)


def main():
    p = ArgumentParser(description=__doc__)
    p.add_argument("--godot")
    p.add_argument("--screens", action="store_true")
    p.add_argument("--compare", action="store_true", help="另测模拟触摸")
    p.add_argument("--strict", action="store_true")
    args = p.parse_args()
    os.umask(0o077)
    engine, version = r.executable(args.godot)
    root = r.ROOT / ".runtime"
    root.mkdir(exist_ok=True)
    out = Path(tempfile.mkdtemp(prefix="g1-reply-", dir=root))
    print("独立响应复测目录", out, flush=True)
    project = r.make_copy(out)
    suite = project / "tests/g1_review"
    r.save(out / "manifest.json", dict(version=version, time=r.stamp(), files=r.manifest(project),
           tests={f.name: r.digest(f) for f in suite.iterdir() if f.suffix in {".py", ".psv", ".gd"}},
           trials=KEYS))
    for mode in (["mouse", "touch"] if args.compare else ["mouse"]):
        r.launch(engine, out, mode, "g1_review/combat_reply", "G1_UI_COMPLETE", KEYS, CODES,
                 touch=mode == "touch", screen=args.screens and mode == "mouse")
    failed = record(out, args.compare)
    return int(args.strict and failed)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, RuntimeError, ValueError, KeyError, r.subprocess.SubprocessError) as exc:
        print(exc, file=sys.stderr)
        sys.exit(2)
