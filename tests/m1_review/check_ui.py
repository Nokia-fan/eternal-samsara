#!/usr/bin/env python3
"""用逐项先验判据复核 pack_review 真实控件记录，不会启动游戏或改写战局。"""
import argparse
import csv
import json
from pathlib import Path
import re
import shlex
from collections import Counter

HERE = Path(__file__).resolve().parent
FIELDS = {"l":"hp", "t":"deck", "g":"grave", "s":"stone", "h":"hand", "e":"extra",
          "m":"magic", "f":"formation", "x":"removed", "cost":"mana", "summoned":"summoned",
          "charged":"charged", "counters":"counters"}
RULE = re.compile(r"(?:(before|\d+)\.)?(#?)([A-Za-z_][A-Za-z0-9_.]*)([=+!~^$])(.+)")


def read_table(path, width):
    result = {}
    with path.open(encoding="utf-8", newline="") as src:
        reader = csv.reader(src, delimiter="|")
        next(reader)
        for idx, row in enumerate(reader, start=2):
            if not row or row[0].startswith("#"):
                continue
            if len(row) != width or not row[0] or row[0] in result:
                raise ValueError(f"{path.name} 第 {idx} 行键重复或列数不符")
            result[row[0]] = row[1:]
    return result


def read_evidence(roots):
    traces = {}
    for root in roots:
        current = set()
        for f in sorted(root.glob("**/ui-M1-*.json")):
            key = f.stem[3:]
            if key in current:
                raise ValueError(f"目录中同一试次出现不止一次，请分开传入 {key} {root}")
            current.add(key)
            traces[key] = f
    return traces


def value(trace, frame, key):
    if key in ["menu", "pick"]:
        return [str(x) for m in trace["menus"] if m["kind"] != "优先权"
                for x in (m["options"] if key == "menu" else [m["pick"]])]
    if key in ["step","log","issues"]:
        return trace["steps" if key == "step" else key]
    state = trace["before"] if frame == "before" else (trace["moments"][int(frame)-1] if frame else trace["after"])
    if key in ["active","phase","pending","over","chain","winner","reason"]:
        return state[key]
    side = state["sides"][0 if key[0].islower() else 1]
    name, _, prop = key.partition(".")
    name = name.lower()
    if name in FIELDS:
        return side[FIELDS[name]]
    if name == "u":
        return [u["id"] for u in side["units"]]
    if re.fullmatch(r"[ad][123]",name):
        zone = ("攻" if name[0]=="a" else "防") + name[1]
        unit = next((u for u in side["units"] if u["zone"]==zone), None)
        return unit[prop or "id"] if unit else None
    raise ValueError("未知核对字段 "+key)


def show(v):
    if isinstance(v,list):
        return ",".join(map(str,v)) or "-"
    if isinstance(v,bool):
        return "Y" if v else "N"
    return "-" if v is None or v=="" else str(v)


def compare(trace, cond):
    match = RULE.fullmatch(cond)
    if not match:
        raise ValueError("无法读取核对条件 "+cond)
    frame, size, key, op, expect = match.groups()
    if frame=="0":
        raise ValueError("操作步骤从 1 开始编号")
    found = value(trace,frame,key)
    diff = re.fullmatch(r"(before|\d+)\.([lL])-(\d+)\.([aAdD][123]\.ap)",expect)
    if diff:
        origin, life, at, power = diff.groups()
        expect = str(value(trace,origin,life)-value(trace,at,power))
    if size:
        found = len(found)
    text = show(found)
    if op in "+!":
        if not isinstance(found,list):
            raise ValueError("仅列表支持逐项检查 "+cond)
        equal = (expect in list(map(str,found))) == (op=="+")
    else:
        equal = {"=": text==expect, "~":expect in text, "^":text.startswith(expect),
                 "$":text.endswith(expect)}[op]
    return None if equal else f"{cond}，记录为 {text[:95]}"


def audit(key, scenario, expected, file):
    setup, actions, preference, aim = scenario
    out = {"trial":key, "id":key.split(".")[0], "aim":aim, "expected":expected or "",
           "issues":[], "status":"缺记录"}
    if not expected:
        out["status"]="缺判据"
        return out
    if not file:
        return out
    trace = json.loads(file.read_text(encoding="utf-8"))
    out.update(driver=trace.get("driver",""), input=trace.get("input",""), evidence=file.name)
    origin = file.with_name("scenarios.psv")
    expected_row = [setup,actions,preference,aim]
    if trace.get("trial")!=key or trace.get("aim")!=aim or (origin.is_file() and read_table(origin,5).get(key)!=expected_row):
        out["status"]="旧场景"
        return out
    problems = out["issues"]
    if trace.get("id")!=out["id"] or not trace.get("hits") or not trace.get("steps"):
        problems.append("没有实际控件输入记录或主卡号不符")
    if str(trace.get("driver","")).lower() not in ["headless","x11","windows","wayland","macos"] or trace.get("input") not in ["mouse","touch"]:
        problems.append("缺少实机输入驱动信息")
    if len(trace.get("moments",[]))!=len(actions.split()):
        problems.append("操作步数和中间快照数量不一致")
    if any("无对应操作" in t or "无变幻按钮" in t for t in trace.get("steps",[])):
        problems.append("手势没有命中所需的入口")
    if trace.get("windows_open") or trace.get("resolving") or trace["after"].get("chain") or trace["after"].get("pending"):
        problems.append("结束时仍有未完成结算")
    problems.extend(map(str,trace.get("issues",[])))
    if problems:
        out["status"]="操作未完成"
        return out
    incomplete = False
    for cond in shlex.split(expected):
        try:
            problem = compare(trace,cond)
        except (KeyError, IndexError) as exc:
            problem = f"{cond} 缺快照字段或步次 {exc}"
            incomplete = True
        if problem:
            problems.append(problem)
    out["status"]="字段缺失" if incomplete else ("不符" if problems else "符合")
    return out


def run(roots, scenarios=HERE/"scenarios.psv", rules=HERE/"ui_expectations.psv", match=""):
    tests = read_table(scenarios,5)
    expected = read_table(rules,2)
    traces = read_evidence(roots)
    redundant = set(expected) - set(tests)
    if redundant:
        raise ValueError(f"判据对应的场景已消失 {sorted(redundant)}")
    result = [audit(key,row,expected.get(key,[None])[0],traces.get(key))
              for key,row in tests.items() if re.search(match,key)]
    if not result:
        raise ValueError("没有匹配的复测项")
    return result


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("roots",type=Path,nargs="+",help="一次 pack_review 输出目录。后传入的目录覆盖前面同名试次")
    ap.add_argument("--out",type=Path,help="写入逐条 JSON 复核结论")
    ap.add_argument("--match",default="",help="按试次键正则筛选")
    ap.add_argument("--limit",type=int,default=12)
    args=ap.parse_args()
    result=run(args.roots,match=args.match)
    print("M1 实机判据",len(result),dict(Counter(x["status"] for x in result)))
    bad=[x for x in result if x["status"]!="符合"]
    for x in bad[:args.limit]:
        print(x["trial"],x["status"],"；".join(x["issues"][:3]))
    if args.out:
        args.out.write_text(json.dumps(result,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    return 1 if bad else 0


if __name__=="__main__":
    raise SystemExit(main())
