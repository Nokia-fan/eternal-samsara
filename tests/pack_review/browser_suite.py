"""分批复测实卡触屏。完成的批次只复核记录，不重放已保存的动作。"""
import argparse
import concurrent.futures
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile


HERE = Path(__file__).resolve().parent


def read(path):
    return json.loads(path.read_bytes())


def save(path, data):
    temp = path.with_suffix(".part")
    temp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temp.replace(path)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def verify(d, key_list, snapshot, desktop, headless):
    capture = read(d / "browser.json")
    if capture["cases"] != key_list:
        raise ValueError("本批操作记录不完整 " + str(d))
    cmd = [sys.executable, str(HERE / "browser_compare.py"), str(snapshot), str(d),
           str(desktop), str(headless)]
    with (d / "check.log").open("wb") as log:
        result = subprocess.run(cmd, stdout=log, stderr=subprocess.STDOUT)
    if not (d / "comparison.json").is_file():
        raise ValueError("检查未产生判据，请看 " + str(d / "check.log"))
    doc = read(d / "comparison.json")
    problems, art = [], []
    for key in key_list:
        row = doc["results"][key]
        if row["issues"] or any(x["fields"] for x in row["comparisons"].values()):
            problems.append(key)
        if any(x["art"] for x in row["comparisons"].values()):
            art.append(key)
        if not row["shots"] or not all((d / "shots" / p).is_file() for p, _ in row["shots"]):
            raise ValueError("缺现场图 " + key)
    return dict(count=len(key_list), folder=d.name, errors=doc["errors"], code=result.returncode,
                problems=problems, art=art, checks=sum(r["checks"] for r in doc["results"].values()))


def main():
    os.umask(0o077)
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("snapshot", type=Path, help="导出副本的工程目录")
    p.add_argument("web", type=Path, help="browser_build.py 产物目录")
    p.add_argument("desktop", type=Path, help="X11 桌面批次")
    p.add_argument("headless", type=Path, help="无头对照批次")
    p.add_argument("out", type=Path, help="新目录，续跑时指定原批次目录")
    p.add_argument("--jobs", type=int, default=2)
    p.add_argument("--batch", type=int, default=18)
    p.add_argument("--chromium", default="/usr/bin/chromium")
    p.add_argument("--resume", action="store_true")
    p.add_argument("--only", help="逗号分隔的指定试次")
    p.add_argument("--skip-sample", action="store_true", help="只运行默认 17 例以外的专项，需另保留快测记录")
    a = p.parse_args()
    if a.jobs < 1 or a.batch < 1:
        p.error("分组大小和并行数都需为正")
    meta = read(a.web / "web.json")
    keys = meta["cases"]
    if not keys or len(keys) != len(set(keys)):
        p.error("构建清单为空或试次重复")
    if a.only:
        requested = set(a.only.split(","))
        if requested - set(keys):
            p.error("未导出 " + ", ".join(sorted(requested-set(keys))))
        keys = [k for k in keys if k in requested]
    if a.skip_sample:
        from browser_build import CASES
        keys = [k for k in keys if k not in CASES]
    if not keys:
        p.error("选中 0 例")
    if any(digest(a.web / "out" / name) != h for name, h in meta["files"].items()):
        p.error("Web 产物与清单不一致")
    plan = dict(web=digest(a.web / "web.json"), keys=keys, batch=a.batch, chromium=a.chromium,
                driver=digest(HERE / "browser_touch.py"))
    base = a.out.resolve()
    config = base / "settings.json"
    if a.resume:
        if read(config) != plan:
            p.error("引擎包、驱动、浏览器或试次有变，请另建批次")
    else:
        base.mkdir(parents=True)
        save(config, plan)
    parts = [(offset, keys[offset:offset+a.batch]) for offset in range(0, len(keys), a.batch)]

    def run(job):
        start, selected = job
        prefix = f"part-{start:04d}-"
        for d in sorted(base.glob(prefix+"*"), reverse=True):
            if not (d / "browser.json").is_file():
                continue
            capture = read(d / "browser.json")
            if capture["cases"] == selected and not capture["errors"]:
                return verify(d, selected, a.snapshot, a.desktop, a.headless)
        # 每次尝试都使用新目录，失败实录留在原位。
        parent = Path(tempfile.mkdtemp(prefix=prefix, dir=base))
        cmd = [sys.executable, "-u", str(HERE / "browser_touch.py"), str(a.snapshot),
               str(a.web), str(parent), *selected, "--chromium", a.chromium, "--read-preview"]
        with (parent / "touch.log").open("wb") as log:
            result = subprocess.run(cmd, stdout=log, stderr=subprocess.STDOUT)
        if result.returncode and not (parent / "browser.json").exists():
            raise RuntimeError("触控程序退出，请看 " + str(parent / "touch.log"))
        return verify(parent, selected, a.snapshot, a.desktop, a.headless)

    progress = {}
    with concurrent.futures.ThreadPoolExecutor(a.jobs) as pool:
        queue = {pool.submit(run, job): job[0] for job in parts}
        for task in concurrent.futures.as_completed(queue):
            start = queue[task]
            try:
                entry = task.result()
            except (RuntimeError, ValueError, OSError, KeyError) as exc:
                entry = dict(code=-1, count=0, errors=[str(exc)])
            progress[start] = entry
            save(base / "summary.json", [progress[k] for k in sorted(progress)])
            n = sum(v["count"] for v in progress.values())
            print(f"{n} / {len(keys)}，起点 {start}，程序 {entry['code']}，"
                  f"异常 {len(entry.get('problems', []))}，卡图读数差异 {len(entry.get('art', []))}", flush=True)
            if len(progress) >= a.jobs and not n:
                for pending in queue:
                    pending.cancel()
                raise RuntimeError("各并发组均未生成实录，请检查触控日志")
    return int(any(v["code"] or v.get("problems") or v.get("art") or v.get("errors") for v in progress.values()))


if __name__ == "__main__":
    sys.exit(main())
