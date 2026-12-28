"""对照两个完整的实卡战场批次。只忽略显示设备、位置、空乘员槽及自动让过的差别。"""
from argparse import ArgumentParser
from collections import Counter
import json
from pathlib import Path
import re
import sys

import replay


def read(path):
    return json.loads(path.read_bytes())


def index(folder):
    report = read(folder / "status.json")
    if report["failed_groups"] or any(not r["done"] or r["errors"] or r["status"] or r["missing"]
                                      for r in report["groups"]):
        raise ValueError(f"批次不完整，请查看 {folder}/status.json")
    rows = list(replay.read_rows([folder / "all.psv"]))
    files = list(folder.glob("run-*/ui-*.json"))
    if not rows or len(files) != len(rows) or len(rows) != report["cases"]:
        raise ValueError("批次记录数与场景表不符")
    plan = {row[0]: row for row in rows}
    records = {f.stem[3:]: f for f in files}
    if len(plan) != len(rows) or records.keys() != plan.keys():
        raise ValueError("编号重复或缺失")
    return plan, records


def may_skip(menu):
    # 有「查看原因」的灰色项没有可执行响应。其余选项即使最终点了让过也必须显示。
    return (menu["kind"] == "优先权" and menu["pick"] == "让过优先权"
            and "让过优先权" in menu["options"]
            and all(t in ("无响应自动让过", "让过优先权") or t.endswith(" · 查看原因")
                    for t in menu["options"]))


def comparable(data, skip_empty):
    # 文件刚从磁盘读取。原件保留完整输入、帧路径与触点。
    value = {k: v for k, v in data.items() if k not in ("driver", "size", "input", "shots", "auto")}
    for state in [data["before"], data["after"], *data["moments"]]:
        for side in state["sides"]:
            for unit in side["units"]:
                if not any(unit.get("rider_enchant", [])):
                    unit.pop("rider_enchant", None)
    value["hits"] = [h[0] for h in data["hits"]]
    if skip_empty:
        passes = [m for m in data["menus"] if m["kind"] == "优先权" and m["pick"] == "让过优先权"]
        def visible(labels):
            recorded = [s for s in labels if re.fullmatch(r"P[01] 让过优先权", s)]
            if recorded != [f'P{m["priority"]} 让过优先权' for m in passes]:
                raise ValueError("让过步骤与席位不符 " + data["trial"])
            pending = iter(passes)
            return [s for s in labels if not re.fullmatch(r"P[01] 让过优先权", s) or not may_skip(next(pending))]
        value["hits"] = visible(value["hits"])
        value["steps"] = visible(data["steps"])
        value["menus"] = [m for m in data["menus"] if not may_skip(m)]
    return value


def audit(left, right, auto):
    plan, first = index(left)
    other, second = index(right)
    if plan != other:
        raise ValueError("开局、操作、优先点选或目的不同，请核对两份 all.psv")
    rows = []
    drivers = Counter()
    for trial in plan:
        a, b = read(first[trial]), read(second[trial])
        if a["auto"] or bool(b["auto"]) != auto:
            raise ValueError("让过设置与 --auto 参数不符 " + trial)
        drivers[str((a["driver"], a["input"], b["driver"], b["input"]))] += 1
        for item in (a, b):
            if (not item["hits"] or not all(h[-1] for h in item["hits"]) or item["issues"]
                    or item["trial"] != trial or item["windows_open"] or item["resolving"]):
                raise ValueError("存在无效输入、未结束窗口或试次不符 " + trial)
        x, y = comparable(a, auto), comparable(b, False)
        changed = sorted(k for k in x.keys() | y.keys() if x.get(k) != y.get(k))
        rows.append(dict(trial=trial, hits=[len(a["hits"]), len(b["hits"])], fields=changed,
                         skipped=len(a["menus"])-len(x["menus"]),
                         priority=sum(m["kind"] == "优先权" for m in y["menus"])))
    return dict(drivers=dict(drivers), auto=auto, total=len(rows), different=sum(bool(v["fields"]) for v in rows),
                hits=[sum(r["hits"][i] for r in rows) for i in (0, 1)],
                skipped=sum(r["skipped"] for r in rows), priority=sum(r["priority"] for r in rows), results=rows)


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("first", type=Path, help="关闭自动让过的基准场景目录")
    parser.add_argument("second", type=Path, help="同一份场景表的另一批次目录")
    parser.add_argument("--auto", action="store_true", help="第二批开启无响应自动让过")
    parser.add_argument("--out", type=Path, required=True)
    a = parser.parse_args()
    result = audit(a.first, a.second, a.auto)
    with a.out.open("x", encoding="utf-8") as f:
        json.dump(result, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print("对照", result["total"], "场，点按", result["hits"], "差异", result["different"])
    return int(bool(result["different"]))


if __name__ == "__main__":
    sys.exit(main())
