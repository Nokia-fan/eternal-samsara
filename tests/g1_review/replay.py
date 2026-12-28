#!/usr/bin/env python3
"""G1 独立复测入口。复制脚本与数据、隔离用户目录，在副本中运行 Godot 4.7。"""
from argparse import ArgumentParser
from collections import Counter
from datetime import datetime
from hashlib import sha256
import csv
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

import expectations as e

ROOT = e.HERE.parents[1]
LEGACY = ("runner print_duel mana_rules turn_end turn_priority effect_chain shift vehicle_arm_destiny "
          "enchant_and_p0 condemn fantasy_ui all_effects ambush g1g2 auto_pass").split()
def stamp():
    return datetime.now().astimezone().isoformat(timespec="seconds")


def read(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def save(path, obj):
    Path(path).write_text(json.dumps(obj, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")


def digest(path):
    return sha256(Path(path).read_bytes()).hexdigest()


def manifest(tree):
    files = [tree / "project.godot"]
    for name in ("core", "scenes", "data"):
        files.extend(p for p in (tree / name).rglob("*") if p.suffix in {".gd", ".tscn", ".tres", ".gdshader", ".json"})
    files += [tree / "tests" / name for name in ("TurnSteps.gd", "test_feedback_ui.gd")]
    files += [tree / "tests" / f"test_{name}.gd" for name in LEGACY if (tree / "tests" / f"test_{name}.gd").is_file()]
    files += list((tree / "archive").glob("G1-*.webp"))
    files += list((tree / "assets" / "reference").glob("*1.22.doc"))
    return {p.relative_to(tree).as_posix(): digest(p) for p in sorted(files)}


def make_copy(out):
    dest = out / "project"
    cache = dest / ".godot"
    cache.mkdir(parents=True)
    for sub in ("core", "scenes", "data", "tests"):
        shutil.copytree(ROOT / sub, dest / sub, ignore=shutil.ignore_patterns("__pycache__", "*.pyc"))
    shutil.copy2(ROOT / "project.godot", dest)
    for file in ("global_script_class_cache.cfg", "uid_cache.bin"):
        p = ROOT / ".godot" / file
        if not p.exists():
            raise FileNotFoundError(f"缺少 {p}，需要已完成 Godot 4.7 导入的本地工程")
        shutil.copy2(p, cache)
    # 只运行 --script，不导入或启动编辑器。引用本地已有贴图和导入缓存。
    for name in ("assets", "archive", "thumbs", "docs", ".godot/imported"):
        src = ROOT / name
        if not src.is_dir():
            raise FileNotFoundError(f"缺少 {src}")
        (dest / name).symlink_to(src, target_is_directory=True)
    return dest


def executable(explicit):
    paths = [explicit] if explicit else [os.environ.get("GODOT"), Path.home() / ".cache/eternal-samsara/godot-4.7",
                                       ROOT / ".runtime/godot-4.7", "godot-4.7", "godot4", "godot"]
    for name in paths:
        path = shutil.which(str(name)) if name else None
        if not path:
            continue
        version = subprocess.check_output([path, "--version"], text=True, timeout=15).strip()
        if version.startswith("4.7."):
            return str(Path(path).resolve()), version
        if explicit:
            raise ValueError(f"需要 Godot 4.7，实际为 {version}")
    raise FileNotFoundError("未找到 Godot 4.7，可用 --godot 指定可执行文件")


def launch(godot, out, stage, script, done, keys, codes, *, screen=False, touch=False, auto=False):
    target = out / stage
    target.mkdir(parents=True)
    if screen:
        (target / "shots").mkdir()
    base = out / "profiles" / stage
    env = dict(os.environ, XDG_DATA_HOME=str(base / "data"), XDG_CONFIG_HOME=str(base / "config"),
               XDG_CACHE_HOME=str(base / "cache"), G1_OUT=str(target), G1_ONLY=",".join(keys),
               G1_CARDS=",".join(codes), G1_TOUCH=str(int(touch)), G1_AUTO=str(int(auto)),
               G1_FRAMES=str(int(screen)), LP_NUM_THREADS="4")
    if screen:
        command = ["xvfb-run", "-a", "-n", str(32000 + os.getpid() % 2000), "-e", str(target / "xvfb.log"), "-s", "-screen 0 1440x900x24 -nolisten tcp", godot,
                   "--rendering-method", "gl_compatibility", "--audio-driver", "Dummy", "--disable-vsync"]
    else:
        command = [godot, "--headless"]
    command += ["--path", str(out / "project"), "--resolution", "1280x720"]
    if done:
        command += ["--fixed-fps", "25"]
    command += ["--script", f"res://tests/{script}.gd"]
    log = target / "godot.log"
    with log.open("wb") as stream:
        proc = subprocess.run(command, env=env, cwd=out, stdout=stream, stderr=subprocess.STDOUT, timeout=1800)
    lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
    if proc.returncode or any("ERROR:" in l for l in lines) or (done and not any(l.startswith(done) for l in lines)):
        raise RuntimeError(f"{stage} 执行异常，退出码 {proc.returncode}，查看 {log}")
    print(f"完成 {stage}", flush=True)


def changes(base, other):
    """排除驱动、输入设备和自动跳过的让过事件，保留其余出牌与状态差异。"""
    fields = ("before", "after", "moments", "log", "hp_text", "hud", "readout", "inspected",
              "issues", "hand_selected", "hand_commands", "inspect_commands", "windows_open", "resolving")
    diff = [key for key in fields if base.get(key) != other.get(key)]
    steps = lambda x: [s for s in x["steps"] if not other["auto"] or "让过优先权" not in s]
    menus = lambda x: [m for m in x["menus"] if not other["auto"] or m["pick"] != "让过优先权"]
    if steps(base) != steps(other):
        diff.append("steps")
    if menus(base) != menus(other):
        diff.append("menus")
    return diff


def selected_cases(ids):
    available = {row[0] for row in e.psv("prints")}
    names = [row[0] for row in e.psv("scenarios")]
    wanted = []
    for item in ids:
        token = item.upper().removeprefix("G1-")
        head, dot, tail = token.partition(".")
        code = head.zfill(2) if head.isdigit() else head
        if code not in available:
            raise ValueError(f"未知 G1 编号 {item}")
        spec = code + dot + tail.lower()
        if spec not in names:
            raise ValueError(f"未知试次 {item}")
        wanted.append(spec)
    # G1-11 的效果放置对照由 G1-08 操作。跨卡同一试次仅执行一次。
    if "11" in wanted:
        wanted.append("08.entry")
    return [name for name in names if not wanted or name in wanted or name.split(".")[0] in wanted]


def manual(godot, out, key):
    profile = out / "manual"
    profile.mkdir()
    env = dict(os.environ, G1_MANUAL=key, G1_OUT=str(profile), LP_NUM_THREADS="4",
               XDG_DATA_HOME=str(profile / "data"), XDG_CONFIG_HOME=str(profile / "config"),
               XDG_CACHE_HOME=str(profile / "cache"))
    return subprocess.call([godot, "--path", str(out / "project"), "--resolution", "1280x720", "--audio-driver", "Dummy",
                            "--rendering-method", "gl_compatibility", "--script", "res://tests/g1_review/manual.gd"],
                           env=env, cwd=out)


def trial_results(keys, rules, primary, compare=(), panels=None):
    codes = list(dict.fromkeys(k.split(".")[0] for k in keys))
    checks = [dict(c, trial="") for c in rules["checks"] if c["id"] in codes]
    meta = {}
    for key in keys:
        row = e.load_ui(primary, key)
        item = dict(hud=e.summarize(row), hits=len(row["hits"]), changes={}, clicks={}, outside=[],
                    steps=len(row["moments"]), shots=len(row["shots"]), skipped={})
        for mode, folder in compare:
            other = e.load_ui(folder, key)
            item["changes"][mode] = changes(row, other)
            item["clicks"][mode] = len(other["hits"])
            item["skipped"][mode] = len(row["hits"]) - len(other["hits"])
            item["outside"] += [mode + " " + h[0] for h in other["hits"] if not h[-1]]
        item["outside"] += [h[0] for h in row["hits"] if not h[-1]]
        meta[key] = item
        for file, _ in row["shots"]:
            if not (Path(primary) / "shots" / file).is_file():
                raise FileNotFoundError(file)
        checks.extend(e.grade(row))
    if panels is not None and set(codes) != set(panels):
        raise ValueError("卡片详情记录不齐")
    return dict(codes=codes, rows=meta, checks=checks, panels=panels)


def flagged(check):
    if check["ok"]:
        return "符合"
    if check["topic"] in ("前置", "版本"):
        return check["topic"]
    if check["id"] == "04" and check["test"] == "特征":
        return "版本"
    return "差异"


def format_value(value):
    if isinstance(value, list):
        return "［" + "、".join(map(format_value, value)) + "］" if value else "空"
    if isinstance(value, bool):
        return "是" if value else "否"
    return str(value) if value not in ("", None) else "无"


def write_results(out, result):
    save(out / "review.json", result)
    with (out / "checks.csv").open("w", encoding="utf-8-sig", newline="") as stream:
        rows = csv.writer(stream)
        rows.writerow(["编号", "层级", "试次", "类别", "检查", "预期", "实测", "比对", "依据"])
        for c in result["checks"]:
            rows.writerow(["G1-" + c["id"], "战场" if c["trial"] else "数据及规则", c["trial"], c["topic"],
                           c["test"], format_value(c["want"]), format_value(c["got"]), flagged(c), c["ref"]])
    counts = Counter(map(flagged, result["checks"]))
    print(f"{len(result['codes'])} 条记录，{len(result['rows'])} 个战场场景，{len(result['checks'])} 项比对")
    print("  ".join(f"{k} {v}" for k, v in counts.items()))
    visual = sum(bool(m["hud"] or m["outside"] or any(m["changes"].values())) for m in result["rows"].values())
    print(f"界面读数、坐标或跨输入差异涉及 {visual} 个场景")
    detail = 0
    if result["panels"] is not None:
        data = list(result["panels"].values())
        missing = sum(not all(p[k] for k in ("visible", "art", "named", "content")) for p in data)
        scroll = [p for p in data if p["scrolls"]]
        detail = missing + sum(not all(p[k]["ok"] for k in ("drag", "input", "wheel", "bar")) for p in scroll)
        print(f"详情加载不全 {missing}，需滚动 {len(scroll)}，"
              f"正文触摸上划到底 {sum(p['input']['ok'] for p in scroll)}，滚轮到底 {sum(p['wheel']['ok'] for p in scroll)}")
        touch = [p["touchscreen_input"] for p in scroll]
        available = sum(p["touchscreen_available"] for p in scroll)
        touch_available = sum(p["available"] for p in touch)
        touch_bottom = sum(p["available"] and p["ok"] for p in touch)
        changed = sum(not p["unchanged"] for p in touch)
        print(f"详情触屏诊断，原环境可用 {available}，启用模拟后可用 {touch_available}，"
              f"上划到底 {touch_bottom}，上划后界面或局面变化 {changed}")
    print(f"明细 {out / 'checks.csv'}")
    return bool(visual or detail or any(not c["ok"] for c in result["checks"]))


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("ids", nargs="*", help="编号如 09 10-SP37 或具体试次如 10.shift，留空跑全包")
    parser.add_argument("--godot", help="Godot 4.7 可执行文件")
    parser.add_argument("--manual", metavar="试次", help="只打开指定试次供手动点选，F5 复位，PgUp / PgDn 切换")
    parser.add_argument("--screens", action="store_true", help="用 Xvfb 运行实窗并保存截图")
    parser.add_argument("--panels", action="store_true", help="另测详情与触摸滚动，含实窗截图")
    parser.add_argument("--compare", action="store_true", help="追加模拟触摸、无响应自动让过两组对照")
    parser.add_argument("--original", action="store_true", help="额外运行项目原有 15 组回归")
    parser.add_argument("--strict", action="store_true", help="含任何不符或待核比对项时返回 1")
    args = parser.parse_args()
    os.umask(0o077)
    if args.manual:
        if any((args.ids, args.screens, args.panels, args.compare, args.original, args.strict)):
            parser.error("--manual 只接受一个试次和可选的 --godot")
        selected_cases([args.manual])
        case = args.manual.upper().removeprefix("G1-")
        head, dot, suffix = case.partition(".")
        keys = [head.zfill(2) + dot + suffix.lower()]
    else:
        keys = selected_cases(args.ids)
    codes = list(dict.fromkeys(k.split(".")[0] for k in keys))
    godot, version = executable(args.godot)
    if (args.screens or args.panels) and not shutil.which("xvfb-run"):
        raise FileNotFoundError("有画面复测需要 xvfb-run")
    (ROOT / ".runtime").mkdir(exist_ok=True)
    out = Path(tempfile.mkdtemp(prefix="g1-review-", dir=ROOT / ".runtime"))
    print(f"隔离复测目录 {out}", flush=True)
    base = make_copy(out)
    save(out / "manifest.json", {"time": stamp(), "version": version, "files": manifest(base),
                                "tests": {p.name: digest(p) for p in (base / "tests/g1_review").iterdir()
                                          if p.suffix in {".py", ".gd", ".psv"}}, "trials": keys})
    if args.manual:
        return manual(godot, out, keys[0])
    launch(godot, out, "rules", "g1_review/rules", "G1_RULES_COMPLETE", keys, codes)
    rules = read(out / "rules/rules.json")
    launch(godot, out, "mouse", "g1_review/arena", "G1_UI_COMPLETE", keys, codes, screen=args.screens)
    compare = []
    if args.compare:
        for mode in ("touch", "auto"):
            launch(godot, out, mode, "g1_review/arena", "G1_UI_COMPLETE", keys, codes, touch=True, auto=mode == "auto")
            compare.append((mode, out / mode))
    panels = None
    if args.panels:
        launch(godot, out, "panels", "g1_review/panels", "G1_PANELS_COMPLETE", keys, codes, screen=True, touch=True)
        panels = read(out / "panels/panels.json")
    if args.original:
        for name in LEGACY:
            launch(godot, out, "original/" + name, "test_" + name, "", keys, codes)
    result = trial_results(keys, rules, out / "mouse", compare, panels)
    deviates = write_results(out, result)
    return int(args.strict and deviates)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, RuntimeError, KeyError, subprocess.SubprocessError) as exc:
        print(f"复测未完整完成，{exc}", file=sys.stderr)
        sys.exit(2)
