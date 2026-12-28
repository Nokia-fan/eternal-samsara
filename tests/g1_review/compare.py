#!/usr/bin/env python3
"""对照本次快照与一次完整或局部复测。默认读取报告内的原始记录，输出只写入复测目录。"""
from argparse import ArgumentParser
from collections import Counter
from pathlib import Path
import csv
import hashlib
import json
import os
import sys
import zipfile

import replay as r

DEFAULT = r.ROOT / "deliverables" / "G1逐卡检验" / "原始记录.zip"


def load_pair(where, label):
    if where.is_dir():
        data, manifest = (r.read(where / name) for name in ("review.json", "manifest.json"))
    else:
        with zipfile.ZipFile(where) as z:
            hashes = {s[66:]: s[:64] for s in z.read("SHA256SUMS").decode("utf-8").splitlines()}
            blobs = []
            for name in ("review.json", "manifest.json"):
                entry = label + "/" + name
                blob = z.read(entry)
                if hashlib.sha256(blob).hexdigest() != hashes[entry]:
                    raise ValueError("压缩记录的校验值不一致 " + entry)
                blobs.append(json.loads(blob))
            data, manifest = blobs
    if not data["checks"] or list(data["rows"]) != manifest["trials"] or not data["codes"]:
        raise ValueError("缺少完整运行记录")
    return data, manifest


def key(item):
    # 09 的实际选中对象随合法选项变化，卡号、试次、分支并列比较。
    test = item["test"]
    if item["trial"] == "09.sanctuary" and test in (
            "未破坏魔法不得抽牌", "只剩合法2费目标时破坏魔力种子并抽一"):
        test = "按实际选中对象核对抽牌"
    return item["id"], item["trial"], test


def keyed(rows):
    index = {}
    for row in rows:
        ident = key(row)
        if ident in index:
            raise ValueError("同一检查重复 " + str(ident))
        index[ident] = row
    return index


def result(old, new):
    if old is None:
        return "新增检查"
    if new is None:
        return "缺检查"
    if old["want"] != new["want"] or old["test"] != new["test"]:
        return "分支或预期变化"
    if (old["topic"], old["ref"]) != (new["topic"], new["ref"]):
        return "依据变化"
    if old["ok"] != new["ok"]:
        return "转为符合" if new["ok"] else "原符合转不符"
    return "读数变化" if old["got"] != new["got"] else "未变化"


def compare(base, new):
    codes, trials = set(new["codes"]), set(new["rows"])
    a = keyed(row for row in base["checks"] if row["id"] in codes and
              (not row["trial"] or row["trial"] in trials))
    b = keyed(new["checks"])
    if not a.keys() & b.keys():
        raise ValueError("没有相同的复测项目")
    for ident in dict.fromkeys([*b, *a]):
        left, right = a.get(ident), b.get(ident)
        status = result(left, right)
        values = [status, "G1-" + ident[0], ident[1] or "数据及规则"]
        for item in [left, right]:
            values.extend([r.flagged(item), item["test"], r.format_value(item["want"]),
                           r.format_value(item["got"])] if item else [""] * 4)
        yield values


def action_table(path, label, where, common, output):
    """用实际菜单和点按查出判据未变化的交互差别。"""
    def brief(menu):
        return "\n".join(f"{m['kind']}　{' / '.join(m['options'])}　→ {m['pick']}" for m in menu)

    def cell(text):
        return ("'" if text.lstrip().startswith(("=", "-", "+", "@")) else "") + text

    rows = []
    if output.exists():
        raise FileExistsError(output)
    archive = None
    try:
        if path.is_file():
            archive = zipfile.ZipFile(path)
            sums = {s[66:]: s[:64] for s in archive.read("SHA256SUMS").decode().splitlines()}
        for k in common:
            if not k or "/" in k or "\\" in k or ".." in k:
                raise ValueError("试次名无效")
            if archive is None:
                base = r.e.load_ui(path / "mouse", k)
            else:
                name = f"{label}/mouse/ui-{k}.json"
                data = archive.read(name)
                if hashlib.sha256(data).hexdigest() != sums[name]:
                    raise ValueError("原始轨迹校验失败 " + k)
                base = json.loads(data)
            new = r.e.load_ui(where / "mouse", k)
            fields = r.changes(base, new)
            if fields:
                rows.append(list(map(cell, [
                    k, "、".join(fields), "变化" if "after" in fields else "相同",
                    " → ".join(base["steps"]), " → ".join(new["steps"]),
                    brief(base["menus"]), brief(new["menus"]),
                ])))
    finally:
        if archive is not None:
            archive.close()
    with output.open("x", encoding="utf-8-sig", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["试次", "变化字段", "最终局面", "原操作", "新操作", "原菜单", "新菜单"])
        writer.writerows(rows)
    print(f"对照两版共同的 {len(common)} 局，{len(rows)} 局有操作或状态变化，明细 {output}")


def same_layout(old, cur, base):
    key = "scenarios.psv"
    if not base.is_file():
        return False
    with zipfile.ZipFile(base) as z:
        if "first/" + key not in z.namelist():
            return False
        a, b = z.read("first/" + key), z.read("tests/g1_review/" + key)
    if hashlib.sha256(a).hexdigest() != old["tests"].get(key):
        return False
    if hashlib.sha256(b).hexdigest() != cur["tests"].get(key):
        return False
    return [x.split(b"|")[:4] for x in a.splitlines()] == [x.split(b"|")[:4] for x in b.splitlines()]


def main():
    p = ArgumentParser(description=__doc__)
    p.add_argument("batch", type=Path, help="新的复测目录，含 review.json 和 manifest.json")
    p.add_argument("--base", type=Path, default=DEFAULT, help="原始记录.zip 或另一复测目录")
    p.add_argument("--previous", action="store_true", help="以压缩包中合入前的 previous 为参照")
    p.add_argument("--output", type=Path, help="自选未使用的 CSV 路径")
    p.add_argument("--actions", type=Path, help="附加输出菜单和战果发生变化的试次，指定另一个未使用的 CSV 路径")
    args = p.parse_args()
    if args.previous and args.base.is_dir():
        p.error("--previous 只适用于报告的原始记录.zip")
    if not args.batch.is_dir():
        p.error("请提供已完成的自动复测目录")
    base, old = load_pair(args.base, "previous" if args.previous else "current")
    new, cur = load_pair(args.batch, "current")
    rows = list(compare(base, new))
    tests = ["prints.psv", "scenarios.psv", "rules.gd", "arena.gd", "fixture.gd", "expectations.py"]
    diff = [x for x in tests if old["tests"].get(x) != cur["tests"].get(x)]
    if "scenarios.psv" in diff and same_layout(old, cur, args.base):
        diff.remove("scenarios.psv")
        print("场景表仅修订目的描述，前四列相同。")
    if diff:
        print("注意，复测布置或判据文件有变化，需人工核对", "、".join(diff))
    out = args.output or args.batch / "G1复测对照.csv"
    os.umask(0o077)
    if args.actions:
        if out.exists() or args.actions.resolve() == out.resolve():
            p.error("需要两个不同且未使用的 CSV 路径")
        common = [k for k in new["rows"] if k in base["rows"]]
        action_table(args.base, "previous" if args.previous else "current", args.batch, common, args.actions)
    with out.open("x", newline="", encoding="utf-8-sig") as f:
        writer = csv.writer(f)
        writer.writerow(["变化", "编号", "试次", "原判定", "原检查", "原预期", "原实测",
                         "新判定", "新检查", "新预期", "新实测"])
        for row in rows:
            writer.writerow([("'" + x if x.lstrip().startswith(("=", "+", "-", "@")) else x)
                             for x in row])
    print(old["time"], "→", cur["time"])
    counts = Counter(row[0] for row in rows)
    print(f"仅比较本次 {len(new['codes'])} 条记录和 {len(new['rows'])} 个试次，合计 {len(rows)} 行")
    print("　".join(k + " " + str(n) for k, n in counts.items()))
    print("对照表", out)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, KeyError, ValueError, TypeError, zipfile.BadZipFile) as exc:
        print(exc, file=sys.stderr)
        sys.exit(2)
