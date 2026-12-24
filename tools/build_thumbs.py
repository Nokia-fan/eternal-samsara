#!/usr/bin/env python3
"""Generate 240px-wide WebP thumbnails for grid display.

Only downscales images wider than MAX_WIDTH (never upscales or re-encodes
already-small legacy thumbnails). Safe to run incrementally.
"""

from __future__ import annotations

import os
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE_DIR = ROOT / "archive"
THUMBS_DIR = ROOT / "thumbs"
MAX_WIDTH = 240
QUALITY = 68


def _ensure_pil() -> None:
    try:
        import PIL.Image  # noqa: F401
        return
    except ImportError:
        import glob
        for sp in glob.glob("/home/sigma/.cache/ew-archive/venv/lib/python*/site-packages"):
            if sp not in sys.path:
                sys.path.append(sp)


def _process_one(args: tuple[str, str]) -> tuple[str, int, int]:
    src_str, dst_str = args
    from PIL import Image

    src = Path(src_str)
    dst = Path(dst_str)
    if dst.is_file() and dst.stat().st_mtime >= src.stat().st_mtime:
        return "cached", dst.stat().st_size, src.stat().st_size
    try:
        with Image.open(src) as im:
            w, h = im.size
            if w <= MAX_WIDTH:
                if dst.exists():
                    dst.unlink()
                return "skip_small", 0, src.stat().st_size
            new_h = max(1, round(h * MAX_WIDTH / w))
            thumb = im.convert("RGB").resize((MAX_WIDTH, new_h), Image.Resampling.LANCZOS)
            tmp = dst.with_suffix(".tmp.webp")
            thumb.save(tmp, format="WEBP", quality=QUALITY, method=4)
            tmp.replace(dst)
            return "created", dst.stat().st_size, src.stat().st_size
    except Exception as exc:
        print(f"WARN {src.name}: {exc}", file=sys.stderr)
        return "error", 0, 0


def main() -> None:
    _ensure_pil()
    THUMBS_DIR.mkdir(parents=True, exist_ok=True)
    jobs: list[tuple[str, str]] = []
    # 1. All archive WebPs
    for src in sorted(ARCHIVE_DIR.glob("*.webp")):
        jobs.append((str(src), str(THUMBS_DIR / src.name)))
    # 2. Any structured card images in dist/images/ not already in archive/
    dist_imgs = ROOT / "docs" / "cards" / "lookup" / "dist" / "images"
    if dist_imgs.is_dir():
        for src in sorted(dist_imgs.glob("*.webp")):
            if not (ARCHIVE_DIR / src.name).is_file():
                jobs.append((str(src), str(THUMBS_DIR / src.name)))

    workers = min(8, os.cpu_count() or 4)
    counts = {"created": 0, "cached": 0, "skip_small": 0, "error": 0}
    total_thumb_bytes = 0
    total_src_bytes = 0
    with ProcessPoolExecutor(max_workers=workers) as pool:
        for status, tb, sb in pool.map(_process_one, jobs, chunksize=32):
            counts[status] += 1
            total_thumb_bytes += tb
            total_src_bytes += sb

    print(
        f"Thumbs ready: {counts} | thumbs={total_thumb_bytes/1024/1024:.1f} MB "
        f"(vs src={total_src_bytes/1024/1024:.1f} MB)"
    )


if __name__ == "__main__":
    main()
