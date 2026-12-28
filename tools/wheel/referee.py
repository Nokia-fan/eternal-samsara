"""Bounded JSON pipe to one headless Godot instance. No browser-supplied code."""
import json
import os
from pathlib import Path
import select
import subprocess
import time


class RefereeError(Exception):
    pass


class Referee:
    def __init__(self, project, binary):
        self.project = Path(project).resolve()
        self.binary = Path(binary).resolve()
        self.process = None

    def close(self):
        proc, self.process = self.process, None
        if not proc:
            return
        if proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(2)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()
        proc.stdin.close()
        proc.stdout.close()

    def _read(self, seconds):
        end = time.monotonic() + seconds
        buffer = bytearray()
        fd = self.process.stdout.fileno()
        while len(buffer) < 4 * 1024**2:
            left = end - time.monotonic()
            if left <= 0 or not select.select([fd], [], [], left)[0]:
                break
            block = os.read(fd, 65536)
            if not block:
                break
            buffer.extend(block)
            while b"\n" in buffer:
                line, _, buffer = buffer.partition(b"\n")
                if line.startswith(b"EW:"):
                    return json.loads(line[3:])
        raise RefereeError("engine response missing")

    def request(self, data):
        try:
            if not self.process:
                self.process = subprocess.Popen(
                    [self.binary, "--headless", "--single-threaded-scene", "--disable-crash-handler",
                     "--path", self.project, "--script", "res://tools/wheel/engine/Host.gd"],
                    stdin=subprocess.PIPE, stdout=subprocess.PIPE)
                if self._read(12) != {"ready": True}:
                    raise RefereeError("engine boot failed")
            msg = json.dumps(data, ensure_ascii=False, separators=(",", ":")).encode() + b"\n"
            self.process.stdin.write(msg)
            self.process.stdin.flush()
            result = self._read(6)
            if not isinstance(result, dict):
                raise RefereeError("invalid engine response")
            if data["op"] == "check" and not isinstance(result.get("error"), str):
                raise RefereeError("missing validation")
            if data["op"] in ("start", "play") and not result.get("error") and not result.get("aborted"):
                views = result.get("views")
                if not isinstance(views, list) or len(views) != 3 or not all(
                        isinstance(view, dict) and "over" in view and "actions" in view for view in views):
                    raise RefereeError("missing views")
            return result
        except (OSError, ValueError, RefereeError) as error:
            self.close()
            raise RefereeError("engine offline") from error
