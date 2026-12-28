"""在 Godot 公开引擎内以 G2 实卡复用 M1 的场景与预期。
入口只重载测试组的取卡和结果记录，原游戏、试次与断言不变。
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
TESTS = ROOT / "tests"
EXTENDS = 'extends "res://tests/m1_review/law.gd"'

# 下列原组断言本身写死原印条件或编号。保留该角色，再用本号独立场景验证异印。
KEEP = {
    "crew": {"M1-38"},     # 同一试次已分别核对两版巨颚。G2-83 的条件包括载具。
    "entry": {"M1-126"},  # 账目断言核对乘员身上的 M1-126+1；G2-204 由 enchants 单审。
    "light": {"M1-75"},   # 组内据实际 M1-75 跳过秩序回收。G2-102 见 prevention.gd。
}

WRAPPER = '''extends "res://tests/m1_review/%s.gd"
const ALTERNATE := %s

func card(code: Variant) -> CardData:
	var original := super(code)
	if original.id not in ALTERNATE: return original
	var other := CardDatabase.get_card(ALTERNATE[original.id])
	assert(other != null,original.id)
	return other

func check(code: Variant, aim: String, passed: bool, observed: Variant = "") -> void:
	super(code,aim,passed,observed)
	var requested := "M1-%%02d" %% code if code is int else str(code)
	cases[-1]["requested"] = requested
'''


def mapping():
    rows = (TESTS / "pack_review/paired.psv").read_text(encoding="utf-8-sig").splitlines()
    result = {}
    for raw in rows[1:]:
        if not raw or raw.startswith("#"):
            continue
        card, model, *_ = raw.split("|")
        if model.startswith("M1-"):
            assert model not in result and card[:3] == "G2-", raw
            result[model] = card
    assert result
    return result


def suites():
    # proof.gd 核对的是 M1 印面本身。G2 另由 faces.gd 与 print_rules.gd 核对。
    return [src.stem for src in sorted((TESTS / "m1_review").glob("*.gd"))
            if src.stem != "proof" and src.read_text(encoding="utf-8-sig").startswith(EXTENDS)]


def run_group(group, pairs, engine, work):
    if not re.fullmatch("[a-z0-9_]+", group):
        raise ValueError("测试组名无效 " + group)
    script = work / (group + ".gd")
    raw = work / (group + ".json")
    log = work / (group + ".log")
    context = {k: v for k, v in pairs.items() if k not in KEEP.get(group, ())}
    script.write_text(WRAPPER % (group, json.dumps(context)), encoding="utf-8")
    env = os.environ.copy()
    env.update(M1_RESULTS=str(raw), GODOT_SILENCE_ROOT_WARNING="1", OMP_NUM_THREADS="1",
               LP_NUM_THREADS="1", XDG_DATA_HOME=str(work / "data"),
               XDG_CONFIG_HOME=str(work / "config"), XDG_CACHE_HOME=str(work / "cache"))
    with log.open("w", encoding="utf-8") as stream:
        command = [engine,"--path",str(ROOT),"--headless","--audio-driver","Dummy","--script",str(script)]
        proc = subprocess.run(command,stdout=stream,stderr=subprocess.STDOUT,env=env,timeout=90)
    text = log.read_text(encoding="utf-8")
    records = json.loads(raw.read_text()) if raw.exists() else []
    selected = [dict(group=group, **record) for record in records if record["id"].startswith("G2-")]
    errors = [line for line in text.splitlines() if re.search(r"ERROR:|Assertion failed|leaked at exit", line)]
    terminal = proc.returncode != 0 or errors or not records
    if terminal or any(not row["ok"] for row in records):
        print("FAIL", group, len(errors), str(log), flush=True)
        return selected, 1
    return selected, 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    parser.add_argument("--out", type=Path, help="结果目录，默认在项目 .runtime 下新建")
    parser.add_argument("--groups", help="测试组名，逗号分隔，默认全组")
    args = parser.parse_args()
    parent = (args.out or ROOT / ".runtime").resolve()
    parent.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="g2-m1-", dir=parent))
    pairs = mapping()
    allowed = suites()
    groups = args.groups.split(",") if args.groups else allowed
    if not groups or set(groups)-set(allowed):
        parser.error("测试组需选自 " + ",".join(allowed))
    checks = []
    failures = 0
    print(work, flush=True)
    for group in groups:
        rows, failed = run_group(group,pairs,args.godot,work)
        failures += failed
        checks.extend(rows)
    if not checks:
        raise ValueError("无 G2 对照记录")
    (work / "summary.json").write_text(json.dumps(checks,ensure_ascii=False,indent=2), encoding="utf-8")
    print("G2_REPRINT_M1 groups=%d mapped=%d represented=%d checks=%d group_failures=%d" %
          (len(groups),len(pairs),len({row["id"] for row in checks}),len(checks),failures))
    raise SystemExit(1 if failures else 0)


if __name__ == "__main__":
    main()
