"""Loopback only. nginx authenticates both sites before forwarding JSON."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import threading

from referee import Referee
from rooms import Denied, Lobby


class OnlineServer(ThreadingHTTPServer):
    request_queue_size = 64
    daemon_threads = True

    def __init__(self, address, lobby):
        self.lobby = lobby
        self.slots = threading.BoundedSemaphore(192)
        super().__init__(address, OnlineHandler)

    def process_request(self, request, client_address):
        if not self.slots.acquire(blocking=False):
            self.shutdown_request(request)
            return
        try:
            request.settimeout(15)
            super().process_request(request, client_address)
        except BaseException:
            self.slots.release()
            raise

    def process_request_thread(self, request, client_address):
        try:
            super().process_request_thread(request, client_address)
        finally:
            self.slots.release()

    def service_actions(self):
        lobby = self.lobby
        with lobby.changes:
            try:
                lobby._cleanup(lobby.clock())
            except Denied:
                pass  # worker loss already invalidated active rounds


class OnlineHandler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def respond(self, status, value):
        body = json.dumps(value, ensure_ascii=False, separators=(",", ":")).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        try:
            self.wfile.write(body)
        except (BrokenPipeError, ConnectionResetError):
            pass

    def do_POST(self):
        if self.path != "/online":
            return self.respond(404, {})
        player = self.headers.get("X-Wheel-Player", "")
        if not re.fullmatch(r"space|[0-9a-f]{32}", player):
            return self.respond(401, {})
        if self.headers.get("Origin") != "https://homekey.top" or self.headers.get_content_type() != "application/json":
            return self.respond(403, {})
        try:
            length = int(self.headers.get("Content-Length", "0"))
            if not 0 < length <= 16384:
                return self.respond(413, {})
            data = json.loads(self.rfile.read(length))
            result = self.server.lobby.dispatch(player, data)
        except (ValueError, RecursionError):
            return self.respond(400, {"error": "请求内容有误。"})
        except Denied as error:
            return self.respond(error.status, {"error": str(error)})
        self.respond(200, result)


if __name__ == "__main__":
    root = Path(__file__).resolve().parent
    state = Path(os.environ["STATE_DIRECTORY"])
    engine = Referee(root / "project", os.environ["GODOT"])
    engine.request({"op": "ping"})
    lobby = Lobby(state / "names.db", engine)
    try:
        with OnlineServer(("127.0.0.1", 18864), lobby) as server:
            server.serve_forever()
    finally:
        lobby.close()
