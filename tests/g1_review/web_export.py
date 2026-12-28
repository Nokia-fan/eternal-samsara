"""用已有的 Web 模板与一次桌面复测的副本创建纯本地浏览器检验包。"""
from argparse import ArgumentParser
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

import replay as r


def swap(text, src, dst):
    if text.count(src) != 1:
        raise ValueError("请核对原始脚本行 " + src)
    return text.replace(src, dst, 1)


def bridge(suite, out):
    source = (suite / "arena.gd").read_text()
    # 只取桌面用例中的动作，不带入鼠标事件注入、系统截图和写文件代码。
    body = ('const Fix := preload("res://tests/g1_review/fixture.gd")\n'
            'var touch_mode := true\nvar auto_skip := false\n')
    body += source[source.index("var case_id :="):source.index("func photo(")]
    body += source[source.index("func find_panel("):]
    body = swap(body, 'OS.get_environment("G1_ONLY")', 'str(host.g1Keys)')
    body = swap(body, 'Fix.dump("ui-"+case_id,trace)', 'await report()')
    body = swap(body, 'quit(0)', 'await send("complete",total)')
    body = body.replace("await create_timer(", "await get_tree().create_timer(")
    content = swap((r.e.HERE / "web_node.gd.in").read_text(), "# G1_TEST_ACTIONS", body)
    (out / "probe.gd").write_text(content)
    (out / "probe.tscn").write_text(
        '[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://tests/g1_review/probe.gd" id="1"]\n'
        '[node name="G1Review" type="Node"]\nscript = ExtResource("1")\n')
    for name in ["fixture.gd", "scenarios.psv"]:
        shutil.copy2(suite / name, out)
    shutil.copy2(suite.parent / "TurnSteps.gd", out.parent)


def main():
    os.umask(0o077)
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("batch", type=Path, help="replay.py 本次新建的复测目录")
    parser.add_argument("resources", type=Path, help="含 web.zip、noto.ttf、OFL.txt 和 venv 的本机模板目录")
    parser.add_argument("--godot")
    a = parser.parse_args()
    batch = a.batch.resolve()
    snapshot = batch / "project"
    meta = r.read(batch / "manifest.json")
    engine, version = r.executable(a.godot)
    if version != meta["version"] or r.manifest(snapshot) != meta["files"]:
        raise ValueError("桌面测试与导出输入不一致")
    work = Path(tempfile.mkdtemp(prefix="web-", dir=batch))
    print(f"Web 检验副本 {work}", flush=True)
    for name in ("web.zip", "noto.ttf", "OFL.txt", "venv"):
        src = (a.resources / name).resolve(strict=True)
        (work / name).symlink_to(src, target_is_directory=src.is_dir())
    staging = work / "staging"
    staging.mkdir()
    # 展开 assets，避免项目构建脚本在临时目录处理 Web 素材时写到原始目录。
    for sub in ("assets", "core", "scenes", "data"):
        shutil.copytree(snapshot / sub, staging / sub, symlinks=False)
    for sub in ("archive", "thumbs"):
        (staging / sub).symlink_to((snapshot / sub).resolve(), target_is_directory=True)
    shutil.copy2(snapshot / "project.godot", staging / "project.godot")
    test_folder = staging / "tests" / "g1_review"
    test_folder.mkdir(parents=True)
    bridge(snapshot / "tests" / "g1_review", test_folder)
    project = staging / "project.godot"
    project.write_text(swap(project.read_text(), "res://scenes/Home.tscn", "res://tests/g1_review/probe.tscn"))
    # Web 构建也会封入房间前端。只暂存打包脚本和公开的客户端输入，不复制服务端、配置和存档。
    tools = staging / "tools/wheel"
    (tools / "web").mkdir(parents=True)
    for item in ("pack_online.py", "web/rooms.css", "web/client.js", "web/lobby.js", "web/battle.js"):
        shutil.copy2(r.ROOT / "tools/wheel" / item, tools / item)

    script = (r.ROOT / "tools/build_web.sh").read_text()
    script = swap(script, "cp -r assets core scenes data project.godot", "cp -r assets core scenes data tests project.godot")
    script = swap(script, 'include_filter="*.json"', 'include_filter="*.json,*.psv"')
    script = swap(script, "find scenes core data/cards -type", "find scenes core data/cards tests -type")
    build = work / "test_build.sh"
    build.write_text(script)
    env = dict(os.environ, GODOT=engine, XDG_DATA_HOME=str(work / "user"), XDG_CONFIG_HOME=str(work / "config"),
               XDG_CACHE_HOME=str(work / "cache"), HOME=str(work / "home"), LP_NUM_THREADS="4")
    (work / "home").mkdir()
    with (work / "build.log").open("wb") as log:
        subprocess.run(["bash", str(build), str(work)], cwd=staging, env=env, stdout=log, stderr=log,
                       check=True, timeout=900)
    if "ERROR:" in (work / "build.log").read_text(errors="replace"):
        raise ValueError("检查导出日志 " + str(work / "build.log"))
    for key in ("archive", "thumbs"):
        (work / "out" / key).symlink_to((snapshot / key).resolve(), target_is_directory=True)
    sha = {p.name: r.digest(p) for p in (work / "out").glob("index.*") if p.suffix in {".html", ".wasm", ".pck", ".js"}}
    r.save(work / "web.json", {"engine": version, "files": sha, "template": r.digest(work / "web.zip")})
    print("本机触控检验可用", flush=True)


if __name__ == "__main__":
    main()
