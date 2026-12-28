"""导出本地触屏检验包。默认用七包快测，也可载入完整效果专项。"""

from argparse import ArgumentParser
from pathlib import Path
import os
import shutil
import subprocess
import sys


CASES = """
G2-40.extra G2-198.swap G2-197.repel
S1-05.search S1-06.draw
S2-03.search S2-06.arm
S3-03.place S3-06.release
M1-117.rider1 M1-117.rider2 M1-116.swarm M1-129.counter
M2-88.maximum M2-81.mount
M3-104.pierce M3-29.multiple
""".split()

# 在初始 HUD 读数之后独立采样。保留首次是否已显示，避免把网络加载时间计入动作结果。
BOARD_SAMPLE = r'''
func board_sample() -> Array:
	var slots: Array = []
	for slot: BoardSlot in arena.p0_atk_slots+arena.p0_def_slots+arena.p1_atk_slots+arena.p1_def_slots:
		if slot.occupying_unit:
			slots.append({"p":slot.slot_owner_id,"id":slot.occupying_unit.card_data.id,
				"zone":("攻" if slot.zone_type==ATK else "防")+str(slot.slot_index+1),
				"ready":slot.art.texture != null and slot.art.is_visible_in_tree()})
	return slots

func observe_board() -> void:
	var before := board_sample()
	var latest := before
	var started := Time.get_ticks_msec()
	while latest.any(func(item: Dictionary) -> bool: return not item.ready) and Time.get_ticks_msec()-started < 1500:
		await frame()
		latest = board_sample()
	if not trace.has("board_readings"): trace.board_readings = []
	trace.board_readings.append({"initial":before,"settled":latest,"extra_ms":Time.get_ticks_msec()-started})
'''


def make_bridge(web_export, project, probe):
    g1 = project / "tests/g1_review"
    g1_arena = (g1 / "arena.gd").read_text()
    pack_arena = (project / "tests/pack_review/arena.gd").read_text()
    swap = web_export.swap
    common = g1_arena[g1_arena.index("var case_id :="):g1_arena.index("func run(")]
    common += g1_arena[g1_arena.index("func read_hud("):g1_arena.index("func photo(")]
    common += g1_arena[g1_arena.index("func find_panel("):g1_arena.index("func planned_response(")]
    common += g1_arena[g1_arena.index("func modal("):]
    common = swap(common, "func modal(", "func base_modal(")
    pack = pack_arena[pack_arena.index("var planned :="):]
    pack = swap(pack, "super.modal(kind,panel)", "base_modal(kind,panel)")
    pack = swap(pack, 'OS.get_environment("PACK_SCENARIOS")', '"res://tests/pack_review/browser.psv"')
    pack = swap(pack, "Fix.dump(\"ui-\"+case_id,trace)", "await report()")
    pack = swap(pack, "quit(0)", 'await send("complete",total)')
    pack = swap(pack, "case_id = row[0]", 'case_id = row[0]\n\t\tif case_id not in str(host.g1Keys).split(",",false): continue')
    pack = swap(pack, 'trace.hud.append(read_hud())',
                'trace.hud.append(read_hud())\n\t\t\tif bool(host.g1ReadPreview): await observe_board()')
    pack += BOARD_SAMPLE
    body = ('const Fix := preload("res://tests/g1_review/fixture.gd")\n'
            'var touch_mode := true\nvar auto_skip := false\n' + common + pack)
    body = body.replace("await create_timer(", "await get_tree().create_timer(")
    template = (g1 / "web_node.gd.in").read_text()
    first = template.index("\tif bool(host.g1Panels):")
    last = template.index("\nfunc frame(")
    template = template[:first] + "\trun.call_deferred()\n" + template[last:]
    first = template.index("func read_scroll(")
    last = template.index("func photo(", first)
    template = template[:first] + template[last:]
    first = template.index('\tif key == "start" and case_id')
    last = template.index("\nfunc report(", first)
    template = template[:first] + template[last:]
    (probe / "browser.gd").write_text(swap(template, "# G1_TEST_ACTIONS", body))
    (probe / "browser.tscn").write_text(
        '[gd_scene load_steps=2 format=3]\n'
        '[ext_resource type="Script" path="res://tests/pack_review/browser.gd" id="1"]\n'
        '[node name="PackReview" type="Node"]\nscript = ExtResource("1")\n')
    (probe.parent / "g1_review").mkdir()
    shutil.copy2(g1 / "fixture.gd", probe.parent / "g1_review")
    shutil.copy2(project / "tests/TurnSteps.gd", probe.parent)


def main():
    os.umask(0o077)
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, help="项目原目录，读取现有 Web 打包脚本")
    parser.add_argument("project", type=Path, help="已完成 Godot 检验的工程副本")
    parser.add_argument("table", type=Path, help="同批次完整试次 TSV 风格竖线分隔表")
    parser.add_argument("resources", type=Path, help="含 web.zip、noto.ttf、OFL.txt 和 venv 的模板目录")
    parser.add_argument("out", type=Path, help="新建的隔离导出目录")
    parser.add_argument("--godot", required=True)
    parser.add_argument("--special", action="store_true", help="载入 all.psv 中全部非基础用例，含 G1 增补")
    a = parser.parse_args()
    project, root, out = a.project.resolve(), a.root.resolve(), a.out.resolve()
    sys.path.insert(0, str(project / "tests/g1_review"))
    import web_export
    import replay

    engine, version = replay.executable(a.godot)
    staging = out / "src"
    staging.mkdir(parents=True)
    for name in ("web.zip", "noto.ttf", "OFL.txt", "venv"):
        (out / name).symlink_to((a.resources / name).resolve(strict=True))
    for sub in ("assets", "core", "scenes", "data"):
        shutil.copytree(project / sub, staging / sub, symlinks=False)
    probe = staging / "tests/pack_review"
    probe.mkdir(parents=True)
    make_bridge(web_export, project, probe)
    header, *lines = a.table.read_text(encoding="utf-8-sig").splitlines()
    cases = {}
    for line in lines:
        if not line.strip() or line.startswith("#"):
            continue
        key = line.partition("|")[0]
        if (a.special and not key.endswith(".base")) or (not a.special and key in CASES):
            if not key or key in cases or line.count("|") != 4:
                raise ValueError("重复或无效的试次 " + key)
            cases[key] = line
    keys = list(cases) if a.special else CASES
    if not keys or not set(CASES).issubset(cases):
        raise ValueError("场景表不完整，缺少 " + ", ".join(sorted(set(CASES) - cases.keys())))
    (probe / "browser.psv").write_text("\n".join([header, *(cases[key] for key in keys)]) + "\n")
    swap = web_export.swap
    (staging / "project.godot").write_text(swap((project / "project.godot").read_text(),
        "res://scenes/Home.tscn", "res://tests/pack_review/browser.tscn"))
    for name in ("archive", "thumbs"):
        (out / name).symlink_to((project / name).resolve(strict=True))
    build = out / "test_build.sh"
    script = (root / "tools/build_web.sh").read_text()
    script = swap(script, 'cp -r assets core scenes data project.godot "$w/src/"', ":")
    script = swap(script, 'include_filter="*.json"', 'include_filter="*.json,*.psv"')
    script = swap(script, 'find scenes core data/cards -type', 'find scenes core data/cards tests -type')
    script = script.partition("gzip -kf9 index.wasm")[0]
    build.write_text(script)
    env = dict(os.environ, GODOT=engine, XDG_DATA_HOME=str(out / "user"), XDG_CONFIG_HOME=str(out / "config"),
               XDG_CACHE_HOME=str(out / "cache"), TMPDIR=str(out / "tmp"), LP_NUM_THREADS="4")
    (out / "tmp").mkdir()
    with (out / "build.log").open("wb") as log:
        subprocess.run(["bash", str(build), str(out)], cwd=out, env=env, stdout=log, stderr=log,
                       timeout=900, check=True)
    if "ERROR:" in (out / "build.log").read_text(errors="replace"):
        raise RuntimeError("检查导出日志 " + str(out / "build.log"))
    for name in ("archive", "thumbs"):
        (out / "out" / name).symlink_to(out / name)
    files = {p.name: replay.digest(p) for p in (out / "out").glob("index.*")}
    replay.save(out / "web.json", dict(engine=version, files=files, cases=keys,
                scenarios=replay.digest(probe / "browser.psv"), template=replay.digest(out / "web.zip")))
    print(out, flush=True)


if __name__ == "__main__":
    main()
