"""Shared lobby. Only the authenticated reverse proxy supplies player identity."""
from __future__ import annotations

import re
import secrets
import sqlite3
import threading
import time
import unicodedata
from dataclasses import dataclass, field

from referee import RefereeError

NEW = dict(opening=5, draw=True, limit=8, extra=True)
CLASSIC = dict(opening=7, draw=False, limit=7, extra=False)
IDLE_SECONDS = 90
PLAY_SECONDS = 180
AWAY_SECONDS = 32
MAX_ROOMS = 100
MAX_WATCHERS = 64


class Denied(Exception):
    def __init__(self, message, status=409):
        super().__init__(message)
        self.status = status


def require(ok, message="房间已变化，请刷新。", status=409):
    if not ok:
        raise Denied(message, status)


def nickname(value):
    require(type(value) is str, "请输入昵称。", 400)
    name = " ".join(unicodedata.normalize("NFKC", value).split())
    require(1 <= len(name) <= 12 and any(c.isalnum() for c in name) and
            all(c.isalnum() or c in " _-·." for c in name),
            "昵称可用 1–12 个汉字、字母或数字，也可夹空格、点、短横和下划线。", 400)
    return name


def rules(value):
    require(type(value) is dict and value.keys() == NEW.keys()
            and type(value["draw"]) is bool and type(value["extra"]) is bool
            and type(value["opening"]) is int and 1 <= value["opening"] <= 10
            and type(value["limit"]) is int and 1 <= value["limit"] <= 15,
            "规则无效。起手 1–10 张，手牌上限 1–15 张。", 400)
    return value.copy()


def deck(value):
    require(type(value) is dict, "请选择一副实卡组。", 400)
    result = {}
    for zone, lo, hi in (("main", 50, 60), ("extra", 0, 25), ("side", 0, 15)):
        cards = value.get(zone, [])
        require(type(cards) is list and lo <= len(cards) <= hi and all(
            type(c) is str and re.fullmatch(r"[A-Za-z0-9_-]{1,32}", c) for c in cards),
            "主卡组需 50–60 张，额外不超过 25 张，备牌不超过 15 张。", 400)
        result[zone] = cards.copy()
    return result


@dataclass
class Room:
    number: str
    host: str
    seats: list = field(default_factory=lambda: [None, None])
    members: dict = field(default_factory=dict)  # id -> last contact (monotonic)
    away: set = field(default_factory=set)
    rules: dict = field(default_factory=NEW.copy)
    ready: dict = field(default_factory=dict)
    config: int = 1
    revision: int = 1
    round: int = 0
    views: list | None = None
    outcome: str = ""

    def seat(self, player):
        return self.seats.index(player) if player in self.seats else -1

    def reset_ready(self):
        self.config += 1
        self.ready.clear()


class Lobby:
    def __init__(self, path, referee, clock=time.monotonic):
        self.clock = clock
        self.engine = referee
        self.rooms = {}
        self.where = {}
        self.names = {}
        self.changes = threading.Condition()
        self.revision = 0
        self.boot = secrets.token_hex(6)
        self.waiting = {}
        self.rate = {}
        self.next_cleanup = 0
        self.db = sqlite3.connect(path, check_same_thread=False)
        self.db.executescript("""
            CREATE TABLE IF NOT EXISTS names (
                player TEXT PRIMARY KEY, name TEXT NOT NULL, folded TEXT NOT NULL UNIQUE
            );
            CREATE TABLE IF NOT EXISTS counter (
                singleton INTEGER PRIMARY KEY CHECK(singleton=1), last INTEGER NOT NULL
            );
            INSERT OR IGNORE INTO counter VALUES(1,99999);
        """)

    def close(self):
        self.engine.close()
        self.db.close()

    def _number(self):
        with self.db:
            self.db.execute("UPDATE counter SET last=last+1")
            return str(self.db.execute("SELECT last FROM counter").fetchone()[0])

    def _name(self, who):
        if who not in self.names:
            row = self.db.execute("SELECT name FROM names WHERE player=?", (who,)).fetchone()
            if row:
                self.names[who] = row[0]
            else:
                # A new account can play immediately without typing an alias.
                while True:
                    try:
                        self._set_name(who, f"旅人{secrets.randbelow(1000000):06d}")
                        break
                    except sqlite3.IntegrityError:
                        continue
        return self.names[who]

    def _set_name(self, who, name):
        with self.db:
            self.db.execute("""INSERT INTO names VALUES(?,?,?)
                ON CONFLICT(player) DO UPDATE SET name=excluded.name,folded=excluded.folded""",
                (who, name, name.casefold()))
        self.names[who] = name

    def _notify(self, room=None, *, public=True):
        if room:
            room.revision += 1
        if public:
            self.revision += 1
        self.changes.notify_all()

    def _finish(self, room, message):
        room.views = None
        room.outcome = message
        room.reset_ready()

    def _engine(self, **request):
        try:
            result = self.engine.request(request)
        except RefereeError:
            # Lost in-process callables cannot safely be reconstructed by a browser.
            for room in self.rooms.values():
                if room.views:
                    self._finish(room, "裁判连接已中断。本局作废，请重新准备。")
                    self._notify(room)
            raise Denied("裁判暂时不可用，请稍后重试。", 503)
        if result.get("error"):
            raise Denied(result["error"])
        return result

    def _apply_views(self, room, result):
        if result.get("aborted"):
            self._finish(room, "本局无法继续结算，已中止。请重新准备。")
            return
        view = result["views"][2]
        if view["over"]:
            winner = self._name(room.seats[view["winner"]])
            self._finish(room, f"{winner} 获胜 · {view['reason']}")
        else:
            room.views = result["views"]

    def _concede(self, room, who, reason):
        other = room.seats[1 - room.seat(who)]
        self._engine(op="drop", room=room.number)
        self._finish(room, f"{self._name(other)} 获胜 · {self._name(who)}{reason}")

    def _remove(self, room, who, timeout=False):
        if who in room.seats:
            if room.views:
                self._concede(room, who, "断线超时" if timeout else "退出对局")
            room.seats[room.seat(who)] = None
            room.reset_ready()
        del room.members[who]
        room.away.discard(who)
        del self.where[who]
        if not room.members:
            del self.rooms[room.number]
        elif who == room.host:
            room.host = next((x for x in room.seats if x), next(iter(room.members)))
        self._notify(room)

    def _cleanup(self, now):
        if now < self.next_cleanup:
            return
        self.next_cleanup = now + 2
        for room in list(self.rooms.values()):
            for who, seen in list(room.members.items()):
                age = now - seen
                if age >= (PLAY_SECONDS if room.views and who in room.seats else IDLE_SECONDS):
                    self._remove(room, who, True)
                elif age >= AWAY_SECONDS and who not in room.away:
                    room.away.add(who)
                    if who in room.ready and not room.views:
                        room.reset_ready()
                    self._notify(room)
        for who, entry in list(self.rate.items()):
            if now - entry[0] > 120 and who not in self.where:
                del self.rate[who]
                self.names.pop(who, None)

    def _touch(self, who, now):
        room = self.where.get(who)
        if room:
            room.members[who] = now
            if who in room.away:
                room.away.remove(who)
                self._notify(room)
        return room

    def _join(self, room, who, now, watch):
        seat = -1
        if not watch and not room.views and None in room.seats:
            seat = room.seats.index(None)
        if seat < 0:
            require(len(room.members) - sum(bool(x) for x in room.seats) < MAX_WATCHERS,
                    "观战位已满，请稍后再试。")
        room.members[who] = now
        self.where[who] = room
        if seat >= 0:
            room.seats[seat] = who
            # A player who readied while waiting need not repeat that tap.
        self._notify(room)

    def _handle(self, who, data, now, room):
        op = data["op"]
        if op == "rename":
            try:
                self._set_name(who, nickname(data.get("name")))
            except sqlite3.IntegrityError:
                raise Denied("这个昵称已有人使用，换一个试试。")
            self._notify(room)
            return
        if op in ("create", "join"):
            require(not room, "你已经在房间里。")
            if op == "create":
                require(len(self.rooms) < MAX_ROOMS, "大厅繁忙，请稍后再试。")
                room = Room(self._number(), who)
                self.rooms[room.number] = room
                self._join(room, who, now, False)
            else:
                number = data.get("number")
                require(type(number) is str and number in self.rooms, "找不到这个房间，请核对房间号。", 404)
                self._join(self.rooms[number], who, now, data.get("watch") is True)
            return
        require(room and data.get("number") == room.number, "你已离开这个房间。")
        seat = room.seat(who)
        if op == "leave":
            require(type(data.get("round")) is int and data["round"] == room.round
                    and data.get("playing") is bool(room.views),
                    "对局状态已变化，请确认后再退出。")
            self._remove(room, who)
            return
        if op in ("play", "concede"):
            require(seat >= 0, "观战者不能操作对局。", 403)
            require(room.views and type(data.get("round")) is int and data["round"] == room.round,
                    "本局已结束。")
            if op == "concede":
                self._concede(room, who, "认输")
            else:
                view = room.views[seat]
                require(type(data.get("step")) is int and data["step"] == view["step"],
                        "这一手已经处理，请查看最新战况。")
                require(view["actor"] == seat, "请等待对方操作。", 403)
                index = data.get("index")
                require(type(index) is int and 0 <= index < len(view["actions"]), "无效操作。", 400)
                self._apply_views(room, self._engine(op="play", room=room.number,
                                  player=seat, step=view["step"], index=index))
            self._notify(room, public=not room.views)
            return
        require(not room.views, "对局开始后，席位和规则已锁定。")
        require(type(data.get("config")) is int and data["config"] == room.config,
                "规则或席位已变化，请重新确认。")
        if op == "rules":
            require(who == room.host, "只有房主可以修改规则。", 403)
            new = rules(data.get("rules"))
            if new != room.rules:
                room.rules = new
                room.reset_ready()
        elif op == "seat":
            pos = data.get("seat")
            require(type(pos) is int and pos in (-1, 0, 1), "请选择有效席位。", 400)
            if seat == pos:
                return
            require(pos < 0 or room.seats[pos] is None, "这个位置已有人入座。")
            if pos < 0:
                require(len(room.members) - sum(bool(x) for x in room.seats) < MAX_WATCHERS,
                        "观战位已满，请稍后再试。")
            if seat >= 0:
                room.seats[seat] = None
            if pos >= 0:
                room.seats[pos] = who
            room.reset_ready()
        elif op == "ready":
            require(seat >= 0, "请先入座。", 403)
            if data.get("ready") is False:
                room.ready.pop(who, None)
            else:
                require(data.get("ready") is True, "请选择准备或取消。", 400)
                require(who not in room.ready, "你已准备，请取消准备后再更换卡组。")
                chosen = deck(data.get("deck"))
                self._engine(op="check", deck=chosen)
                # Only publish the second ready once the referee accepts both decks.
                if room.seats[1-seat] in room.ready:
                    result = self._engine(op="start", room=room.number, rules=room.rules,
                                          decks=[chosen if key == who else room.ready[key] for key in room.seats])
                    room.ready.clear()
                    room.round += 1
                    room.outcome = ""
                    self._apply_views(room, result)
                else:
                    room.ready[who] = chosen
        else:
            raise Denied("未知操作。", 400)
        self._notify(room)

    def _summary(self, room):
        return dict(number=room.number, title=self._name(room.host) + "的房间",
                    seats=[self._name(key) if key else "" for key in room.seats],
                    playing=bool(room.views), rules=room.rules,
                    watching=len(room.members) - sum(bool(x) for x in room.seats))

    def _version(self, who):
        room = self.where.get(who)
        prefix = f"{room.number}:{room.revision}" if room else f"lobby:{self.revision}"
        return f"{self.boot}:{prefix}"

    def _snapshot(self, who):
        room = self.where.get(who)
        response = dict(name=self._name(who), version=self._version(who))
        if not room:
            response["rooms"] = [self._summary(entry) for entry in reversed(self.rooms.values())]
            return response
        seat = room.seat(who)
        current = self._summary(room)
        current.update(seat=seat, host=who == room.host, owner=self._name(room.host),
                       config=room.config, round=room.round, outcome=room.outcome,
                       ready=[p in room.ready for p in room.seats],
                       watchers=[self._name(p) for p in room.members if p not in room.seats],
                       away=[self._name(p) for p in room.away])
        if room.views:
            current["game"] = room.views[seat if seat >= 0 else 2]
        elif who in room.ready:
            current["myDeck"] = room.ready[who]
        response["room"] = current
        return response

    def dispatch(self, who, data):
        require(type(data) is dict and type(data.get("op")) is str, "请求内容有误。", 400)
        require(data.get("account") == who, "已切换账号，请刷新页面。", 401)
        with self.changes:
            now = self.clock()
            start, count = self.rate.get(who, (now, 0))
            if now - start >= 5:
                start, count = now, 0
            require(count < 50, "操作过快，请稍候。", 429)
            self.rate[who] = (start, count + 1)
            self._cleanup(now)
            room = self._touch(who, now)
            if data["op"] == "status":
                version = data.get("version")
                if version == self._version(who):
                    require(self.waiting.get(who, 0) < 4, "同时打开的窗口过多。", 429)
                    self.waiting[who] = self.waiting.get(who, 0) + 1
                    try:
                        self.changes.wait_for(lambda: self._version(who) != version, timeout=10)
                        now = self.clock()
                        self._cleanup(now)
                        self._touch(who, now)
                        if version == self._version(who):
                            return {"unchanged": True}
                    finally:
                        self.waiting[who] -= 1
                        if not self.waiting[who]:
                            del self.waiting[who]
            else:
                self._handle(who, data, now, room)
            return self._snapshot(who)
