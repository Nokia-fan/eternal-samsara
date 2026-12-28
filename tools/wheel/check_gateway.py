"""Exercise wheel-location.conf on loopback, with brand new temporary state.
Run from a staging directory containing service.py, sync.js, login.html,
wheel-location.conf, game/index.html and a build_referee.py output as 'backend'.
Requires an executable GODOT and nginx with the auth_request module.
"""
import http.client
import importlib.util
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import socket
import subprocess
import sys
import tempfile
import threading
import time


def check():
    base = Path.cwd()
    sys.path.insert(0, str(base / "backend"))
    from online import OnlineServer, Referee, Lobby

    with tempfile.TemporaryDirectory(prefix="gateway-", dir=base) as name:
        folder = Path(name)
        os.environ["STATE_DIRECTORY"] = name
        os.environ["HOME"] = name
        for part in ("service.py", "login.html", "sync.js", "game/index.html"):
            (folder / part).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(base / part, folder / part)

        spec = importlib.util.spec_from_file_location("isolated", folder / "service.py")
        login = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(login)
        login.db.close()
        login.db = login.sqlite3.connect(folder / "game.db", check_same_thread=False)
        auth = login.HTTPServer(("127.0.0.1", 0), login.Handler)
        engine = Referee(base / "backend/project", os.environ["GODOT"])
        assert engine.request({"op":"ping"})["ok"]
        lobby = Lobby(folder / "names.db", engine)
        online = OnlineServer(("127.0.0.1", 0), lobby)
        for server in (auth, online):
            threading.Thread(target=server.serve_forever, daemon=True).start()
        config = (base / "wheel-location.conf").read_text().replace(
            "127.0.0.1:18863", f"127.0.0.1:{auth.server_port}").replace(
            "127.0.0.1:18864", f"127.0.0.1:{online.server_port}").replace(
            "/opt/wheel-auth/game/", str(folder / "game") + "/")
        assert "18863" not in config and "18864" not in config
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        # Private login is simulated only on the isolated listener. No real
        # cookies, account data, server keys or public host access are needed.
        access = secrets.token_hex(24)
        nginx_conf = f"""
daemon off;
master_process off;
pid {folder}/gateway.pid;
error_log {folder}/errors warn;
events {{worker_connections 64;}}
http {{
    access_log off;
    client_body_temp_path {folder}/body;
    proxy_temp_path {folder}/proxy;
    fastcgi_temp_path {folder}/fastcgi;
    uwsgi_temp_path {folder}/uwsgi;
    scgi_temp_path {folder}/scgi;
    limit_req_zone $binary_remote_addr zone=wheel_signin:1m rate=10r/m;
    server {{
        listen 127.0.0.1:{port};
        location = /__assistant_auth {{
            internal;
            if ($http_x_test_space != "{access}") {{return 401;}}
            return 204;
        }}
        {config}
        location / {{return 404;}}
    }}
}}"""
        (folder / "nginx.conf").write_text(nginx_conf)
        gateway = subprocess.Popen(["nginx", "-p", str(folder), "-c", str(folder / "nginx.conf")],
                                   stderr=subprocess.DEVNULL)
        try:
            for _ in range(100):
                if gateway.poll() is not None:
                    raise RuntimeError("staging nginx failed to start")
                try:
                    with socket.create_connection(("127.0.0.1", port), timeout=1):
                        break
                except OSError:
                    time.sleep(.05)

            def request(path, data=None, cookie="", space=False, expected=200):
                conn = http.client.HTTPConnection("127.0.0.1", port, timeout=12)
                try:
                    headers = {"Origin":"https://homekey.top", "Content-Type":"application/json",
                               "Cookie":cookie, "X-Wheel-Player":secrets.token_hex(16)}
                    if space:
                        headers["X-Test-Space"] = access
                    conn.request("GET" if data is None else "POST", path,
                                 None if data is None else json.dumps(data).encode(), headers)
                    result = conn.getresponse()
                    text = result.read().decode()
                    assert result.status == expected, (path, result.status, expected)
                    assert result.getheader("X-Wheel-Player") is None
                    return result, text
                finally:
                    conn.close()

            def create_login():
                response, _ = request("/wheel/login", {"phrase":secrets.token_urlsafe(24)}, expected=204)
                cookie = response.getheader("Set-Cookie").split(";")[0]
                _, html = request("/wheel/", cookie=cookie)
                assert "window.ewProfile" in html and "online." in html
                identity = re.search(r'=\s*\["([0-9a-f]{32})",', html).group(1)
                return cookie, identity

            a = create_login()
            b = create_login()
            assert a[1] != b[1]

            def post(client, op, **fields):
                space = client is None
                cookie, identity = ("","space") if space else client
                response, body = request("/eternal-wheel/online" if space else "/wheel/online",
                    dict(op=op,account=identity,**fields), cookie, space)
                assert "no-store" in response.getheader("Cache-Control")
                return json.loads(body)

            request("/wheel/online", {"account":a[1], "op":"status"}, expected=401)
            request("/eternal-wheel/online", {"account":"space", "op":"status"}, a[0], expected=401)
            request("/wheel/online", {"account":b[1], "op":"status"}, a[0], expected=401)
            request("/__wheel_session", expected=404)
            post(a, "rename", name="晨星")
            room = post(a, "create")["room"]
            number = room["number"]
            assert post(None, "status")["rooms"][0]["title"] == "晨星的房间"
            assert post(None, "join", number=number)["room"]["seat"] == 1
            assert post(b, "join", number=number)["room"]["seat"] == -1
            deck = dict(main=[f"M1-{x:02d}" for x in [*range(1, 15), 102, 98, 99] for _ in range(3)],
                        extra=["M1-144", "M1-145", "M1-146"])
            for client in (a, None):
                post(client, "ready", number=number, config=room["config"], ready=True, deck=deck)
            game = post(b, "status")["room"]["game"]
            assert not game["actions"] and all("hand" not in side for side in game["sides"])
            post(a, "play", number=number, round=1, index=0, step=0)
            assert post(None,"status")["room"]["game"]["actor"] == 1
            post(None, "concede", number=number, round=1)
            assert "晨星 获胜" in post(b, "status")["room"]["outcome"]
            print("PASS nginx public auth, space boundary, private identity, 2 seats + watcher, headless match")
        finally:
            gateway.terminate()
            gateway.wait(timeout=10)
            for server in (auth, online):
                server.shutdown()
                server.server_close()
            login.db.close()
            lobby.close()


if __name__ == "__main__":
    check()
