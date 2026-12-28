"""黑盒测试 wheel service，使用临时 STATE_DIRECTORY 和随机密语。"""
import http.client
import importlib.util
import json
import os
import secrets
import tempfile
import threading
import unittest
from pathlib import Path


SERVICE = Path(__file__).with_name("service.py")


class ServiceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory(prefix="ew-wheel-test-")
        cls.old_state = os.environ.get("STATE_DIRECTORY")
        os.environ["STATE_DIRECTORY"] = cls.tmp.name
        spec = importlib.util.spec_from_file_location("ew_wheel_service_test", SERVICE)
        cls.service = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(cls.service)
        cls.server = cls.service.HTTPServer(("127.0.0.1", 0), cls.service.Handler)
        cls.host, cls.port = cls.server.server_address
        cls.request_thread = None

    @classmethod
    def tearDownClass(cls):
        cls.server.server_close()
        cls.service.db.close()
        if cls.old_state is None:
            os.environ.pop("STATE_DIRECTORY", None)
        else:
            os.environ["STATE_DIRECTORY"] = cls.old_state
        cls.tmp.cleanup()

    def request(self, method, path, data=None, cookie=None, origin=None):
        result = {}
        payload = None if data is None else json.dumps(data).encode()

        def client():
            conn = http.client.HTTPConnection(self.host, self.port, timeout=20)
            headers = {}
            if payload is not None:
                headers["Content-Type"] = "application/json"
                headers["Content-Length"] = str(len(payload))
            if cookie:
                headers["Cookie"] = cookie
            if origin is not None:
                headers["Origin"] = origin
            conn.request(method, path, body=payload, headers=headers)
            res = conn.getresponse()
            result.update(status=res.status, body=res.read(), headers=res.getheaders())
            conn.close()

        thread = threading.Thread(target=client)
        thread.start()
        self.server.handle_request()  # SQLite connection stays on this test thread.
        thread.join(25)
        self.assertFalse(thread.is_alive(), "HTTP client timed out")
        return result

    def post(self, path, data, cookie=None, origin="https://homekey.top"):
        return self.request("POST", path, data, cookie, origin)

    @staticmethod
    def cookie(response):
        return next(h.split(";", 1)[0] for k, h in response["headers"] if k.lower() == "set-cookie")

    def login(self, phrase):
        response = self.post("/wheel/login", {"phrase": phrase})
        self.assertEqual(response["status"], 204)
        return self.cookie(response)

    def test_deck_snapshot_same_phrase_on_two_devices(self):
        phrase = secrets.token_urlsafe(24)
        desktop = self.login(phrase)
        phone = self.login(phrase)
        self.assertNotEqual(desktop, phone)
        who = self.request("GET", "/check", cookie=desktop)
        self.assertEqual(who["status"], 204)
        account = dict(who["headers"])["X-Wheel-Player"]
        self.assertEqual(dict(self.request("GET", "/check", cookie=phone)["headers"])["X-Wheel-Player"], account)

        query = {"id": account, "read": True}
        self.assertEqual(self.post("/wheel/save", query)["status"], 401)
        self.assertEqual(self.post("/wheel/save", {"id": "other", "read": True}, desktop)["status"], 409)
        first = self.post("/wheel/save", query, phone)
        self.assertEqual(first["status"], 200)
        self.assertEqual(json.loads(first["body"]), {"rev": 0, "decks": {}, "album": {}})

        decks = {"测试卡组": {"main": ["M1-01"], "extra": ["M1-144"], "side": []}}
        album = {"M1-01": 2}
        self.assertEqual(self.post("/wheel/save", {"id": account, "rev": 0, "decks": decks, "album": album}, desktop)["status"], 204)
        self.assertEqual(self.post("/wheel/save", {"id": account, "rev": 0, "decks": {}}, phone)["status"], 409)
        read = self.post("/wheel/save", {**query, "rev": 0, "decks": {}}, phone)
        self.assertEqual(read["status"], 200)
        self.assertIn("application/json", dict(read["headers"])["Content-Type"])
        self.assertEqual(json.loads(read["body"]), {"rev": 1, "decks": decks, "album": album})
        self.assertEqual(json.loads(self.post("/wheel/save", query, desktop)["body"]), json.loads(read["body"]))

    def test_account_sessions_album_and_origin(self):
        phrase_a = secrets.token_urlsafe(24)
        phrase_b = secrets.token_urlsafe(24)
        cookie_a = self.login(phrase_a)
        cookie_b = self.login(phrase_b)
        self.assertNotEqual(cookie_a, cookie_b)

        check = self.request("GET", "/check", cookie=cookie_a)
        self.assertEqual(check["status"], 204)
        row = self.service.db.execute("SELECT id,rev FROM players ORDER BY rowid LIMIT 1").fetchone()
        account_id, rev = row
        self.assertTrue(dict(check["headers"]).get("X-Wheel-Player") == account_id)
        self.assertNotIn("X-Wheel-Player", dict(self.request("GET", "/check")["headers"]))
        saved = self.post("/wheel/save", {"id": account_id, "rev": rev, "album": {"M1-01": 2}}, cookie_a)
        self.assertEqual(saved["status"], 204)
        self.assertEqual(self.service.db.execute("SELECT album FROM players WHERE id=?", (account_id,)).fetchone()[0], '{"M1-01": 2}')

        other = self.request("GET", "/check", cookie=cookie_b)
        self.assertEqual(other["status"], 204)
        other_id = self.service.db.execute("SELECT id FROM players WHERE id<>?", (account_id,)).fetchone()[0]
        self.assertNotEqual(account_id, other_id)
        self.assertEqual(self.post("/wheel/save", {"id": other_id, "rev": 0, "album": {"M8-01": 1}}, cookie_a)["status"], 409)

        self.assertEqual(self.post("/wheel/save", {"id": account_id, "rev": 1, "album": {}}, cookie_a)["status"], 204)
        self.assertEqual(self.service.db.execute("SELECT album,rev FROM players WHERE id=?", (account_id,)).fetchone(), ('{}', 2))
        self.assertEqual(self.post("/wheel/save", {"id": account_id, "rev": 1, "album": {"M1-02": 1}}, cookie_a)["status"], 409)

        bad_origin = self.post("/wheel/save", {"id": account_id, "rev": 2, "album": {}}, cookie_a, "https://evil.example")
        self.assertEqual(bad_origin["status"], 403)
        logout = self.post("/wheel/logout", {}, cookie_a)
        self.assertEqual(logout["status"], 204)
        self.assertTrue(any(k.lower() == "set-cookie" and "Max-Age=0" in v for k, v in logout["headers"]))
        self.assertEqual(self.request("GET", "/check", cookie=cookie_a)["status"], 401)
        self.assertEqual(self.request("GET", "/check", cookie=cookie_b)["status"], 204)

    def test_login_validation_and_wrong_origin(self):
        self.assertEqual(self.post("/wheel/login", {"phrase": "short"})["status"], 400)
        self.assertEqual(self.post("/wheel/login", {"phrase": "valid phrase length"}, origin="https://evil.example")["status"], 403)


if __name__ == "__main__":
    unittest.main(verbosity=2)
