"""对隔离构建使用 Chromium 手机视口的浏览器触摸事件，对照桌面报告。"""
from argparse import ArgumentParser
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit
from playwright.sync_api import sync_playwright
import json
import os
import shutil
import sys
import tempfile
import threading

import replay as r

PHOTOS = "01,07.reply,08.entry,09,09.sanctuary,10.shift,10-SP37,17.last,20,25,44,54,55.chain,60,65,75,76,77.deck,78.loss"


class Local(SimpleHTTPRequestHandler):
    def log_message(self, *_args):
        pass

    def list_directory(self, path):
        self.send_error(403)
        return None

    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        super().end_headers()


def point(area, canvas, rx=0.5, ry=0.5):
    x, y, w, h = area
    return (canvas["x"] + (x + w * rx) * canvas["width"], canvas["y"] + (y + h * ry) * canvas["height"])


def move(session, page, canvas, rect, handle, swipes=2):
    def event(kind, pos):
        data = [{"x": pos[0], "y": pos[1], "radiusX": 1, "radiusY": 1, "id": 0}] if pos else []
        session.send("Input.dispatchTouchEvent", {"type": "touch" + kind, "touchPoints": data})
    a, b = (0.17, 0.995) if handle else (0.88, 0.12)
    for _ in range(1 if handle else swipes):
        event("Start", point(rect, canvas, 0.5, a))
        for i in range(1, 9):
            page.wait_for_timeout(40)
            event("Move", point(rect, canvas, 0.5, a + (b - a) * i / 8))
        event("End", None)


def verify(page, base, out, keys, url, photos, debug, panels=False, swipes=2, read_preview=False):
    desktop = r.read(base / "panels" / "panels.json") if panels else {}
    session = page.context.new_cdp_session(page)
    console = []
    errors = []
    page.on("pageerror", lambda x: errors.append(str(x)))
    page.on("console", lambda m: console.append(m.type + " " + m.text))
    page.on("response", lambda a: errors.append(f"{a.status} {urlsplit(a.url).path}") if a.status >= 400 else None)
    page.add_init_script(f"window.g1Panels={json.dumps(panels)};window.g1Keys={json.dumps(','.join(keys))};window.g1Photos={json.dumps(photos)};window.g1ReadPreview={json.dumps(read_preview)};"
                         "window.g1Step='';window.g1Ack=0;")
    page.goto(url, wait_until="domcontentloaded", timeout=90000)
    results = {}
    captures = []
    touches = []
    first = True
    try:
        while True:
            page.wait_for_function("() => window.g1Step && JSON.parse(g1Step).n>g1Ack",
                                   timeout=100000 if first else 30000)
            first = False
            msg = page.evaluate("() => JSON.parse(g1Step)")
            n, name, kind, d = (msg[k] for k in ("n", "key", "type", "data"))
            if kind != "complete" and name not in keys:
                raise ValueError("未选择该场景 " + name)
            if debug:
                print(n, name, kind, d if kind != "result" else d["steps"], flush=True)
            canvas = page.locator("canvas").first.bounding_box()
            if kind == "tap":
                x, y = point(d["rect"], canvas)
                touches.append([d["step"], round(x, 2), round(y, 2)])
                page.touchscreen.tap(x, y)
            elif kind == "photo":
                file = f"G1-{name}-web-{d[0]}.jpg"
                page.screenshot(path=out / "shots" / file, type="jpeg", quality=92)
                captures.append([file, d[1]])
            elif kind in ("swipe", "handle"):
                move(session, page, canvas, d, kind == "handle", swipes)
                page.wait_for_timeout(450)
                file = f"G1-{name}-web-{kind}.jpg"
                page.screenshot(path=out / "shots" / file, type="jpeg", quality=92)
                captures.append([file, f"正文上划 {swipes} 次后" if kind == "swipe" else "拖动细滚动条后"])
            elif kind == "wheel":
                page.mouse.move(*point(d, canvas))
                page.mouse.wheel(0, 900)
            elif kind == "detail":
                d.update(shots=captures, touches=touches, taps=len(touches), swipes=swipes)
                d["diff"] = [key for key in ("named", "art", "content", "visible", "text", "title")
                             if desktop[name][key] != d[key]]
                if len(touches) != (2 if name == "44" else 1):
                    d["diff"].append("taps")
                print(f"{len(results)+1}/{len(keys)} {name} {len(touches)} {d['diff']}", flush=True)
                r.save(out / f"panel-{name}.json", d)
                results[name] = d
                r.save(out / "progress.json", {"cases":results,"errors":errors})
                captures, touches = [], []
            elif kind == "result":
                if any(u["id"].startswith("TOKEN-") for u in d["hud"][-1]["board"]):
                    # 让当前战场保留到两次异步补取都结束，避免切场本身触发超时。
                    page.wait_for_timeout(3000)
                d["shots"] = captures
                d["touches"] = touches
                r.save(out / f"ui-{name}.json", d)
                ref = r.e.load_ui(base / "mouse", name)
                diff = r.changes(ref, d)
                # Web 的扫描图为异步下载。和数值、战位可见性分开统计。
                if "hud" in diff and len(ref["hud"]) == len(d["hud"]):
                    def without_art(hud):
                        return [dict(m, board=[{k: v for k, v in u.items() if k != "art"} for u in m["board"]])
                                for m in hud]
                    if without_art(ref["hud"]) == without_art(d["hud"]):
                        diff[diff.index("hud")] = "art"
                if len(touches) != len(d["hits"]):
                    diff.append("taps")
                if read_preview:
                    readings = d["browser"].get("preview_readings", [])
                    if ((d["inspected"] and not readings) or
                            any(not row["same"] or not row["settled"] for row in readings)):
                        diff.append("preview_readings")
                try:
                    r.e.load_ui(out, name)
                except (ValueError, RuntimeError) as exc:
                    diff.append(str(exc))
                print(f"{len(results)+1}/{len(keys)} {name} {len(touches)} {diff}", flush=True)
                results[name] = {"diff": diff, "shots": captures, "taps": len(touches), **d["browser"]}
                r.save(out / "progress.json", {"cases":results, "errors":errors})
                captures, touches = [], []
            elif kind == "complete":
                if d != len(keys) or set(results) != set(keys):
                    raise ValueError(f"用例不齐 {d}/{len(keys)}")
                break
            else:
                raise ValueError(kind)
            page.evaluate("n=>window.g1Ack=n", n)
    except Exception:
        page.screenshot(path=out / "stopped.png")
        raise
    finally:
        (out / "console.log").write_text("\n".join(console))
        errors += [s[:240] for s in console if "SCRIPT ERROR:" in s or "ERROR:" in s]
        r.save(out / "web-review.json", {"cases": results, "errors": errors, "viewport": page.viewport_size,
                                       "dpr": page.evaluate("devicePixelRatio"), "version": page.context.browser.version})
    print(f"完成 {len(results)} 个浏览器场景，浏览器报错 {len(errors)}")
    return 1 if errors or any(v["diff"] for v in results.values()) else 0


def main():
    os.umask(0o077)
    ap = ArgumentParser(description=__doc__)
    ap.add_argument("web", type=Path, help="web_export.py 创建的 Web 检验目录")
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--panels", action="store_true", help="单测逐卡详情，要求同一批次已执行 --panels")
    ap.add_argument("--photos", default=PHOTOS, help="截图试次，用英文逗号分隔。填写 all 则每局截图")
    ap.add_argument("--slice", type=int, nargs=2, metavar=("起始", "结束"), help="按顺序分批运行，从 1 开始，包含两端")
    ap.add_argument("--swipes", type=int, default=2, help="对有滚动条的正文连续上划次数，默认 2")
    ap.add_argument("--debug", action="store_true")
    ap.add_argument("--read-preview", action="store_true", help="同时记录选择后的首次卡图读数和最多另等 1.5 秒的结果，需新导出")
    ap.add_argument("--chromium", default=shutil.which("chromium"))
    opts = ap.parse_args()
    if opts.swipes < 1:
        ap.error("--swipes 至少为 1")
    web = opts.web.resolve()
    meta = r.read(web / "web.json")
    if not all(r.digest(web / "out" / n) == v for n, v in meta["files"].items()):
        raise ValueError("待检包与清单不一致")
    keys = r.selected_cases(opts.ids)
    if opts.panels:
        codes = list(dict.fromkeys(row[0] for row in r.e.psv("prints")))
        wanted = {k.partition(".")[0] for k in keys}
        if opts.ids and "11" in wanted and not any(i.upper().removeprefix("G1-").split(".")[0] in ("8","08") for i in opts.ids):
            wanted.discard("08")
        keys = [k for k in codes if k in wanted]
    if opts.slice is not None:
        start, end = opts.slice
        if not 1 <= start <= end <= len(keys):
            ap.error("试次序号超出范围")
        keys = keys[start-1:end]
    if opts.photos == "all":
        opts.photos = ",".join(keys)
    out = Path(tempfile.mkdtemp(prefix="panel-" if opts.panels else "touch-", dir=web))
    (out / "shots").mkdir()
    print("触控结果", out, flush=True)
    server = ThreadingHTTPServer(("127.0.0.1", 0), partial(Local, directory=web / "out"))
    url = f"http://127.0.0.1:{server.server_port}/index.html"
    worker = threading.Thread(target=server.serve_forever, daemon=True)
    worker.start()
    try:
        with sync_playwright() as sp:
            browser = sp.chromium.launch(executable_path=opts.chromium, chromium_sandbox=True, args=[
                "--enable-webgl", "--use-angle=swiftshader", "--enable-unsafe-swiftshader",
                "--disable-background-timer-throttling", "--disable-renderer-backgrounding",
                "--disable-dev-shm-usage", "--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1"])
            context = browser.new_context(viewport={"width": 844, "height": 390}, device_scale_factor=2,
                                          is_mobile=True, has_touch=True, locale="zh-CN")
            try:
                return verify(context.new_page(), web.parent, out, keys, url, opts.photos, opts.debug, opts.panels, opts.swipes, opts.read_preview)
            finally:
                context.close()
                browser.close()
    finally:
        server.shutdown()
        server.server_close()
        worker.join()


if __name__ == "__main__":
    sys.exit(main())
