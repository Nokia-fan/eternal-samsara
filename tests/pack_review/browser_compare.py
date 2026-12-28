"""核对触屏结算、战场 HUD、菜单、真实点触和已有专项判据。"""

from argparse import ArgumentParser
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path
import json
import shlex
import sys


def source(tests, sub, name):
    spec = spec_from_file_location(sub.replace("/", "_"), tests / sub / (name + ".py"))
    module = module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def read(path):
    return json.loads(path.read_text())


def strip_empty_rider_enchant(value):
    if isinstance(value, dict):
        return {k: strip_empty_rider_enchant(v) for k, v in value.items()
                if k != "rider_enchant" or any(v)}
    if isinstance(value, list):
        return [strip_empty_rider_enchant(v) for v in value]
    return value


def compare(a, b):
    fields = ("trial", "id", "aim", "before", "after", "moments", "log", "hp_text", "hud", "readout",
              "inspected", "issues", "hand_selected", "hand_commands", "inspect_commands", "windows_open",
              "resolving", "pile_open", "pile", "pile_labels", "delayed_life", "steps", "menus")
    art, empty_riders, differences = [], [], []
    for field in fields:
        x, y = a.get(field), b.get(field)
        if x == y:
            continue
        if field == "hud":
            def strip_art(hud):
                return [dict(m, board=[{k: v for k, v in u.items() if k != "art"} for u in m["board"]])
                        for m in hud]
        elif field == "inspected":
            def strip_art(cards):
                return [{k: v for k, v in c.items() if k != "art"} for c in cards]
        elif field in ("before", "after", "moments"):
            (empty_riders if strip_empty_rider_enchant(x) == strip_empty_rider_enchant(y)
             else differences).append(field)
            continue
        else:
            differences.append(field)
            continue
        (art if strip_art(x) == strip_art(y) else differences).append(field)
    return dict(fields=differences, art=art, empty_rider_enchant=empty_riders)


def reference(folder, key):
    paths = list(folder.glob(f"run-*/ui-{key}.json"))
    if len(paths) != 1:
        raise ValueError(f"{folder} 下 {key} 有 {len(paths)} 份参考")
    return paths[0]


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    parser.add_argument("touch", type=Path)
    parser.add_argument("desktop", type=Path)
    parser.add_argument("headless", type=Path)
    parser.add_argument("--riders", type=Path, help="可选，同名乘员在独立 X11 检验目录时使用")
    a = parser.parse_args()
    tests = a.project / "tests"
    meta = read(a.touch / "browser.json")
    pack = source(tests, "pack_review", "verify")
    g2 = source(tests, "g2_review", "check_ui")
    m1 = source(tests, "m1_review", "check_ui")
    m23 = source(tests, "m23_review", "verify_ui")
    reprints = source(tests, "pack_review", "reprints")
    g2_specs = g2.load_table("ui_expectations.psv", 2)
    m1_specs = m1.read_table(tests / "m1_review/ui_expectations.psv", 2)
    m23_specs = m23.rows("ui_expect.psv", 2)
    m23_scenes = m23.rows("scenarios.psv", 4)
    for key, value in m1.read_table(tests / "pack_review/more_expect.psv", 3).items():
        m23_specs.setdefault(key, value)
    for key, value in m1.read_table(tests / "pack_review/more_units.psv", 5).items():
        m23_scenes.setdefault(key, value)
    for key, group, _, row, expected in reprints.scenarios():
        if group == "m1":
            m1_specs[key] = expected
        else:
            m23_scenes[key] = row
            m23_specs[key] = expected
    results = {}
    for key in meta["cases"]:
        d = read(a.touch / f"ui-{key}.json")
        common = pack.verify(d)["checks"]
        issues = [r for r in common if not r["ok"]]
        checks = len(common)
        if key in g2_specs:
            spec = g2_specs[key][0]
            issues.extend(g2.matches(d, key, spec))
            checks += len(spec.split())
        if key in m1_specs:
            spec = shlex.split(m1_specs[key][0])
            issues.extend(problem for rule in spec if (problem := m1.compare(d, rule)))
            checks += len(spec)
        if key in m23_specs:
            review = m23.review(d, m23_scenes[key], m23_specs[key])
            issues.extend(review["failures"])
            checks += review["checks"]
        inputs = d["touches"]
        hit_labels = [h[0] for h in d["hits"]]
        if (d["input"] != "touch" or d["driver"] != "web" or len(inputs) != d["browser"]["touch"]
                or [tap[0] for tap in inputs] != hit_labels
                or any(not 0 <= x < meta["viewport"]["width"] or not 0 <= y < meta["viewport"]["height"] for _, x, y in inputs)):
            issues.append("浏览器坐标、Godot 触摸计数与受控动作不一致")
        if d.get("pile_open"):
            issues.append("结算后牌堆未关闭")
        readings = d["browser"].get("preview_readings", [])
        if any(not r["same"] or not r["settled"] for r in readings):
            issues.append("等待后卡图仍为空或检视对象改变")
        if "board_readings" in d:
            observed = d["board_readings"]
            if len(observed) != len(d["hud"]):
                issues.append("战位图像记录与战场读数步数不符")
            for step in observed:
                def slots(phase):
                    return [(x["p"], x["zone"], x["id"]) for x in step[phase]]
                if slots("initial") != slots("settled") or not all(x["ready"] for x in step["settled"]):
                    issues.append("等待后战位卡图仍为空或对象改变")
        desktop = a.riders if a.riders and ".rider" in key else a.desktop
        paths = {label: reference(folder, key) for label, folder in (("x11", desktop), ("headless", a.headless))}
        comparisons = {label: dict(path=str(path.resolve()), **compare(d, read(path))) for label, path in paths.items()}
        results[key] = dict(issues=issues, checks=checks + 2, comparisons=comparisons, hits=len(inputs), received=d["browser"]["touch"],
                            picked=[m["pick"] for m in d["menus"] if m["kind"] != "优先权"],
                            preview_readings=readings, shots=d["shots"])
        print(key, len(inputs), issues, {label: report["fields"] for label, report in comparisons.items()}, flush=True)
    output = dict(**meta, results=results)
    (a.touch / "comparison.json").write_text(json.dumps(output, ensure_ascii=False, indent=2) + "\n")
    return int(bool(meta["errors"]) or any(r["issues"] or any(c["fields"] for c in r["comparisons"].values())
                                         for r in results.values()))


if __name__ == "__main__":
    sys.exit(main())
