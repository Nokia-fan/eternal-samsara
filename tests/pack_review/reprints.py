#!/usr/bin/env python3
"""以 G2 实际印号交叉执行 M 系列场景。只替换独立印号，原版记录仍归原版。
卡面差异见 paired.psv，费用使用本印，差异边界另有定向回归。"""
import argparse
import importlib.util
import json
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
TESTS = HERE.parent
ROOT = TESTS.parent


def read(path):
    rows = {}
    for line in path.read_text(encoding="utf-8-sig").splitlines()[1:]:
        if not line.strip() or line.startswith("#"):
            continue
        name, *row = line.split("|")
        if name in rows:
            raise ValueError("试次重复 " + name)
        rows[name] = row
    return rows


def reference(group):
    name = "check_ui" if group == "m1" else "verify_ui"
    path = TESTS / (group + "_review") / (name + ".py")
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def pairs():
    return {key: v[0] for key, v in read(HERE / "paired.psv").items()}


def scenarios():
    tables = {}
    for group in ("m1", "m23"):
        family = TESTS / (group + "_review")
        tests = read(family / "scenarios.psv")
        rules = read(family / ("ui_expectations.psv" if group == "m1" else "ui_expect.psv"))
        if group == "m23":
            more = read(HERE / "more_units.psv")
            if set(tests) & set(more): raise ValueError("补充交互用例重名")
            tests.update(more)
            rules.update(read(HERE / "more_expect.psv"))
        if set(tests) != set(rules):
            raise ValueError(f"{group} 场次与判据不一致")
        tables[group] = tests, rules

    for code, edition in pairs().items():
        group = "m1" if edition.startswith("M1-") else "m23"
        tests, rules = tables[group]
        for key, row in tests.items():
            if key.partition(".")[0] != edition:
                continue
            # 同印号连用时，牌库、场上、响应方及预期区位均换成同一 G2 印号。
            pattern = re.compile(r"(?<![A-Za-z0-9-])" + re.escape(edition) + r"(?![0-9-])|(?<=@[pq])" + re.escape(edition) + r"(?![0-9-])")
            # M3-39 的定向试次改为 .return，避免覆盖 .base 起手场。G2 的原有试次键保持稳定。
            suffix = "base" if key == "M3-39.return" else key.split(".", 1)[1]
            target = code + ".pair_" + suffix
            sample = [pattern.sub(code, value) for value in row]
            sample[-1] = "复测 " + edition + " 对应印次，" + sample[-1]
            expected = [pattern.sub(code, value) for value in rules[key]]
            # 同名异文按 G2 本印单独断言，保留 M 包原判据。
            if target == "G2-119.pair_counter":
                sample[2] = sample[2].replace("移回卡组底", "移出游戏")
                sample[3] = "神眷遣使响应一费战魂。G2 送移出区，M2-50 送卡组底"
                expected = ["a1=- A1=* used=0 H=- G=M2-93 r=G1-07 t.n=12", "depth=2"]
            if target == "G2-153.pair_pierce":
                sample[2] = ""
                sample[3] = "G2 原印自动治疗，M2 旧版勘误为触发治疗。对方实际受到二伤，己方恢复二点"
                expected[1] = "absent=治疗"
            if target == "G2-218.pair_defend":
                sample[3] = "检视取虚华并回手攻击者。G2 可选交战双方，M2-97 只可选攻击者"
                expected[1] = "has=我方防1 has=对方攻1"
            yield target, group, key, sample, expected


def supplemental():
    tests = read(HERE / "more_units.psv")
    rules = read(HERE / "more_expect.psv")
    if set(tests) != set(rules): raise ValueError("补充交互判据与场景不匹配")
    return [(k, "m23", k, row, rules[k]) for k, row in tests.items()]


def write_table(dst, cases):
    header = "试次|开局配置|操作|优先点选|检验目的\n"
    dst.write_text(header + "".join("|".join([k] + row) + "\n" for k, _, _, row, _ in cases), encoding="utf-8")


def verify(folder, cases):
    modules = {g: reference(g) for g in ("m1", "m23")}
    files = {f.stem[3:]: f for f in folder.glob("run-*/ui-*.json")}
    results = []
    for k, group, key, row, expected in cases:
        f = files.get(k)
        if not f:
            result = dict(trial=k, passed=False, failures=["缺实际记录"])
        elif group == "m1":
            item = modules[group].audit(k, row, expected[0], f)
            result = dict(trial=k, passed=item["status"] == "符合",
                          failures=item["issues"] or ([] if item["status"] == "符合" else [item["status"]]))
        else:
            result = modules[group].review(json.loads(f.read_text(encoding="utf-8")), row, expected)
        result.update(reference=key, expected=expected)
        results.append(result)
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", type=Path)
    parser.add_argument("--check", type=Path)
    parser.add_argument("--units", action="store_true", help="核对补充的 M2、M3 单位，不替换印号")
    parser.add_argument("--out", type=Path)
    parser.add_argument("--match", default="")
    args = parser.parse_args()
    cases = [item for item in (supplemental() if args.units else scenarios()) if re.search(args.match, item[0])]
    print(f"{len(set(c[0].split('.')[0] for c in cases))} 个印号，{len(cases)} 个交互场景")
    if args.build:
        write_table(args.build, cases)
    if args.check:
        results = verify(args.check, cases)
        if args.out:
            args.out.write_text(json.dumps(results, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        bad = [r for r in results if not r["passed"]]
        print("通过", len(results)-len(bad), "差异或缺场", len(bad))
        for item in bad[:16]:
            print(item["trial"], "，".join(item["failures"][:3]))
        return int(bool(bad))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
