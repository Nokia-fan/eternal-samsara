"""按对照页或工作簿的完整用例编号，直接进入对应战场。"""
from argparse import ArgumentParser
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from zipfile import ZipFile
from tempfile import TemporaryDirectory

from browser_compare import strip_empty_rider_enchant
import replay
import suite


def catalog():
    rows = {}
    def add(key, row):
        if key in rows:
            raise ValueError("重复用例 " + key)
        rows[key] = [key] + row[1:]
    for row in replay.read_rows([suite.TESTS / "g1_review/scenarios.psv"]):
        add("G1-" + row[0], row)
    for key, row in suite.cases().items():
        add(key.replace(".", ".extra-", 1) if key.startswith("G1-") else key, row)

    def order(key):
        group, card, rest = re.fullmatch(r"([GMS]\d)-(\d+)(.*)", key).groups()
        return ("G1", *replay.PACKS).index(group), int(card), rest.startswith("-SP"), key.endswith(".base"), rest
    return {k: rows[k] for k in sorted(rows, key=order)}


def main():
    os.umask(0o077)
    p = ArgumentParser(description=__doc__)
    p.add_argument("trial", nargs="?", default="", help="完整用例编号，例如 M1-97.release 或 G1-29.extra-self")
    p.add_argument("--list", action="store_true", help="按印号、卡包或用例前缀列出匹配项")
    p.add_argument("--godot", default=os.getenv("GODOT") or shutil.which("godot") or
                   str(Path.home()/".cache/eternal-samsara/godot-4.7"))
    p.add_argument("--check-keys", action="store_true", help="无头验证 F5、PgDn、PgUp 的切换和初态复位")
    p.add_argument("--check-layouts", type=Path, help="无头比对原始记录.zip 中所有用例的开局快照")
    a = p.parse_args()
    if a.check_layouts and (a.trial or a.list or a.check_keys):
        p.error("--check-layouts 单独使用，另可指定 --godot")
    plan = catalog()
    options = [k for k in plan if k.lower().startswith(a.trial.lower())]
    if a.list:
        for key in options:
            print(key, plan[key][-1])
        return int(not options)
    exact = [k for k in options if k.lower() == a.trial.lower()]
    if a.check_layouts:
        exact = [next(iter(plan))]
    if not exact:
        p.error("请输入完整用例编号。匹配项 " + ("、".join(options[:12]) or "无"))
    key = exact[0]
    godot = shutil.which(a.godot)
    if not godot or not subprocess.check_output([godot, "--version"], text=True).startswith("4.7."):
        p.error("请用 --godot 指定 Godot 4.7")
    work = replay.ROOT / ".runtime"
    work.mkdir(exist_ok=True)
    with TemporaryDirectory(dir=work, prefix="manual-review-") as name:
        out = Path(name)
        snapshot = out / "project"
        replay.snapshot(replay.ROOT, snapshot, replay.ROOT)
        table = snapshot / "tests/g1_review/manual_cases.psv"
        table.write_text(replay.HEADER + "".join("|".join(v)+"\n" for v in plan.values()), encoding="utf-8")
        env = dict(os.environ, G1_MANUAL=key, G1_CHECK_KEYS=str(int(a.check_keys)), G1_OUT=str(out),
                   PACK_CHECK_LAYOUTS=str(int(bool(a.check_layouts))), XDG_DATA_HOME=str(out/"data"), XDG_CONFIG_HOME=str(out/"config"),
                   XDG_CACHE_HOME=str(out/"cache"), TMPDIR=str(out), LP_NUM_THREADS="3")
        cmd = [godot, "--path", str(snapshot), "--resolution", "1280x720", "--audio-driver", "Dummy",
               "--script", "res://tests/pack_review/manual.gd"]
        if a.check_keys or a.check_layouts:
            cmd += ["--headless", "--fixed-fps", "25"]
        else:
            cmd += ["--rendering-method", "gl_compatibility"]
        if a.check_layouts:
            subprocess.run(cmd, cwd=out, env=env, check=True, timeout=2400, stdout=subprocess.DEVNULL)
            records = json.loads((out/"layouts.json").read_bytes())
            if set(records) != set(plan):
                raise ValueError("布置清单与记录的用例编号不同")
            with ZipFile(a.check_layouts) as z:
                bad = []
                for trial in records:
                    stored = json.loads(z.read("current/" + trial + ".json"))["dt"]["before"]
                    # 早期记录对未附着结界的乘员省略空数组。非空数组必须逐乘员完全相同。
                    if strip_empty_rider_enchant(stored) != strip_empty_rider_enchant(records[trial]):
                        bad.append(trial)
                if bad:
                    raise ValueError(f"手动初态与实录有 {len(bad)} 项差异 {bad[:24]}")
            print(f"手动入口 {len(records)} 个初态与实窗记录一致")
            return 0
        print(key, plan[key][-1], flush=True)
        print("建议操作", plan[key][2], plan[key][3], flush=True)
        subprocess.run(cmd, cwd=out, env=env, check=True, timeout=180 if a.check_keys else None)
        if a.check_keys:
            records = json.loads((out/"manual.json").read_text())
            keys = list(plan)
            next_key = keys[(keys.index(key)+1) % len(keys)]
            if ([r["trial"] for r in records] != [key, key, next_key, key] or
                    records[0] != records[1] or records[0] != records[3]):
                raise ValueError("复位或切换未按预期完成")
            print("手动入口通过", key, "→", next_key, "→", key)
    return 0


if __name__ == "__main__":
    sys.exit(main())
