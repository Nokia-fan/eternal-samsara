"""按每一场独立预期读取 Godot 的 ui-G2-*.json，不修改游戏或测试记录。
python3 tests/g2_review/check_ui.py /绝对路径/实机记录目录 [--partial] [--out 核验.json]
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
CASE = re.compile(r"^G2-\d{2,3}\.[a-z_0-9]+$")
CLAUSE = re.compile(r"^([^=~^!]+)([=~^!])(.*)$")


def load_table(filename: str, width: int) -> dict[str, list[str]]:
    rows = {}
    path = HERE / filename
    for no, line in enumerate(path.read_text(encoding="utf-8").splitlines()[1:], 2):
        if not line or line.startswith("#"):
            continue
        parts = line.split("|")
        if len(parts) != width or not CASE.match(parts[0]) or parts[0] in rows:
            raise ValueError(f"{path.name} 第 {no} 行编号重复或列数错误")
        rows[parts[0]] = parts[1:]
    return rows


def normalized(value) -> str:
    if isinstance(value, list):
        return ",".join(map(str, value)) or "-"
    if isinstance(value, bool):
        return str(value).lower()
    return str(value) or "-"


def key_value(trace: dict, key: str) -> str:
    if key in ("pick", "menu"):
        choices = [m for m in trace["menus"] if m["kind"] != "优先权"]
        items = [m["pick"] for m in choices] if key == "pick" else [opt for m in choices for opt in m["options"]]
        return normalized(items)
    if key == "log":
        return trace["log"]
    parts = key.split(".")
    snap = trace["after"]
    if parts[0].startswith("mid"):
        snap = trace["moments"][int(parts.pop(0)[3:]) - 1]
    if parts[0] in ("p", "q"):
        snap = snap["sides"][int(parts.pop(0) == "q")]
    if parts[0][0] in "ad" and parts[0][1:].isdigit():
        target = parts.pop(0)
        location = ("攻" if target[0] == "a" else "防") + target[1:]
        matches = [u for u in snap["units"] if u["zone"] == location]
        if not matches:
            if parts:
                raise KeyError(f"{location} 没有单位，无法核对 {parts[0]}")
            return "-"
        if not parts:
            return matches[0]["id"]
        snap = matches[0]
    count = parts[-1] == "count"
    for key in parts[:-1] if count else parts:
        snap = snap[int(key)] if key.isdigit() else snap[key]
    return str(len(snap)) if count else normalized(snap)


def matches(trace: dict, target: str, spec: str) -> list[str]:
    notes = []
    after = trace["after"]
    if trace.get("id") != target.split(".")[0] or trace.get("trial") != target:
        notes.append("编号与试次不一致")
    if trace.get("issues"):
        notes.append("操作异常 " + str(trace["issues"]))
    if trace.get("resolving") or trace.get("windows_open") or after.get("pending") or after.get("chain"):
        notes.append("仍在结算或等待选择")
    if not trace.get("steps"):
        notes.append("无实机点击记录")
    for token in spec.split():
        m = CLAUSE.fullmatch(token)
        if not m:
            raise ValueError(f"{target} 断言语法错误 {token}")
        key, operator, expected = m.groups()
        try:
            observed = key_value(trace, key)
        except (KeyError, TypeError, ValueError, IndexError) as exc:
            notes.append(f"{token} 缺少记录 {exc}")
            continue
        passed = {"=": observed == expected, "~": expected in observed,
                  "^": expected not in observed, "!": observed != expected}[operator]
        if not passed:
            notes.append(f"{token} 实际 {observed[:160]}")
    return notes


def main() -> int:
    parser = argparse.ArgumentParser(description="逐试次核验 G2 Godot 界面记录")
    parser.add_argument("runs", nargs="+", type=Path)
    parser.add_argument("--partial", action="store_true", help="只核已产出的试次，其他试次记入未运行")
    parser.add_argument("--out", type=Path)
    args = parser.parse_args()
    expected = load_table("ui_expectations.psv", 2)
    scenarios = load_table("scenarios.psv", 5)
    if expected.keys() != scenarios.keys():
        raise ValueError(f"试次与预期不一致 {sorted(expected.keys() ^ scenarios.keys())}")
    found: dict[str, list[Path]] = {}
    for directory in args.runs:
        if not directory.is_dir():
            raise NotADirectoryError(str(directory))
        for fp in sorted(directory.rglob("ui-G2-*.json")):
            name = fp.stem[3:]
            if name in expected:
                found.setdefault(name, []).append(fp)
    results = []
    missing = []
    failed = 0
    for name, (spec,) in expected.items():
        if name not in found:
            missing.append(name)
            continue
        for fp in found[name]:
            trace = json.loads(fp.read_text(encoding="utf-8"))
            notes = matches(trace, name, spec)
            status = "未达预期" if notes else "达到预期"
            results.append({"trial": name, "trace": str(fp.resolve()), "result": status, "notes": notes})
            if notes:
                failed += 1
                print(name, " | ".join(notes))
    summary = {"registered": len(expected), "recorded": len(found), "runs": len(results),
               "failed": failed, "missing": missing, "results": results}
    if args.out:
        args.out.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"已登记 {len(expected)} 组，实录 {len(found)} 组共 {len(results)} 次，未达预期 {failed} 次，未运行 {len(missing)} 组")
    return int(bool(failed or not found or (missing and not args.partial)))


if __name__ == "__main__":
    raise SystemExit(main())
