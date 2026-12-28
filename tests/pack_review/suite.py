#!/usr/bin/env python3
"""八包独立复测。严格区分基础操作、效果测试和 G1 首轮冻结样本。"""
from argparse import ArgumentParser
from collections import Counter
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

import replay


ROOT = replay.ROOT
TESTS = ROOT / "tests"
SOURCES = [
    "pack_review/scenarios", "pack_review/g1_extra", "g2_review/scenarios",
    "m1_review/scenarios", "m23_review/scenarios", "pack_review/reprints",
    "pack_review/cross_ui", "pack_review/more_units", "pack_review/riders",
]
TABLES = [TESTS / (name + ".psv") for name in SOURCES]


def cases():
    result = {}
    basic = [replay.base_case(v) for v in replay.inspect_cards(ROOT).values()]
    special = list(replay.read_rows(TABLES))
    for row in basic + special:
        if row[0] in result:
            raise ValueError("重复试次 " + row[0])
        result[row[0]] = row
    matrix = Counter(k.split("-")[0] for k in result)
    if (len(basic), len(special)) != (672, 925):
        raise ValueError(f"基础与专项数量变动，需要核实表格 {matrix}")
    return result


def verify(folder, out):
    plan = cases()
    recorded = list(replay.read_rows([folder / "all.psv"]))
    actual = {row[0]: row for row in recorded}
    mismatch = [k for k in sorted(plan.keys() | actual.keys()) if actual.get(k) != plan.get(k)]
    if mismatch or len(recorded) != len(plan):
        raise ValueError(f"试次或布置与当前版本不符 {len(mismatch)} 例 {mismatch[:8]}")
    report = json.loads((folder / "status.json").read_text(encoding="utf-8"))
    if (report["failed_groups"] or report["cases"] != len(plan)
            or not report["groups"] or any(g["status"] or not g["done"] or g["missing"] or g["errors"]
                                          for g in report["groups"])):
        raise ValueError("批次没有完整结束，请保留现场并检查 status.json")
    out.mkdir(parents=True, exist_ok=False)
    todo = {
        "verify": ("pack_review/verify.py",),
        "g2": ("g2_review/check_ui.py",),
        "m1": ("m1_review/check_ui.py",),
        "m23": ("m23_review/verify_ui.py",),
        "reprints": ("pack_review/reprints.py", "--check"),
        "more": ("pack_review/reprints.py", "--units", "--check"),
    }
    checks = {}
    for name, (script, *flags) in todo.items():
        command = [sys.executable, str(TESTS / script), *flags, str(folder),
                   "--output" if name == "m23" else "--out", str(out / (name + ".json"))]
        log = out / (name + ".log")
        with log.open("wb") as stream:
            process = subprocess.run(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT)
        lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
        checks[name] = process.returncode
        print(name, (lines or ["无输出"])[0])
        if process.returncode:
            print("检查", log)
    if any(checks.values()):
        return 1
    def rows(name):
        data = json.loads((out / (name + ".json")).read_text(encoding="utf-8"))
        return data["results"] if isinstance(data, dict) else data
    detail = rows("verify")
    coverage = Counter(r["trial"] for name in todo if name != "verify" for r in rows(name))
    # verify.py 同时核对 S 套组、G1 增补、跨包反例及同名乘员，不把通用 HUD 检查算作效果验证。
    for trial in plan:
        if not trial.endswith(".base") and (trial.startswith(("G1-", "S1-", "S2-", "S3-"))
                                            or trial.startswith("M1-117.rider")
                                            or trial in {"G2-155.keep", "G2-155.self", "G2-218.guard"}):
            coverage[trial] += 1
    if set(coverage) != {k for k in plan if not k.endswith(".base")} or any(v != 1 for v in coverage.values()):
        raise ValueError("专项判据未覆盖全部试次或重复归类")
    summary = dict(total=len(plan), basic=len(plan)-len(coverage), special=len(coverage),
                   prints=len({k.partition(".")[0] for k in plan}),
                   checks=sum(len(r["checks"]) for r in detail),
                   observations=dict(Counter(r["observation"] for r in detail)))
    (out / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
    print("八包复测", summary)
    print("判据和实测", out)
    return 0


def check_mode(folder, out, reference):
    if not reference:
        return verify(folder, out)
    # 自动让过不弹出空优先权面板。仅从弹层读取连锁深度会漏掉最后一次入链。
    # 先在完整手动批次核对全部断言，再逐场核实自动批次只略去无操作窗口。
    import compare_inputs
    out.mkdir(parents=True, exist_ok=False)
    if verify(reference.resolve(), out / "baseline"):
        return 1
    result = compare_inputs.audit(reference.resolve(), folder, True)
    (out / "automatic.json").write_text(json.dumps(result, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
    print("自动让过", result["total"], "场，略过空窗口", result["skipped"],
          "保留优先权窗口", result["priority"], "差异", result["different"])
    return int(bool(result["different"]))


def main():
    os.umask(0o077)
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, help="新批次目录。仅核验时指定新建的判据目录")
    parser.add_argument("--verify", type=Path, help="核验已有的完整批次，不启动游戏")
    parser.add_argument("--auto-reference", type=Path, help="开启无响应自动让过，并与指定的手动让过批次逐项对照")
    parser.add_argument("--godot", default=os.environ.get("GODOT"))
    parser.add_argument("--jobs", type=int, default=3)
    parser.add_argument("--screen", action="store_true", help="使用 Xvfb 和 1280×720 实窗，另存过程截图")
    args = parser.parse_args()
    if args.jobs < 1:
        parser.error("并行数需为正整数")
    if args.verify:
        folder = args.verify.resolve()
        dest = args.out.resolve() if args.out else folder / "verification"
        return check_mode(folder, dest, args.auto_reference)
    cases()
    if args.out:
        folder = args.out.resolve()
    else:
        work = ROOT / ".runtime"
        work.mkdir(exist_ok=True)
        folder = Path(tempfile.mkdtemp(dir=work, prefix="eight-packs-")) / "trial"
    print("隔离副本", folder, flush=True)
    options = [sys.executable, str(replay.HERE / "replay.py"), "--src", str(ROOT),
               "--out", str(folder), "--basic", "--touch", "--jobs", str(args.jobs),
               "--packs", "G1," + ",".join(replay.PACKS)]
    if args.godot:
        options += ["--godot", args.godot]
    if args.screen:
        options.append("--screen")
    if args.auto_reference:
        options.append("--auto")
    subprocess.run(options + [str(p) for p in TABLES], cwd=ROOT, check=True)
    return check_mode(folder, folder / "verification", args.auto_reference)


if __name__ == "__main__":
    sys.exit(main())
