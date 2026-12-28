"""Playwright integration with isolated passphrases, the real Web build and headless Godot.
Usage: GODOT=/path/to/godot python3 -B tools/wheel/check_web.py WEB_OUT SERVER_PROJECT SHOTS
"""
from contextlib import contextmanager
from http.client import HTTPConnection
from http.server import ThreadingHTTPServer
import importlib.util
import json
import mimetypes
import os
from pathlib import Path
import secrets
import shutil
import sqlite3
import sys
import tempfile
import threading
from urllib.parse import unquote, urlsplit

from playwright.sync_api import sync_playwright, expect

from online import OnlineServer
from referee import Referee
from rooms import Lobby

WHEEL = Path(__file__).resolve().parent
PROJECT = WHEEL.parents[1]


@contextmanager
def serve(web, project):
    """Mock only the private-space login and nginx, entirely on loopback."""
    with tempfile.TemporaryDirectory(prefix="ew-multi-") as folder:
        root = Path(folder)
        for name in ("login.html", "sync.js", "service.py"):
            shutil.copy2(WHEEL / name, root / name)
        (root / "game").symlink_to(web)
        os.environ["STATE_DIRECTORY"] = folder
        spec = importlib.util.spec_from_file_location("ew_check", root / "service.py")
        login = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(login)
        login.db.close()
        login.db = sqlite3.connect(root / "game.db", check_same_thread=False)
        lock = threading.Lock()
        lobby = Lobby(root / "names.db", Referee(project, os.environ["GODOT"]))
        online = OnlineServer(("127.0.0.1", 0), lobby)

        class Gateway(login.Handler):
            def do_POST(self):
                if self.path not in ("/wheel/online", "/eternal-wheel/online"):
                    with lock:
                        return super().do_POST()
                with lock:
                    who = self.player() if self.path == "/wheel/online" else ("space",)
                if not who:
                    return self.send(401)
                assert self.headers.get("Origin") == login.origin
                body = self.rfile.read(int(self.headers["Content-Length"]))
                conn = HTTPConnection("127.0.0.1", online.server_port, timeout=22)
                try:
                    conn.request("POST", "/online", body, {
                        "Content-Type": self.headers.get("Content-Type"),
                        "Origin": "https://homekey.top", "X-Wheel-Player": who[0]})
                    reply = conn.getresponse()
                    try:
                        self.send(reply.status, reply.read().decode(), "application/json")
                    except (BrokenPipeError, ConnectionResetError):
                        pass
                finally:
                    conn.close()

            def do_GET(self):
                part = unquote(urlsplit(self.path).path)
                if part == "/favicon.ico":
                    return self.send(204)
                if part.startswith("/wheel/"):
                    with lock:
                        if part == "/wheel/":
                            return super().do_GET()
                        if not self.player():
                            return self.send(401)
                elif not part.startswith("/eternal-wheel/"):
                    return self.send(404)
                name = Path(part.split("/", 2)[-1] or "index.html")
                if ".." in name.parts or name.is_absolute() or not name.parts:
                    return self.send(404)
                base = PROJECT if name.parts[0] in ("archive", "thumbs") else web
                path = base / name
                if not path.is_file() or not path.resolve().is_relative_to(base):
                    return self.send(404)
                self.send_response(200)
                self.send_header("Content-Type", mimetypes.guess_type(name.name)[0] or "application/octet-stream")
                self.send_header("Cache-Control", "private, no-cache")
                if Path(str(path) + ".gz").is_file() and "gzip" in self.headers.get("Accept-Encoding", ""):
                    self.send_header("Content-Encoding", "gzip")
                    path = Path(str(path) + ".gz")
                self.send_header("Content-Length", str(path.stat().st_size))
                self.end_headers()
                try:
                    with path.open("rb") as data:
                        shutil.copyfileobj(data, self.wfile)
                except (BrokenPipeError, ConnectionResetError):
                    pass

        with ThreadingHTTPServer(("127.0.0.1", 0), Gateway) as http, online:
            login.origin = f"http://127.0.0.1:{http.server_port}"
            for server in (http, online):
                threading.Thread(target=server.serve_forever, daemon=True).start()
            try:
                yield login.origin, lobby
            finally:
                http.shutdown()
                online.shutdown()
                with lock:
                    login.db.close()
                with lobby.changes:
                    for room in list(lobby.rooms.values()):
                        for who in list(room.members):
                            lobby._remove(room, who)
                    lobby.close()


def button(page, action):
    return page.locator(f'button[data-do="{action}"]')


def check(browser, url, lobby, shots):
    errors = []
    pages = []

    def snap(p, name):
        p.wait_for_timeout(400)
        p.screenshot(path=str(shots / (name + ".png")))
        print(name, flush=True)
        assert not errors, errors

    def open_game(secret=None, fragment="", size=(960, 540)):
        c = browser.new_context(viewport=dict(zip(("width", "height"), size)),
                                device_scale_factor=1, is_mobile=True, has_touch=True, locale="zh-CN")
        p = c.new_page()
        pages.append(p)
        p.set_default_timeout(15000)
        p.on("response", lambda r: errors.append((r.status, urlsplit(r.url).path)) if r.status >= 400 else None)
        p.on("pageerror", lambda e: errors.append("JS " + e.name))
        p.on("console", lambda m: errors.append("engine " + m.text[:90]) if
             "SCRIPT ERROR" in m.text or m.type == "error" else None)
        p.on("dialog", lambda d: (errors.append("dialog"), d.dismiss()))
        p.goto(url + ("/wheel/" if secret else "/eternal-wheel/") + fragment, wait_until="domcontentloaded")
        if secret:
            p.locator("input").fill(secret)
            with p.expect_response("**/wheel/login") as response:
                p.locator("button").tap()
            assert response.value.status == 204
        p.wait_for_selector("canvas", timeout=60000)
        p.wait_for_function("""() => {
            const s=document.getElementById('status')
            return !!window.ewOnline && document.querySelector('canvas')?.width &&
                (!s || getComputedStyle(s).display==='none')
        }""", timeout=60000)
        p.wait_for_timeout(2600)
        return p

    try:
        first = secrets.token_urlsafe(24)
        a = open_game(first)
        snap(a, "01-home")
        def nickname(p, value):
            p.locator('#nickname input').fill(value)
            p.locator('#nickname button').tap()
            expect(p.locator('#nickname')).to_have_count(0)

        def enter(p):
            p.touchscreen.tap(100, 319)
            button(p, "create").wait_for()

        def set_size(p, width, height):
            p.set_viewport_size({"width": width, "height": height})
            p.wait_for_timeout(350)
            overflow = p.locator(".page").evaluate("el=>el.scrollWidth - el.clientWidth")
            assert overflow < 2, (width, height, overflow)

        a.touchscreen.tap(373, 33)
        a.locator("#nickname").wait_for()
        snap(a, "02-nickname")
        nickname(a, "星火旅人")
        enter(a)
        expect(a.locator("#self-name")).to_contain_text("星火旅人")
        snap(a, "03-lobby")
        button(a, "close").tap()
        a.wait_for_timeout(500)
        enter(a)
        button(a, "create").tap()
        number = button(a, "copy").locator("strong").inner_text()
        assert number.isdigit() and len(number) == 6
        expect(a.locator("h1")).to_have_text("星火旅人的房间")
        assert a.locator("#deck option").count() >= 18
        button(a, "edit-rules").tap()
        button(a, "classic").tap()
        a.locator('#rules [name="opening"]').select_option(label="6 张")
        snap(a, "04-rules")
        a.locator("#rules .primary").tap()
        expect(a.locator(".summary")).to_contain_text("自定义")
        expect(a.locator(".summary")).to_contain_text("6 张")
        snap(a, "05-waiting")
        b = open_game()
        enter(b)
        expect(b.locator(".room-row")).to_contain_text("星火旅人的房间")
        button(b, "profile").tap()
        nickname(b, "月下行者")
        snap(b, "06-lobby-space")
        b.locator("#digits").fill(number)
        b.locator("#join button").tap()
        expect(b.locator(".seat-1.mine")).to_contain_text("月下行者")
        expect(b.locator(".summary")).to_contain_text("房主设置")
        assert not button(b, "edit-rules").count()
        button(b, "ready").tap()
        expect(a.locator(".seat-1")).to_contain_text("已准备")
        button(a, "edit-rules").tap()
        a.locator('#rules [name="draw"]').check()
        a.locator("#rules .primary").tap()
        expect(b.locator(".seat-1")).to_contain_text("未准备")
        spectator = open_game(secrets.token_urlsafe(24), "#room=" + number)
        w = spectator
        expect(w.locator(".observe-note")).to_contain_text("你正在观战")
        button(w, "profile").tap()
        nickname(w, "观星者")
        expect(a.locator(".watchers")).to_contain_text("观星者")
        snap(w, "07-waiting-observer")
        button(w, "leave").tap()
        expect(w.locator(".room-row")).to_contain_text("已满座")
        button(w, "watch").tap()
        expect(w.locator(".observe-note")).to_be_visible()
        set_size(a, 1366, 768)
        snap(a, "08-room")
        set_size(b, 390, 844)
        snap(b, "09-room-portrait")
        b.locator("#deck").select_option(index=1)
        button(b, "ready").tap()
        expect(a.locator(".seat-1")).to_contain_text("已准备")
        b.reload(wait_until="domcontentloaded")
        b.locator("#deck:disabled").wait_for(timeout=60000)
        assert b.locator("#deck").input_value() == "1"
        expect(b.locator(".seat-1.mine")).to_contain_text("月下行者")
        button(a, "ready").tap()
        expect(a.locator(".hand-card")).to_have_count(6)
        expect(b.locator(".hand-card")).to_have_count(6)
        expect(w.locator(".observer")).to_contain_text("观战中")
        assert not w.locator(".hand-card, .command").count()
        pics = a.locator(".hand-card img")
        expect(pics).to_have_count(6)
        assert pics.evaluate_all("async all=>{await Promise.all(all.map(el=>el.decode()));return all.every(el=>el.naturalWidth>0)}")
        with lobby.changes:
            sides = lobby.rooms[number].views
            for owner in range(2):
                assert len(sides[owner]["sides"][owner]["hand"]) == 6
                for who in (1 - owner, 2):
                    assert not ({"hand", "stones", "extra"} & sides[who]["sides"][owner].keys())
            assert not sides[2]["actions"] and not sides[1]["actions"]
        snap(a, "10-opening")
        snap(b, "11-opening-portrait")
        snap(w, "12-spectator")
        a.locator(".cmd-keep").tap()
        b.locator(".cmd-redraw").tap()
        for _ in range(8):
            with lobby.changes:
                game = lobby.rooms[number].views[2]
                actor = game["actor"]
                moves = lobby.rooms[number].views[actor]["actions"]
            p = (a, b)[actor]
            if any(move["kind"] == "end" for move in moves):
                break
            if any(move["kind"] == "pass" for move in moves):
                p.locator(".cmd-pass").tap()
            elif any(move["kind"] in ("keep", "redraw") for move in moves):
                p.wait_for_timeout(300)
            else:
                button(p, "choices").tap()
                p.locator(".choice-list .command").first.tap()
            p.wait_for_timeout(300)
        expect(a.locator(".cmd-end")).to_be_visible()
        expect(a.locator(".hand-card")).to_have_count(7)
        a.locator('.bottom [data-zone="extra"]').tap()
        expect(a.locator(".pile-grid .pile-card")).to_have_count(3)
        button(a, "dismiss").tap()
        a.locator(".hand-card").first.tap()
        snap(a, "13-choose")
        a.locator(".cmd-charge").first.tap()
        expect(w.locator(".bottom .counts")).to_contain_text("手牌 6")
        snap(a, "14-action")
        button(w, "game-menu").tap()
        button(w, "leave").tap()
        expect(w.locator(".room-row")).to_contain_text("对战中")
        set_size(w, 390, 844)
        snap(w, "15-live-directory")
        button(w, "watch").tap()
        expect(w.locator(".observer")).to_contain_text("观战中")
        snap(w, "16-portrait-spectator")
        set_size(w, 320, 568)
        set_size(w, 640, 360)
        set_size(b, 800, 360)
        snap(b, "17-action-landscape")
        button(b, "game-menu").tap()
        button(b, "concede").tap()
        button(b, "confirm-concede").tap()
        expect(a.locator(".outcome")).to_contain_text("星火旅人 获胜")
        expect(w.locator(".outcome")).to_contain_text("月下行者认输")
        snap(a, "18-end")
        set_size(w, 320, 568)
        set_size(b, 720, 360)
        button(a, "leave").tap()
        expect(b.locator("h1")).to_have_text("月下行者的房间")
        expect(b.locator(".summary")).to_contain_text("修改规则")
        button(w, "leave").tap()
        button(b, "leave").tap()
        expect(a.locator("#room-count")).to_have_text("0")
        button(a, "create").tap()
        assert button(a, "copy").locator("strong").inner_text() != number
        button(a, "leave").tap()
        for p in (a, b, w):
            p.context.close()
        again = open_game(first)
        enter(again)
        expect(again.locator("#self-name")).to_contain_text("星火旅人")
        set_size(again, 320, 568)
        set_size(again, 720, 360)
        # Swap which site hosts. Save a distinct deck via the same cloud
        # bridge as the builder, then sign into that account on a fresh device.
        saved = {"name":"星火自组", "extra":["MS-WATER","MS-FIRE","MS-FIRE"], "side":[],
                 "main":[f"M1-{x:02d}" for x in [*range(1, 15), 102, 98, 99] for _ in range(3)]}
        with again.expect_response(lambda r: r.url.endswith("/wheel/save") and r.status == 204) as response:
            again.evaluate("deck=>window.ewSaveDecks(JSON.stringify({[deck.name]:deck}))", saved)
        assert response.value.status == 204
        again.context.close()
        host = open_game()
        enter(host)
        expect(host.locator("#self-name")).to_contain_text("月下行者")
        button(host, "create").tap()
        expect(host.locator("h1")).to_have_text("月下行者的房间")
        assert "星火自组" not in host.locator("#deck").inner_text()
        other = open_game(first)
        enter(other)
        button(other, "join").tap()
        expect(other.locator(".seat-1.mine")).to_contain_text("星火旅人")
        button(other, "stand").tap()
        expect(other.locator(".observe-note")).to_be_visible()
        button(other, "sit").tap()
        other.locator("#deck").select_option(label="我的 · 星火自组")
        button(other, "ready").tap()
        expect(host.locator(".seat-1")).to_contain_text("已准备")
        button(host, "ready").tap()
        expect(other.locator(".hand-card")).to_have_count(5)
        other.locator('.bottom [data-zone="extra"]').tap()
        stones = other.locator(".pile-grid img")
        expect(stones).to_have_count(3)
        assert stones.evaluate_all("""async all=>{
            await Promise.all(all.map(el=>el.decode()))
            return all.every(el=>el.src.startsWith('data:image/png;') && el.naturalWidth>0)
        }""")
        button(other, "dismiss").tap()
        button(other, "game-menu").tap()
        button(other, "leave").tap()
        button(other, "confirm-leave").tap()
        expect(host.locator(".outcome")).to_contain_text("月下行者 获胜")
        button(host, "leave").tap()
        expect(other.locator("#room-count")).to_have_text("0")
        print("PASS space host, join by list, switch seats, saved deck sync, extra stones, leave", flush=True)
        assert not errors, errors
        print("PASS two independent passphrases + space, private hands, one tap, rules, number, link, watch, charge, concede, host transfer, nickname persistence", flush=True)
    except BaseException:
        for i, p in enumerate(pages):
            if not p.is_closed():
                try:
                    p.screenshot(path=str(shots / ("failure-" + str(i) + ".png")), timeout=4000)
                except Exception:
                    pass
        print("Browser issues", errors, flush=True)
        raise


if __name__ == "__main__":
    out, project, shots = (Path(path).resolve() for path in sys.argv[1:])
    shots.mkdir(parents=True, exist_ok=True)
    with serve(out, project) as (url, lobby), sync_playwright() as pw:
        chrome = pw.chromium.launch(executable_path=os.environ.get("CHROME", "/usr/bin/chromium"),
            args=["--enable-webgl", "--use-angle=swiftshader", "--enable-unsafe-swiftshader",
                  "--disable-background-timer-throttling", "--disable-renderer-backgrounding",
                  "--disable-dev-shm-usage", "--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE localhost, EXCLUDE 127.0.0.1"])
        try:
            check(chrome, url, lobby, shots)
        finally:
            chrome.close()
