"""以 Chromium 手机视口逐项点触实卡用例，保存 Canvas 截图和原始记录。"""

from argparse import ArgumentParser
from functools import partial
from http.server import ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit
import json
import os
import sys
import threading

from playwright.sync_api import sync_playwright


def run(page, url, keys, out, web_touch, debug, read_preview):
    errors, console = [], []
    page.on("pageerror", lambda err: errors.append(str(err)))
    page.on("console", lambda msg: console.append(msg.type + " " + msg.text))
    page.on("response", lambda res: errors.append(f"{res.status} {urlsplit(res.url).path}") if res.status >= 400 else None)
    page.route("**/*", lambda route: route.continue_() if route.request.url.startswith(url.rsplit("/", 1)[0] + "/")
               else route.abort())
    page.add_init_script(f"window.g1Keys={json.dumps(','.join(keys))};window.g1Photos=g1Keys;"
                         f"window.g1ReadPreview={json.dumps(read_preview)};window.g1Step='';window.g1Ack=0;")
    page.goto(url, wait_until="domcontentloaded", timeout=90000)
    taps, shots, done = [], [], []
    try:
        while True:
            page.wait_for_function("() => window.g1Step && JSON.parse(g1Step).n>g1Ack",
                                   timeout=120000 if not done else 35000)
            msg = page.evaluate("() => JSON.parse(g1Step)")
            seq, key, kind, data = (msg[k] for k in ("n", "key", "type", "data"))
            if debug:
                print(seq, key, kind, data["steps"] if kind == "result" else data, flush=True)
            if kind == "complete":
                if data != len(keys) or done != keys:
                    raise ValueError(f"已运行 {done}，与计划的 {keys} 不一致")
                break
            if len(done) >= len(keys) or key != keys[len(done)]:
                raise ValueError("意外的用例 " + key)
            if kind == "tap":
                rect = page.locator("canvas").first.bounding_box()
                x, y = web_touch.point(data["rect"], rect)
                taps.append([data["step"], round(x, 2), round(y, 2)])
                page.touchscreen.tap(x, y)
            elif kind == "photo":
                file = f"{key}-{data[0]}.jpg"
                page.screenshot(path=out / "shots" / file, type="jpeg", quality=92)
                shots.append([file, data[1]])
            elif kind == "result":
                data.update(shots=shots, touches=taps)
                web_touch.r.save(out / f"ui-{key}.json", data)
                done.append(key)
                web_touch.r.save(out / "progress.json", {"cases": done})
                print(f"{len(done)}/{len(keys)} {key} {len(taps)} 点触 {data['issues']}", flush=True)
                taps, shots = [], []
            else:
                raise ValueError(kind)
            page.evaluate("n => window.g1Ack = n", seq)
    except Exception:
        page.screenshot(path=out / "stopped.png")
        raise
    finally:
        (out / "console.log").write_text("\n".join(console) + "\n")
        errors.extend(line for line in console if "ERROR:" in line)
        renderer = page.evaluate("""() => {
            const gl = document.createElement('canvas').getContext('webgl2');
            const info = gl?.getExtension('WEBGL_debug_renderer_info');
            return info ? gl.getParameter(info.UNMASKED_RENDERER_WEBGL) : null;
        }""")
        web_touch.r.save(out / "browser.json", dict(cases=done, errors=errors, viewport=page.viewport_size,
                         dpr=page.evaluate("devicePixelRatio"), version=page.context.browser.version, renderer=renderer))
    return int(bool(errors))


def main():
    os.umask(0o077)
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path, help="导出时使用的 Godot 工程副本")
    parser.add_argument("web", type=Path, help="browser_build.py 生成的 Web 构建")
    parser.add_argument("out", type=Path, help="新建的本次触屏结果目录")
    parser.add_argument("keys", nargs="*", help="可选，重跑指定试次")
    parser.add_argument("--chromium", default="/usr/bin/chromium")
    parser.add_argument("--dpr", type=float, default=1)
    parser.add_argument("--angle", choices=("swiftshader", "gl"), default="swiftshader")
    parser.add_argument("--debug", action="store_true")
    parser.add_argument("--read-preview", action="store_true", help="保留首次预览读数，未就绪时再观测至多 1.5 秒")
    a = parser.parse_args()
    a.web = a.web.resolve()
    a.out = a.out.resolve()
    sys.path.insert(0, str(a.project.resolve() / "tests/g1_review"))
    import web_touch

    data = web_touch.r.read(a.web / "web.json")
    if not all(web_touch.r.digest(a.web / "out" / name) == digest for name, digest in data["files"].items()):
        raise ValueError("Web 包与构建清单不一致")
    unknown = set(a.keys) - set(data["cases"])
    if unknown:
        raise ValueError("构建未包含 " + ", ".join(sorted(unknown)))
    keys = [key for key in data["cases"] if not a.keys or key in a.keys]
    (a.out / "shots").mkdir(parents=True)
    tmp = a.out / "tmp"
    tmp.mkdir()
    # Chromium 的 SingletonSocket 受 Unix 套接字路径长度限制。
    os.chdir(a.out)
    os.environ["TMPDIR"] = "/proc/self/cwd/tmp"
    server = ThreadingHTTPServer(("127.0.0.1", 0), partial(web_touch.Local, directory=a.web / "out"))
    url = f"http://127.0.0.1:{server.server_port}/index.html"
    worker = threading.Thread(target=server.serve_forever, daemon=True)
    worker.start()
    try:
        with sync_playwright() as sp:
            flags = ["--enable-webgl", "--use-angle=" + a.angle,
                "--disable-background-timer-throttling", "--disable-renderer-backgrounding",
                "--disable-dev-shm-usage", "--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1"]
            flags += ["--enable-unsafe-swiftshader"] if a.angle == "swiftshader" else ["--enable-gpu", "--ignore-gpu-blocklist"]
            browser = sp.chromium.launch(executable_path=a.chromium, chromium_sandbox=True, args=flags)
            context = browser.new_context(viewport={"width": 844, "height": 390}, device_scale_factor=a.dpr,
                                          is_mobile=True, has_touch=True, locale="zh-CN")
            try:
                return run(context.new_page(), url, keys, a.out, web_touch, a.debug, a.read_preview)
            finally:
                context.close()
                browser.close()
    finally:
        server.shutdown()
        server.server_close()
        worker.join()


if __name__ == "__main__":
    sys.exit(main())
