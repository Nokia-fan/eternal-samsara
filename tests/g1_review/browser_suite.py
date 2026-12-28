"""按 12 局重开一次本地浏览器，逐批保存记录，适合全包复测。"""
from argparse import ArgumentParser
from pathlib import Path
import json
import os
import subprocess
import sys
import tempfile

import replay as r


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("web", type=Path, help="web_export.py 输出的 Web 检验目录")
    parser.add_argument("--batch", type=int, default=12)
    parser.add_argument("--panels", action="store_true", help="单测所有卡的详情。需桌面 --panels 已完成")
    parser.add_argument("--photos", default="all", help="all 或逗号分隔的对局试次")
    parser.add_argument("--swipes", type=int, default=2, help="每次详情正文连续上划次数，默认 2")

    parser.add_argument("--chromium")
    parser.add_argument("--resume", type=Path, help="续跑本程序创建的汇总目录，保留完成的批次")
    args = parser.parse_args()
    os.umask(0o077)
    web = args.web.resolve()
    desktop = web.parent
    if args.batch < 1:
        parser.error("每批局数需要大于零")
    if args.swipes < 1:
        parser.error("上划次数需要大于零")

    table = "prints" if args.panels else "scenarios"
    keys = [row[0] for row in r.e.psv(table)]
    source = web / "staging" / "tests" / "g1_review"
    if r.digest(source / "scenarios.psv") != r.digest(r.e.HERE / "scenarios.psv"):
        parser.error("Web 包内的场景与当前用例不符，需使用同批次的桌面副本")
    if args.panels:
        ref = desktop / "panels" / "panels.json"
        if not ref.is_file() or set(r.read(ref)) != set(keys):
            parser.error("缺少同批次的全包详情记录")
    else:
        if r.read(desktop / "manifest.json")["trials"] != keys:
            parser.error("需要全包的桌面复测目录")
    signature = dict(batch=args.batch, panels=args.panels, photos=args.photos, keys=keys,
                     web=r.digest(web / "web.json"), script=r.digest(r.e.HERE / "web_touch.py"))
    if args.panels and args.swipes != 2:
        signature["swipes"] = args.swipes

    out = args.resume.resolve() if args.resume else Path(tempfile.mkdtemp(
        prefix="details-" if args.panels else "arena-", dir=web))
    if args.resume:
        if out.parent != web or r.read(out / "settings.json") != signature:
            parser.error("续跑要求原检验包、参数、用例和脚本一致")
    else:
        r.save(out / "settings.json", signature)
    print("浏览器汇总", out, flush=True)
    reports = {}
    errors = {}
    diffs = {}
    for n in range(0, len(keys), args.batch):
        end = min(len(keys), n + args.batch)
        current = keys[n:end]
        marker = out / (str(n+1) + ".json")
        if marker.is_file():
            folder = web / r.read(marker)["folder"]
        else:
            if not args.panels and any(not (desktop / "mouse" / f"ui-{k}.json").exists() for k in current):
                parser.error("请等待对应的桌面复测完成后使用 --resume 续跑")
            command = [sys.executable, str(r.e.HERE / "web_touch.py"), str(web),
                       "--slice", str(n+1), str(end), "--photos", args.photos]
            if args.panels:
                command.extend(["--panels", "--swipes", str(args.swipes)])
            if args.chromium:
                command.extend(["--chromium", args.chromium])
            log = out / (str(n+1) + ".log")
            with log.open("wb") as stream:
                run = subprocess.run(command, stdout=stream, stderr=subprocess.STDOUT)
            lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
            if run.returncode not in (0, 1) or not lines or "个浏览器场景" not in lines[-1]:
                raise RuntimeError(f"未完成第 {n+1}–{end} 项，查看 {log}")
            folder = Path(next(s for s in lines if s.startswith("触控结果 ")).partition(" ")[2])
        data = r.read(folder / "web-review.json")
        if list(data["cases"]) != current or folder.parent != web:
            raise ValueError(f"批次内容不一致 {folder}")
        for key, item in data["cases"].items():
            reports[key] = folder.name
            if item["diff"]:
                diffs[key] = item["diff"]
        if data["errors"]:
            errors[str(n+1)] = data["errors"]
        if not marker.exists():
            r.save(marker, dict(folder=folder.name))
        print(f"{n+1}–{end} / {len(keys)}，本批报错 {len(data['errors'])}，累计差异 {len(diffs)}", flush=True)
    r.save(out / "summary.json", dict(folders=reports, errors=errors, diffs=diffs))
    return 1 if errors or diffs else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, RuntimeError, ValueError, KeyError, json.JSONDecodeError) as exc:
        print(exc, file=sys.stderr)
        sys.exit(2)
