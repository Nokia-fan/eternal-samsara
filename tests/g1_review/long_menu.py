"""G1-08 的长菜单复测。输入 web_export.py 批次，只操作新建副本。"""
from argparse import ArgumentParser
from functools import partial
from http.server import ThreadingHTTPServer
from pathlib import Path
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
from urllib.parse import urlsplit

from playwright.sync_api import sync_playwright
import replay as r
from web_touch import Local, point
from web_export import swap

KEYS = ["08.long", "08.cancel"]


def build(web, out, godot):
    source = web / "src"
    if not (source / "tests/g1_review/probe.gd").is_file():
        source = web / "staging"
    engine, version = r.executable(godot)
    meta = r.read(web / "web.json")
    if version != meta["engine"] or any(r.digest(web / "out" / k) != v for k, v in meta["files"].items()):
        raise ValueError("引擎或待复测的输入包已变化")
    dest = out / "project"
    shutil.copytree(source, dest, ignore=shutil.ignore_patterns(".godot", "thumbs", "archive"))
    # 重用同版本字体导入，避免测试副本使用不同字符集。
    cache = dest / ".godot/imported"
    cache.mkdir(parents=True)
    for item in (source / ".godot/imported").glob("subset.ttf*"):
        shutil.copyfile(item, cache / item.name)
    addon = dest / "tests/g1_review"
    shutil.copyfile(Path(__file__).with_name("long_menu.gd.in"), addon / "long_menu.gd")
    scene = addon / "probe.tscn"
    scene.write_text(swap(scene.read_text(), "g1_review/probe.gd", "g1_review/long_menu.gd"))
    env = dict(os.environ, HOME=str(out / "home"), XDG_DATA_HOME=str(out / "data"),
               XDG_CONFIG_HOME=str(out / "config"), XDG_CACHE_HOME=str(out / "cache"), LP_NUM_THREADS="3")
    for sub in ("home", "config", "data", "cache", "out", "shots"):
        (out / sub).mkdir()
    for name, args in [("import", ["--import"]), ("export", ["--export-release", "Web", str(out / "out/index.html")])]:
        log = out / (name + ".log")
        with log.open("wb") as stream:
            subprocess.run([engine, "--headless", "--path", str(dest), *args], cwd=dest, env=env,
                           stdout=stream, stderr=subprocess.STDOUT, check=True, timeout=600)
        if "ERROR:" in log.read_text(errors="replace"):
            raise ValueError("请核对导出日志 " + str(log))
    for name in ("thumbs", "archive"):
        src = (web / "out" / name).resolve(strict=True)
        (out / "out" / name).symlink_to(src, target_is_directory=True)
    sources = {p.relative_to(dest).as_posix(): r.digest(p) for name in ("core", "scenes", "data")
               for p in (dest / name).rglob("*") if p.suffix in (".gd", ".tscn", ".gdshader", ".tres", ".json")}
    if not all(r.digest(source / f) == v for f, v in sources.items()):
        raise ValueError("对局输入不一致")
    files = {p.name: r.digest(p) for p in (out / "out").glob("index.*")}
    r.save(out / "web.json", dict(version=version, original=meta, files=files, sources=sources,
                                  menu=r.digest(addon / "long_menu.gd"), driver=r.digest(Path(__file__))))


def swipe(page, session, canvas, action):
    def event(kind, x=0, y=0):
        data = [] if kind == "End" else [{"x": x, "y": y, "id": 0, "radiusX": 1, "radiusY": 1}]
        session.send("Input.dispatchTouchEvent", {"type": "touch" + kind, "touchPoints": data})
    x, y = point(action["start"], canvas)
    _, end = point(action["area"], canvas, 0.5, 0.10)
    if not (0 < end < y < 390 and 0 < x < 844):
        raise ValueError("滑动起点或终点在视口外")
    event("Start", x, y)
    for i in range(1, 9):
        page.wait_for_timeout(48)
        event("Move", x, y + (end - y) * i / 8)
    event("End")
    return [round(x, 2), round(y, 2), round(end, 2)]


def assess(data):
    side = data["after"]["sides"][0]
    units = [(u["id"], u["zone"]) for u in side["units"]]
    declaration = data.get("declaration")
    if declaration:
        announced = (len(declaration) == 2 and "放置手中" in declaration[0] and declaration[-1] == "放弃"
                     and all(label not in str(declaration) for label in ("小妖精","萤火虫","絮飞")))
        if data["trial"] == "08.cancel":
            return {"未提前展示手牌": announced,
                    "放弃后不结算": data["before"] == data["after"] and len(data["steps"]) == 3,
                    "已关闭": not data["open"] and not data["after"]["chain"] and not data["issues"]}

    result = {
        "选项": len(data.get("options", [])) == 19 and "小妖精" in data["options"][17]
              and "防守区 3" in data["options"][17] and data["options"][-1] == "放弃",
        "初始在屏外": bool(data.get("hidden")),
        "实际拖动": bool(data["scroll"]) and data["drag"] > 0,
        "上划到底": all(q["after"] > q["before"] for q in data["scroll"]) and bool(data["scroll"])
                and data["scroll"][-1]["after"] + data["page"] >= data["maximum"] - 2,
        "松手未选牌": all(q["open"] and q["intact"] for q in data["scroll"]) and bool(data["scroll"]),
        "已关闭": not data["open"] and not data["after"]["chain"] and not data["issues"]
    }
    if declaration:
        options = data.get("options", [])
        result["未提前展示手牌"] = announced
        result["选项"] = (len(options) == 18 and "小妖精" in options[-1]
                          and "防守区3" in options[-1].replace(" ", "") and "放弃" not in options)
        result["先连锁后选牌"] = data["steps"][3:5] == ["让过优先权"]*2
    if data["trial"] == "08.long":
        result.update(选中末项=units == [("G1-24", "防3")], 仅结算一次=side["hand"] == ["G1-07", "G1-11"]
                      and side["grave"] == ["G1-08"] and len(data["steps"]) == (6 if declaration else 5))
    else:
        result.update(放弃后不结算=data["before"] == data["after"] and len(data["steps"]) == 3)
    return result


def play(page, url, out):
    session = page.context.new_cdp_session(page)
    errors = []
    page.on("pageerror", lambda exc: errors.append(str(exc)))
    page.on("response", lambda a: errors.append(f"{a.status} {urlsplit(a.url).path}") if a.status >= 400 else None)
    page.on("console", lambda m: errors.append(m.text) if "ERROR:" in m.text else None)
    page.add_init_script("window.g1Panels=false;window.g1Photos='08.long,08.cancel';"
                         "window.g1Keys=g1Photos;window.g1Step='';window.g1Ack=0;")
    page.goto(url, wait_until="domcontentloaded", timeout=90000)
    results, taps, moves, shots = {}, [], [], []
    while True:
        page.wait_for_function("() => window.g1Step && JSON.parse(g1Step).n>g1Ack", timeout=90000)
        msg = page.evaluate("() => JSON.parse(g1Step)")
        kind, key, value = (msg[k] for k in ("type", "key", "data"))
        canvas = page.locator("canvas").first.bounding_box()
        if kind == "tap":
            x, y = point(value["rect"], canvas)
            taps.append([value["step"], round(x, 2), round(y, 2)])
            page.touchscreen.tap(x, y)
        elif kind == "gesture":
            moves.append(swipe(page, session, canvas, value))
        elif kind == "photo":
            filename = f"G1-{key}-{value[0]}.jpg"
            page.screenshot(path=out / "shots" / filename, type="jpeg", quality=92)
            shots.append([filename, value[1]])
        elif kind == "result":
            if key not in KEYS or key in results or value["trial"] != key:
                raise ValueError("场景标记不符")
            value.update(taps=taps, gestures=moves, shots=shots, checks=assess(value))
            results[key] = value
            print(key, len(moves), "次上划", value["issues"], [k for k,v in value["checks"].items() if not v], flush=True)
            steps = value["steps"]
            if [t[0] for t in taps] != steps:
                raise ValueError("操作记录不符")
            taps, moves, shots = [], [], []
        elif kind == "complete":
            if value != 2 or list(results) != KEYS:
                raise ValueError("场景未完成")
            break
        else:
            raise ValueError(kind)
        page.evaluate("n=>window.g1Ack=n", msg["n"])
    r.save(out / "results.json", dict(results=results, errors=errors, viewport=page.viewport_size,
                                     dpr=page.evaluate("devicePixelRatio"), version=page.context.browser.version))
    return int(bool(errors) or any(not all(t["checks"].values()) for t in results.values()))


def main():
    ap = ArgumentParser(description=__doc__)
    ap.add_argument("web", type=Path)
    ap.add_argument("--godot")
    ap.add_argument("--chromium", default=shutil.which("chromium"))
    args = ap.parse_args()
    os.umask(0o077)
    web = args.web.resolve()
    out = Path(tempfile.mkdtemp(prefix="long-", dir=web))
    print("选项复测", out, flush=True)
    build(web, out, args.godot)
    with ThreadingHTTPServer(("127.0.0.1", 0), partial(Local, directory=out / "out")) as server:
        worker = threading.Thread(target=server.serve_forever, daemon=True)
        worker.start()
        try:
            with sync_playwright() as pw:
                browser = pw.chromium.launch(executable_path=args.chromium, chromium_sandbox=True, args=[
                    "--enable-webgl", "--use-angle=swiftshader", "--enable-unsafe-swiftshader",
                    "--disable-dev-shm-usage", "--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1"])
                page = browser.new_page(viewport={"width":844, "height":390}, device_scale_factor=2,
                                        is_mobile=True, has_touch=True, locale="zh-CN")
                try:
                    return play(page, f"http://127.0.0.1:{server.server_port}/index.html", out)
                except Exception:
                    page.screenshot(path=out / "stopped.png")
                    raise
                finally:
                    browser.close()
        finally:
            server.shutdown()
            worker.join()


if __name__ == "__main__":
    sys.exit(main())
