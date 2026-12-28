#!/usr/bin/env python3
"""Touch smoke test for a local Godot Web export.

Run: python tools/test_ui_web.py /path/to/out [--flow story|compact|hall|all]
Requires Python Playwright, Chromium, FFmpeg, and Tesseract (eng and chi_sim).
Use --screenshots /path/to/artifacts to keep screenshots in a fresh subdirectory.
"""

from __future__ import annotations

import argparse
import contextlib
import functools
import http.server
import re
import shutil
import subprocess
import tempfile
import threading
import time
from collections import Counter
from pathlib import Path
from urllib.parse import urlsplit

from playwright.sync_api import sync_playwright


# Positions are in the game's 16:9 content area, independently of black side bars.
PAGE_COUNT = (1008, 618, 1114, 669)
DIRECTORY_TITLE = (65, 25, 385, 90)
PACK_TITLE = (535, 169, 751, 225)
BOX_TITLE = (825, 189, 1110, 244)
BOX_HINT = (38, 625, 380, 681)
REVEAL_BANNER = (465, 127, 820, 163)
REVEAL_RESULT = (360, 124, 920, 165)
PRINT_TITLE = (575, 25, 1078, 103)
TEAR_HINT = (535, 566, 940, 601)

STORY_ART = {
    13: "stories/dijie",
    14: "stories/chalk",
    27: "stories/bamboo",
    28: "stories/warform",
    29: "boxes/goddess",
    30: "boxes/sd",
    31: "stories/rivals",
    32: "stories/village",
    33: "stories/rescue",
    34: "stories/awake",
    35: "stories/rin",
    36: "stories/trio",
}


class StaticHandler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *_args):
        pass

    def log_request(self, code="-", size="-"):
        self.server.wire[(urlsplit(self.path).path.lstrip("/"), int(code))] += 1

    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cache-Control", "public, max-age=300")
        super().end_headers()

    def copyfile(self, source, outputfile):
        with contextlib.suppress(ConnectionResetError, BrokenPipeError):
            super().copyfile(source, outputfile)


@contextlib.contextmanager
def serve(directory):
    handler = functools.partial(StaticHandler, directory=str(directory))
    with http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
        server.wire = Counter()
        worker = threading.Thread(target=server.serve_forever, daemon=True)
        worker.start()
        try:
            yield server, f"http://127.0.0.1:{server.server_port}/"
        finally:
            server.shutdown()
            worker.join()


class Smoke:
    def __init__(self, page, directory, server, url, timeout, screenshots, name):
        self.page = page
        self.directory = directory
        self.wire = server.wire
        self.url = url
        self.origin = urlsplit(url).netloc
        self.timeout = timeout
        self.screenshots = screenshots
        self.name = name
        self.stage = "加载大厅"
        self.errors = []
        self.responses = {}
        self.pending = set()
        self.last_request = time.monotonic()
        self.cache_ids = set()
        self.art_checked = set()
        self.art_reused = set()
        self.cdp = page.context.new_cdp_session(page)
        self.cdp.send("Network.enable")
        self.cdp.on("Network.requestServedFromCache", lambda event: self.cache_ids.add(event["requestId"]))
        self.cdp.on("Network.responseReceived", self.browser_response)
        page.on("request", self.request)
        page.on("response", self.response)
        page.on("requestfinished", self.pending.discard)
        page.on("requestfailed", self.request_failed)
        page.on("pageerror", lambda error: self.errors.append(str(error)))
        page.on("console", self.console)
        page.set_default_timeout(timeout * 1000)

    def console(self, message):
        if message.type == "error" or re.search(r"\b(?:SCRIPT ERROR|ERROR):", message.text):
            self.errors.append(message.text)

    def request(self, request):
        url = urlsplit(request.url)
        if url.netloc == self.origin:
            self.pending.add(request)
            self.last_request = time.monotonic()
        elif url.scheme in ("http", "https"):
            self.errors.append(f"非本机请求 {request.url}")

    def request_failed(self, request):
        self.pending.discard(request)
        self.errors.append(f"{request.failure}: {request.url}")

    def response(self, response):
        url = urlsplit(response.url)
        if url.netloc != self.origin:
            return
        key = url.path.lstrip("/")
        if response.status >= 400:
            self.errors.append(f"HTTP {response.status} {key}")
        elif 200 <= response.status < 300 or response.status == 304:
            self.responses[key] = response

    def browser_response(self, event):
        if event["response"].get("fromDiskCache"):
            self.cache_ids.add(event["requestId"])

    def check_errors(self):
        if self.errors:
            raise AssertionError(" | ".join(self.errors[:5]))

    def wait(self, description, predicate):
        self.stage = description
        deadline = time.monotonic() + self.timeout
        while time.monotonic() < deadline:
            self.check_errors()
            if predicate():
                return
            self.page.wait_for_timeout(80)
        raise AssertionError(f"等待超时：{description}")

    def point(self, x, y):
        return self.left + x * self.factor, self.top + y * self.factor

    def start(self):
        self.page.goto(self.url, wait_until="domcontentloaded", timeout=max(60, self.timeout) * 1000)
        self.page.wait_for_function(
            """() => {
                const canvas = document.querySelector('canvas');
                const status = document.querySelector('#status');
                return canvas?.width > 0 && (!status || getComputedStyle(status).display === 'none' ||
                    getComputedStyle(status).visibility === 'hidden');
            }""",
            timeout=max(60, self.timeout) * 1000,
        )
        canvas = self.page.locator("canvas").first.bounding_box()
        if not canvas:
            raise AssertionError("无可见 Godot Canvas")
        self.factor = min(canvas["width"] / 1280, canvas["height"] / 720)
        self.left = canvas["x"] + (canvas["width"] - 1280 * self.factor) / 2
        self.top = canvas["y"] + (canvas["height"] - 720 * self.factor) / 2
        self.wait("大厅背景", lambda: self.received_art("heroes/samsara"))
        self.shot("home")

    def tap(self, x, y):
        self.page.touchscreen.tap(*self.point(x, y))

    def swipe(self, start, end, *, cancel=False):
        self.cdp.send("Input.dispatchTouchEvent", {
            "type": "touchStart",
            "touchPoints": [dict(zip(("x", "y"), self.point(*start))) | {"id": 1}],
        })
        for index in range(1, 7):
            self.page.wait_for_timeout(55)
            x, y = self.point(
                start[0] + (end[0] - start[0]) * index / 6,
                start[1] + (end[1] - start[1]) * index / 6,
            )
            self.cdp.send("Input.dispatchTouchEvent", {
                "type": "touchMove", "touchPoints": [{"x": x, "y": y, "id": 1}],
            })
        self.cdp.send("Input.dispatchTouchEvent", {
            "type": "touchCancel" if cancel else "touchEnd", "touchPoints": [],
        })

    def read_text(self, box, *, numbers=False):
        left, top = self.point(box[0], box[1])
        right, bottom = self.point(box[2], box[3])
        png = self.page.screenshot(clip={"x": left, "y": top, "width": right - left, "height": bottom - top})
        # Preserving the original WebGL raster and then enlarging it keeps small
        # digits legible.
        png = subprocess.run(
            ["ffmpeg", "-v", "error", "-i", "pipe:0", "-vf", "scale=iw*2:ih*2",
             "-frames:v", "1", "-f", "image2pipe", "-c:v", "png", "pipe:1"],
            input=png, stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True, timeout=8,
        ).stdout
        command = ["tesseract", "stdin", "stdout", "-l", "eng" if numbers else "chi_sim+eng", "--psm", "7"]
        if numbers:
            command += ["-c", "tessedit_char_whitelist=0123456789/M"]
        text = subprocess.run(command, input=png, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                              check=True, timeout=8).stdout.decode()
        return re.sub(r"\s+", "", text)

    def expect_text(self, name, box, text, *, numbers=False):
        last = ""
        def matches():
            nonlocal last
            last = self.read_text(box, numbers=numbers)
            return text in last
        try:
            self.wait(name, matches)
        except AssertionError as error:
            raise AssertionError(f"{error}，期望 {text!r}，最后识别 {last!r}") from error

    def received_art(self, name):
        matches = [path for path in self.responses if re.fullmatch(
            rf"illustrations/{re.escape(name)}\.[0-9a-f]+\.webp", path
        )]
        if not matches:
            return False
        path = matches[0]
        response = self.responses[path]
        if response.status != 304 and response.headers.get("content-type", "").split(";")[0] != "image/webp":
            raise AssertionError(f"无效图片响应 {path}")
        return bool(self.wire[(path, 200)]) or path in self.art_checked

    def expect_art(self, name):
        self.wait(f"已收到插画 {name}", lambda: self.received_art(name))
        path = next(path for path in self.responses if path.startswith(f"illustrations/{name}."))
        if path in self.art_checked:
            self.art_reused.add(path)
        self.art_checked.add(path)

    def expect_card(self, card):
        present = [f"{folder}/{card}.webp" for folder in ("thumbs", "archive")
                   if (self.directory / folder / f"{card}.webp").is_file()]
        if not present:
            raise AssertionError(f"导出缺卡图 {card}")
        self.wait(f"实卡图 {card}", lambda: any(self.wire[(path, 200)] and path in self.responses
                                               for path in present))

    def expect_page(self, number):
        self.expect_text(f"世界档案第 {number} 页", PAGE_COUNT, f"{number:02}/36", numbers=True)
        if number in STORY_ART:
            self.expect_art(STORY_ART[number])
        self.shot(f"story-{number:02}")

    def shot(self, key):
        if self.screenshots:
            self.page.screenshot(path=str(self.screenshots / f"{self.name}-{key}.png"))

    def open_contents(self):
        self.tap(221, 54)
        self.expect_text("世界档案目录", DIRECTORY_TITLE, "目录")
        self.shot("contents")

    def open_dijie(self):
        self.tap(738, 650)
        self.expect_page(1)
        self.open_contents()
        self.tap(161, 352)
        self.expect_page(13)
        self.expect_card("M10-52")

    def open_m10(self):
        self.tap(108, 52)
        self.expect_art("heroes/samsara")
        self.tap(540, 637)
        self.expect_art("packs/m1")
        for art in ("packs/m5", "packs/m9"):
            self.swipe((980, 392), (194, 392))
            self.expect_art(art)
        self.tap(453, 376)
        self.expect_text("M10 卡包详情", PACK_TITLE, "元气幻")
        self.expect_art("packs/m10")
        self.shot("m10-pack")

    def story(self):
        self.open_dijie()
        self.open_contents()
        self.tap(544, 550)
        self.expect_page(27)
        for number in range(28, 37):
            self.swipe((1035, 373), (535, 388))
            self.expect_page(number)
        self.expect_card("S7-23")
        self.expect_card("S7-44")
        self.expect_card("S7-24")
        self.open_m10()
        self.tap(892, 650)
        self.expect_text("M10 陈列盒", BOX_TITLE, "M10元气幻")
        self.expect_art("boxes/m10")
        self.shot("box")
        self.tap(628, 650)
        self.expect_text("M10 盒顶模式", BOX_HINT, "盒顶原画")
        self.expect_art("boxes/m10")
        self.shot("lid")
        path = next(path for path in self.art_checked if path.startswith("illustrations/boxes/m10."))
        if self.wire[(path, 200)] != 1:
            raise AssertionError(f"盒顶重复下载盒绘 {path}")

    def compact(self):
        self.open_dijie()
        self.swipe((1050, 383), (514, 392), cancel=True)
        self.expect_page(13)
        if self.received_art(STORY_ART[14]):
            raise AssertionError("取消翻页后载入了下一页")
        self.shot("page-canceled")
        self.swipe((1050, 383), (514, 392))
        self.expect_page(14)
        self.open_m10()
        rendered = set(self.responses)
        self.swipe((134, 413), (402, 413), cancel=True)
        self.expect_text("取消撕包后仍显示封口提示", TEAR_HINT, "滑动封口")
        if any(path.startswith(("archive/", "thumbs/")) for path in self.responses.keys() - rendered):
            raise AssertionError("取消撕包后请求了开包结果")
        self.shot("tear-canceled")
        self.swipe((134, 413), (402, 413))
        self.expect_text("撕开后显示卡背翻开提示", REVEAL_BANNER, "点按卡背翻开")
        self.wait("撕包成功后预取卡面", lambda: any(
            path.startswith(("archive/", "thumbs/")) and self.wire[(path, 200)]
            for path in self.responses.keys() - rendered
        ))
        self.shot("torn")
        self.tap(636, 657)
        self.expect_text("翻开整包并统计首次收录", REVEAL_RESULT, "新收录")
        self.wait("翻牌完成", lambda: not self.pending and time.monotonic() - self.last_request > 1.0)
        self.shot("revealed")
        self.tap(173, 266)
        self.expect_text("从结果页打开第一张实卡", PRINT_TITLE, "01/08", numbers=True)
        self.shot("first-card")
        self.tap(1055, 660)
        self.expect_text("依次查看本包卡面", PRINT_TITLE, "02/08", numbers=True)
        self.shot("second-card")

    def hall(self):
        def picker():
            self.tap(1138, 650)
            self.expect_text("底栏打开主题选择", (100, 82, 248, 146), "大厅主题")

        picker()
        self.shot("choices")
        # Browsing the eight local thumbnails must not download any other full painting.
        other = [key for key in self.responses
                 if key.startswith("illustrations/") and "/samsara." not in key]
        if other:
            raise AssertionError(f"选择页额外加载了大图 {other}")
        self.tap(25, 337)
        self.page.wait_for_timeout(400)
        for x, group in [(236, {"nightstar": "M1-93", "edict": "M2-53"}),
                         (505, {"origin": "CB-01", "oga": "G1-46", "clone": "M2-52"})]:
            picker()
            self.tap(x, 501)
            # Either collection may start at a random painting.
            unseen = set(group)
            while unseen:
                self.wait("收到本主题的新画", lambda: any(self.received_art("stories/" + k) for k in unseen))
                key = next(k for k in unseen if self.received_art("stories/" + k))
                unseen.remove(key)
                self.expect_art("stories/" + key)
                self.expect_card(group[key])
                self.page.wait_for_timeout(850)
                self.shot(key)
                if unseen:
                    self.tap(157, 510)
            self.tap(692, 49)
            self.page.wait_for_timeout(500)
            self.shot(key + "-clean")
            self.tap(921, 425)
            self.page.wait_for_timeout(400)
        picker()
        self.tap(768, 233)
        self.expect_art("heroes/sanctuary")
        self.expect_card("M2-51")
        self.page.wait_for_timeout(850)
        self.tap(157, 510)
        self.expect_art("realms/sanctuary")
        self.expect_card("M10-93")

    def report(self):
        self.wait("收齐本机资源响应", lambda: not self.pending and time.monotonic() - self.last_request > 0.7)
        print(f"PASS {self.name} | {sum(self.wire.values())} HTTP 响应，"
              f"{len(self.cache_ids)} 浏览器缓存，{len(self.art_reused)} 已验证插画复用，0 JS/Godot 错误")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, help="含 index.html 的 Web 导出目录")
    parser.add_argument("--flow", choices=("story", "compact", "hall", "all"), default="all")
    parser.add_argument("--chromium", default=shutil.which("chromium"))
    parser.add_argument("--timeout", type=float, default=14, help="单步等待上限，秒")
    parser.add_argument("--screenshots", type=Path, help="可选产物父目录")
    args = parser.parse_args()
    directory = args.directory.resolve()
    if any(not (directory / file).is_file() for file in ("index.html", "index.js", "index.wasm")):
        parser.error(f"不是完整 Web 导出目录：{directory}")
    if not shutil.which("tesseract") or not shutil.which("ffmpeg"):
        parser.error("需要 FFmpeg 与 Tesseract（eng 和 chi_sim）")
    screenshots = None
    if args.screenshots:
        args.screenshots.mkdir(parents=True, exist_ok=True)
        screenshots = Path(tempfile.mkdtemp(prefix="web-ui-", dir=args.screenshots.resolve()))
        print(f"截图：{screenshots}", flush=True)

    flags = [
        "--enable-webgl", "--use-angle=swiftshader", "--enable-unsafe-swiftshader",
        "--disable-background-timer-throttling", "--disable-renderer-backgrounding",
        "--disable-dev-shm-usage", "--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE localhost, EXCLUDE 127.0.0.1",
    ]
    with sync_playwright() as playwright:
        browser = playwright.chromium.launch(executable_path=args.chromium, args=flags)
        try:
            for flow in ("hall", "story", "compact") if args.flow == "all" else (args.flow,):
                width, height = (844, 390) if flow == "story" else (740, 360)
                with serve(directory) as (server, url):
                    context = browser.new_context(
                        viewport={"width": width, "height": height}, device_scale_factor=2,
                        is_mobile=True, has_touch=True, locale="zh-CN",
                    )
                    smoke = Smoke(context.new_page(), directory, server, url, args.timeout, screenshots, flow)
                    try:
                        smoke.start()
                        getattr(smoke, flow)()
                        smoke.report()
                    except Exception as error:
                        with contextlib.suppress(Exception):
                            smoke.shot("failure")
                        raise SystemExit(f"FAIL {flow} / {smoke.stage} | {error}") from error
                    finally:
                        context.close()
        finally:
            browser.close()


if __name__ == "__main__":
    main()
