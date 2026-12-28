"""Isolated two-site lobby and authoritative game tests. No production database."""
from concurrent.futures import ThreadPoolExecutor
from unittest.mock import patch
import http.client
import json
import os
from pathlib import Path
import secrets
import tempfile
import threading
import unittest

from online import OnlineServer
from referee import Referee, RefereeError
from rooms import CLASSIC, Denied, Lobby, NEW, PLAY_SECONDS, IDLE_SECONDS

PROJECT = Path(os.environ.get("WHEEL_PROJECT", Path(__file__).resolve().parents[2]))
GODOT = os.environ.get("GODOT", Path.home()/".cache/eternal-samsara/godot-4.7")
DECK = dict(main=[f"M1-{x:02d}" for x in [*range(1, 15), 102, 98, 99] for _ in range(3)],
            extra=["M1-144", "M1-145", "M1-146"])
A, B, C, D = [secrets.token_hex(16) for _ in range(4)]
SPACE = "space"


class RoomTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.engine = Referee(PROJECT, GODOT)
        assert cls.engine.request({"op": "ping"}) == {"ok": True}

    @classmethod
    def tearDownClass(cls):
        cls.engine.close()

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.path = Path(self.tmp.name) / "test.db"
        self.now = 1000
        self.lobby = Lobby(self.path, self.engine, lambda: self.now)
        self.number = None

    def tearDown(self):
        for number in list(self.lobby.rooms):
            self.engine.request(dict(op="drop", room=number))
        self.lobby.db.close()
        self.tmp.cleanup()

    def send(self, who, op="status", **data):
        request = dict(op=op, account=who, number=self.number)
        request.update(data)
        return self.lobby.dispatch(who, request)

    def create(self):
        room = self.send(A, "create")["room"]
        self.number = room["number"]
        return room

    def play(self, who, room, kind):
        game = room["game"]
        index = next(i for i, option in enumerate(game["actions"]) if option["kind"] == kind)
        return self.send(who, "play", round=room["round"], step=game["step"], index=index)["room"]

    def start(self, rules=None):
        room = self.create()
        if rules:
            room = self.send(A, "rules", config=room["config"], rules=rules)["room"]
        self.send(B, "join")
        self.send(SPACE, "join")
        self.send(A, "ready", config=room["config"], ready=True, deck=DECK)
        return self.send(B, "ready", config=room["config"], ready=True, deck=DECK)["room"]

    def test_nickname_isolation_restart_and_host_transfer(self):
        initial = self.send(A)["name"]
        self.assertNotEqual(initial, self.send(SPACE)["name"])
        self.send(A, "rename", name="  梦之轮  ")
        self.send(SPACE, "rename", name="观星者")
        for name in ("", "    ", "\u202etest", "<i>", "ab\u200d", "星"*13, None, "梦之轮"):
            with self.assertRaises(Denied):
                self.send(B, "rename", name=name)
        room = self.create()
        self.assertEqual(room["title"], "梦之轮的房间")
        self.assertRegex(room["number"], r"^[0-9]{6,}$")
        self.assertEqual(self.send(SPACE)["rooms"][0]["number"], self.number)
        self.send(B, "join")
        self.assertEqual(self.send(SPACE, "join")["room"]["seat"], -1)
        self.send(A, "leave", round=0, playing=False)
        new = self.send(B)["room"]
        self.assertTrue(new["host"])
        self.assertEqual(new["title"], self.send(B)["name"]+"的房间")
        previous = self.number
        self.lobby.db.close()
        self.lobby = Lobby(self.path, self.engine, lambda: self.now)
        self.assertEqual(self.send(A)["name"], "梦之轮")
        self.assertEqual(self.send(SPACE)["name"], "观星者")
        self.assertNotEqual(previous, self.create()["number"])

    def test_seat_race_and_wait(self):
        room = self.create()
        version = self.send(A)["version"]
        with ThreadPoolExecutor(4) as pool:
            pending = pool.submit(self.send, A, "status", version=version)
            replies = list(pool.map(lambda who: self.send(who, "join")["room"], (B,C,SPACE)))
            self.assertNotEqual(pending.result(3)["version"], version)
        self.assertEqual(sorted(x["seat"] for x in replies), [-1, -1, 1])
        with self.assertRaises(Denied):
            self.send(A, "join")
        room = self.send(A, "seat", config=room["config"], seat=-1)["room"]
        self.assertEqual(room["watching"], 3)
        room = self.send(A, "seat", config=room["config"], seat=0)["room"]
        self.assertEqual(room["seat"], 0)
        self.assertEqual(room["watching"], 2)

    def test_rules_and_stale_ready(self):
        room = self.create()
        self.send(B, "join")
        self.send(B, "ready", ready=True, config=room["config"], deck=DECK)
        self.assertEqual(self.send(B)["room"]["myDeck"]["main"], DECK["main"])
        self.assertNotIn("myDeck", self.send(A)["room"])
        self.assertNotIn("myDeck", self.send(SPACE, "join", watch=True)["room"])
        with self.assertRaises(Denied):
            self.send(B, "ready", ready=True, config=room["config"], deck=DECK)
        with self.assertRaises(Denied):
            self.send(B, "rules", config=1, rules=CLASSIC)
        for bad in [dict(NEW, draw=1), dict(NEW, limit=-1), dict(NEW, opening=99), {}, None]:
            with self.assertRaises(Denied):
                self.send(A, "rules", config=1, rules=bad)
        updated = self.send(A, "rules", config=1, rules=CLASSIC)["room"]
        self.assertEqual(updated["ready"], [False, False])
        with self.assertRaises(Denied):
            self.send(B, "ready", config=1, ready=True, deck=DECK)
        for bad in [{}, dict(main=["M1-01"]*50), dict(main=["NO-100"]*50), dict(main=["EL-G1-BS-001"]*50)]:
            with self.assertRaises(Denied):
                self.send(A, "ready", config=updated["config"], ready=True, deck=bad)
        self.assertEqual(self.send(A)["room"]["ready"], [False, False])

    def test_referee_recovery(self):
        self.create()
        self.send(B, "join")
        self.send(A, "ready", config=1, ready=True, deck=DECK)
        with patch.object(self.engine, "request", side_effect=[{"error": ""}, RefereeError()]):
            with self.assertRaises(Denied) as fault:
                self.send(B, "ready", config=1, ready=True, deck=DECK)
            self.assertEqual(fault.exception.status, 503)
        self.assertEqual(self.send(A)["room"]["ready"], [True, False])
        room = self.send(B, "ready", config=1, ready=True, deck=DECK)["room"]
        self.assertTrue(room["playing"])
        with patch.object(self.engine, "request", side_effect=RefereeError()):
            with self.assertRaises(Denied):
                self.play(A, self.send(A)["room"], "keep")
        recovered = self.send(B)["room"]
        self.assertFalse(recovered["playing"])
        self.assertIn("作废", recovered["outcome"])
        self.assertEqual(recovered["ready"], [False, False])
        for who in [A,B]:
            room = self.send(who, "ready", config=recovered["config"], ready=True, deck=DECK)["room"]
        self.assertEqual(room["round"], 2)
        self.assertTrue(room["playing"])

    def test_private_views_and_stale_actions(self):
        room = self.start(CLASSIC)
        self.assertFalse(room["game"]["actions"])
        self.assertEqual(len(room["game"]["sides"][1]["hand"]), 7)
        self.assertNotIn("hand", room["game"]["sides"][0])
        viewer = self.send(SPACE)["room"]
        self.assertEqual(viewer["game"]["actions"], [])
        self.assertNotIn("extra", viewer["game"]["sides"][0])
        self.assertNotIn("hand", viewer["game"]["sides"][1])
        for secret in [A,B,SPACE,"M1-144","M1-01"]:
            self.assertNotIn(secret, json.dumps(viewer))
        for who in [B, SPACE]:
            with self.assertRaises(Denied):
                self.send(who, "play", round=1, step=0, index=0)
        self.play(A, self.send(A)["room"], "keep")
        with self.assertRaises(Denied):
            self.send(A, "play", round=1, step=0, index=0)
        self.play(B, self.send(B)["room"], "redraw")
        a = self.send(A)["room"]
        self.assertEqual(len(a["game"]["sides"][0]["hand"]), 7)
        a = self.play(A, a, "charge")
        self.assertEqual(len(a["game"]["sides"][0]["mana"]), 1)
        self.assertEqual(self.send(SPACE)["room"]["game"]["step"], 3)
        self.assertEqual(self.send(D, "join")["room"]["seat"], -1)
        self.assertEqual(self.send(A)["room"]["watching"], 2)
        for op in ["concede","rules","seat","ready"]:
            with self.assertRaises(Denied):
                self.send(SPACE, op, config=1, round=1, seat=0, ready=True, rules=NEW)
        self.play(A, a, "end")
        self.assertEqual(self.send(B)["room"]["game"]["actor"], 1)
        with self.assertRaises(Denied):
            self.send(A, "leave", round=0, playing=False)
        result = self.send(A, "concede", round=1)["room"]
        self.assertFalse(result["playing"])
        self.assertIn(self.send(B)["name"], result["outcome"])
        self.assertEqual(result["ready"], [False,False])
        for player in [A,B]:
            self.send(player, "ready", ready=True, deck=DECK, config=result["config"])
        self.assertEqual(self.send(B)["room"]["round"], 2)
        with self.assertRaises(Denied):
            self.send(A, "play", round=1, step=0, index=0)

    def test_custom_and_reconnect(self):
        room = self.start(dict(NEW, opening=6, limit=9, draw=False))
        self.assertEqual(room["game"]["sides"][1]["handCount"], 6)
        self.now += 45
        self.assertIn(room["seats"][1], self.send(A)["room"]["away"])
        self.assertEqual(self.send(B)["room"]["game"]["step"], 0)
        self.assertNotIn(room["seats"][1], self.send(A)["room"]["away"])
        self.now += PLAY_SECONDS - 10
        self.send(B)
        self.now += 14
        result = self.send(B)["room"]
        self.assertFalse(result["playing"])
        self.assertTrue(result["host"])
        self.assertIn("断线超时", result["outcome"])
        self.now += IDLE_SECONDS + 5
        self.assertEqual(self.send(SPACE)["rooms"], [])

    def test_independent_tables_and_rounds(self):
        self.start(CLASSIC)
        first = self.number
        second = self.send(C, "create")["room"]["number"]
        self.assertNotEqual(first, second)
        self.number = second
        self.send(D, "join")
        for who in (C, D):
            self.send(who, "ready", config=1, ready=True, deck=DECK)
        self.play(C, self.send(C)["room"], "keep")
        self.assertEqual(self.send(D)["room"]["game"]["actor"], 1)
        self.assertEqual(self.send(D)["room"]["game"]["sides"][0]["handCount"], 5)
        self.assertEqual(self.send(A)["room"]["game"]["step"], 0)
        self.assertEqual(self.send(A)["room"]["game"]["sides"][0]["handCount"], 7)
        with self.assertRaises(Denied):
            self.send(A, "play", step=0, round=1, index=0)
        self.send(C, "concede", round=1)
        self.number = first
        self.play(A, self.send(A)["room"], "redraw")
        self.assertEqual(self.send(B)["room"]["game"]["actor"], 1)
        self.assertFalse(self.send(D)["room"]["playing"])
        self.assertNotIn("game", self.send(C)["room"])

    def test_gateway_contract(self):
        server = OnlineServer(("127.0.0.1", 0), self.lobby)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            def post(origin, who, account):
                conn = http.client.HTTPConnection(*server.server_address, timeout=5)
                headers = {"Origin": origin, "X-Wheel-Player": who, "Content-Type": "application/json"}
                conn.request("POST","/online",json.dumps(dict(op="status",account=account)),headers)
                response = conn.getresponse()
                response.read()
                conn.close()
                return response.status
            self.assertEqual(post("https://homekey.top", "", A), 401)
            self.assertEqual(post("https://other.invalid", A, A), 403)
            self.assertEqual(post("https://homekey.top", SPACE, A), 401)
            self.assertEqual(post("https://homekey.top", SPACE, SPACE), 200)
            self.assertEqual(post("https://homekey.top", A, A), 200)
        finally:
            server.shutdown()
            thread.join()
            server.server_close()


if __name__ == "__main__":
    unittest.main(verbosity=2)
