#!/usr/bin/env python3
"""用同一份场景表在指定项目的只读快照上运行 DuelArena，产物写入独立目录。"""
import argparse
import concurrent.futures
import csv
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
HEADER = "试次|开局配置|操作|优先点选|检验目的\n"
PACKS = ("G2", "S1", "S2", "S3", "M1", "M2", "M3")


def inspect_cards(src):
    cards = {}
    for filename in ("g1g2", "classic_and_packs", "prints", "m_series", "expansion"):
        for c in json.loads((src / "data/cards" / (filename + ".json")).read_text()):
            if c["id"].split("-")[0] in PACKS:
                cards[c["id"]] = c
    return cards


def base_case(c):
    code = c["id"]
    # 记录真实入手和出牌入口。有额外条件的效果另用定向场景复核。
    header = c.get("effect", "").split("\n")[0]
    if c.get("extra") or "额外构筑" in header or c["type"] == "阵型":
        return [code+".base", "e=* f=000111222333444555", "extra", c["name"], "观察额外卡组的可用指令与放置条件"]
    if c["type"] in ("战魂", "载具"):
        return [code+".base", "h=* A=13 D=07", "deploy", "", "按印刷门槛从手牌部署，观察进场及战位显示"]
    return [code+".base","h=* a=13 d=63 A=32 D=07 M=18 g=13,63","cast","","从手牌点用，观察目标、结算与区域去向"]


def read_rows(paths):
    for path in paths:
        with path.open(encoding="utf-8-sig") as stream:
            header = next(stream)
            if header.count("|") != 4:
                raise ValueError(str(path))
            for i, line in enumerate(stream, 2):
                if not line.strip() or line.startswith("#"):
                    continue
                row = line.strip().split("|")
                if len(row) != 5:
                    raise ValueError(f"{path}:{i}, {line}")
                yield row


def snapshot(src, dst, media):
    (dst / ".godot").mkdir(parents=True)
    for directory in ("core", "scenes", "data", "tests"):
        shutil.copytree(src / directory, dst / directory, ignore=shutil.ignore_patterns("*.pyc","__pycache__","*.rej","*.orig"))
    if (src / "tools/wheel/engine").is_dir():
        shutil.copytree(src / "tools/wheel/engine", dst / "tools/wheel/engine")
    audit = src / "tools/audit_priority_rules.gd"
    if audit.is_file():
        # test_rule_interactions 和 test_turn_extras 继承该场景树。
        (dst / "tools").mkdir(exist_ok=True)
        shutil.copy2(audit, dst / "tools" / audit.name)
    for test in (HERE, HERE.parent / "g1_review"):
        shutil.copytree(test, dst / "tests" / test.name, dirs_exist_ok=True, ignore=shutil.ignore_patterns("__pycache__"))
    for filename in ("project.godot", ".godot/global_script_class_cache.cfg", ".godot/uid_cache.bin"):
        shutil.copy2(src / filename, dst / filename)
    for directory in ("assets", "archive", "thumbs", "docs", ".godot/imported"):
        origin = src / directory if (src / directory).is_dir() else media / directory
        (dst / directory).symlink_to(origin.resolve(), target_is_directory=True)


def run_worker(job):
    number, lines, folder, gd, mode, screen, auto = job
    dst = folder / f"run-{number:03}"
    dst.mkdir()
    (dst / "tmp").mkdir()
    table = dst / "scenarios.psv"
    table.write_text(HEADER + "".join("|".join(row)+"\n" for row in lines), encoding="utf-8")
    if screen:
        (dst / "shots").mkdir()
    env = dict(os.environ, TMPDIR=str(dst/"tmp"), G1_OUT=str(dst), PACK_SCENARIOS=str(table),
               G1_TOUCH=str(int(mode == "touch")), G1_AUTO=str(int(auto)), G1_FRAMES=str(int(screen)),
               XDG_CONFIG_HOME=str(dst / "config"), XDG_DATA_HOME=str(dst / "data"),
               XDG_CACHE_HOME=str(dst / "cache"), LP_NUM_THREADS="3", GODOT_SILENCE_ROOT_WARNING="1")
    cmd = ["xvfb-run","-n",str(1000+(os.getpid()%2500)*10+number),"-a","-e",str(dst/"xvfb.log"),"-s","-screen 0 1440x900x24 -nolisten tcp",gd,"--rendering-method","gl_compatibility",
           "--audio-driver","Dummy","--disable-vsync"] if screen else [gd,"--headless"]
    cmd += ["--path",str(folder / "project"),"--resolution","1280x720","--fixed-fps","25",
            "--script","res://tests/pack_review/arena.gd"]
    log = dst / "godot.log"
    with log.open("wb") as stream:
        try:
            ret = subprocess.run(cmd,env=env,cwd=dst,stdout=stream,stderr=subprocess.STDOUT,
                                 timeout=90 + len(lines)*(45 if screen else 8)).returncode
        except subprocess.TimeoutExpired:
            ret = 124
    data = log.read_text(errors="replace").splitlines()
    errors = [line[:230] for line in data if "ERROR:" in line]
    missing = [row[0] for row in lines if not (dst / ("ui-"+row[0]+".json")).is_file()]
    complete = "PACK_UI_COMPLETE "+str(len(lines)) in data
    return {"group":number, "status":ret, "done":complete, "cases":len(lines),
            "errors":len(errors), "first":errors[:2], "missing":missing, "log":str(log)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tables",nargs="*",type=Path)
    parser.add_argument("--src",type=Path,default=ROOT)
    parser.add_argument("--media",type=Path,default=ROOT)
    parser.add_argument("--out",type=Path)
    parser.add_argument("--basic",action="store_true")
    parser.add_argument("--packs",default=",".join(PACKS))
    parser.add_argument("--only",default="")
    parser.add_argument("--match",default="")
    parser.add_argument("--jobs",type=int,default=3)
    parser.add_argument("--batch",type=int,default=28)
    parser.add_argument("--screen",action="store_true")
    parser.add_argument("--touch",action="store_true")
    parser.add_argument("--auto",action="store_true")
    parser.add_argument("--godot",default=os.getenv("GODOT",str(Path.home()/".cache/eternal-samsara/godot-4.7")))
    args = parser.parse_args()
    src = args.src.resolve()
    version = subprocess.check_output([args.godot,"--version"], text=True).strip()
    if not version.startswith("4.7."):
        raise SystemExit("需要已导入的 Godot 4.7 工程")
    out = args.out
    if not out:
        (ROOT/".runtime").mkdir(exist_ok=True)
        out = Path(tempfile.mkdtemp(prefix="pack-review-",dir=ROOT/".runtime"))
    else:
        out = out.resolve()
        out.mkdir(mode=0o700,parents=True)
    cards = inspect_cards(src)
    tables = args.tables or ([] if args.basic else [HERE / "scenarios.psv"])
    packs = set(args.packs.split(","))
    only = set(args.only.split(",")) if args.only else None
    rows = [base_case(c) for c in cards.values()] if args.basic else []
    rows.extend(read_rows(tables))
    rows = [row for row in rows if row[0].split("-")[0] in packs and
            (not only or row[0] in only or row[0].split(".")[0] in only) and re.search(args.match,row[0])]
    assert rows and len({r[0] for r in rows}) == len(rows), "场景缺失或编号重复"
    assert not any("/" in r[0] or "\\" in r[0] for r in rows)
    snapshot(src,out / "project",args.media)
    manifest = {}
    for directory in ("core", "scenes", "data", "tests/pack_review", "tests/g1_review"):
        for path in sorted((out / "project" / directory).rglob("*")):
            if path.is_file() and path.suffix in (".gd",".tscn",".json",".py",".psv",".jpg"):
                manifest[str(path.relative_to(out/"project"))] = hashlib.sha256(path.read_bytes()).hexdigest()
    (out / "sha256.json").write_text(json.dumps(manifest,ensure_ascii=False,indent=2))
    (out / "all.psv").write_text(HEADER+"".join("|".join(row)+"\n" for row in rows),encoding="utf-8")
    print(f"{out}  {len(rows)} 例",flush=True)
    size = min(args.batch,(len(rows)+args.jobs-1)//args.jobs)
    jobs = [(i//size,rows[i:i+size],out,args.godot,"touch" if args.touch else "mouse",args.screen,args.auto)
            for i in range(0,len(rows),size)]
    start = time.monotonic()
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as executor:
        results = list(executor.map(run_worker,jobs))
    errors = [v for v in results if v["status"] or v["errors"] or v["missing"] or not v["done"]]
    report = {"groups":results,"engine":version,"time_s":round(time.monotonic()-start,2),
              "cases":len(rows),"failed_groups":len(errors)}
    (out/"status.json").write_text(json.dumps(report,ensure_ascii=False,indent=2))
    print(f'{len(rows)} 例，用时 {report["time_s"]} 秒，异常组 {len(errors)}')
    if errors:
        print(errors[0]["log"],errors[0]["first"])
        raise SystemExit(1)


if __name__ == "__main__":
    main()
