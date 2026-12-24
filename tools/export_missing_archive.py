#!/usr/bin/env python3
"""Export missing PDF series from the local V4 CMYK archive into archive/*.webp
and append them to docs/cards/pdf_archive.json without altering existing entries.
"""

from __future__ import annotations

import hashlib
import json
import os
import re
from pathlib import Path

import pymupdf
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
PDF_ROOT = Path(
    os.environ.get(
        "ETERNAL_SAMSARA_PDF_ROOT",
        "/mnt/M/媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版",
    )
)
ARCHIVE_DIR = ROOT / "archive"
ARCHIVE_JSON = ROOT / "docs" / "cards" / "pdf_archive.json"

SPECIAL_IDS = {
    "G1/G1-10_SP-37.pdf": "G1-10-SP37",
    "GG/GG2014-07 -2.pdf": "GG2014-07v2",
    "GG/GG2015-04 - 2.pdf": "GG2015-04v2",
    "GG/GG2015-09 -2.pdf": "GG2015-09v2",
    "SP/赵云（修罗觉醒）.pdf": "SP-ZHAOYUN",
}


def card_id_for(rel_path: str, pdf_path: Path) -> str:
    if rel_path in SPECIAL_IDS:
        return SPECIAL_IDS[rel_path]
    stem = pdf_path.stem.strip()
    if re.match(r"^[A-Za-z0-9][A-Za-z0-9\-_]*$", stem):
        return stem
    cleaned = re.sub(r"\s+", "-", stem)
    cleaned = re.sub(r"[^A-Za-z0-9\-_]", "", cleaned)
    if not cleaned:
        raise ValueError(f"Cannot derive ASCII card ID for {rel_path}")
    return cleaned


def main() -> None:
    existing = json.loads(ARCHIVE_JSON.read_text(encoding="utf-8"))
    existing_sources = {item["source"] for item in existing}
    existing_ids = {item["id"] for item in existing}

    skip_dirs = {"M1", "M8"}
    new_records = []
    for series_dir in sorted(PDF_ROOT.iterdir()):
        if not series_dir.is_dir() or series_dir.name in skip_dirs:
            continue
        for pdf_path in sorted(series_dir.rglob("*.pdf")):
            rel = pdf_path.relative_to(PDF_ROOT).as_posix()
            if rel in existing_sources:
                continue
            card_id = card_id_for(rel, pdf_path)
            if card_id in existing_ids:
                raise ValueError(f"Duplicate card ID {card_id} for {rel}")
            raw = pdf_path.read_bytes()
            sha256 = hashlib.sha256(raw).hexdigest()
            out_path = ARCHIVE_DIR / f"{card_id}.webp"
            with pymupdf.open(stream=raw, filetype="pdf") as doc:
                if len(doc) != 1:
                    raise ValueError(f"{rel} has {len(doc)} pages (expected 1)")
                page = doc[0]
                scale = 810.0 / max(page.rect.width, page.rect.height)
                pix = page.get_pixmap(matrix=pymupdf.Matrix(scale, scale), colorspace=pymupdf.csRGB, alpha=False)
                img = Image.frombytes("RGB", (pix.width, pix.height), pix.samples)
                img.save(out_path, "WEBP", quality=86, method=6)
            existing_ids.add(card_id)
            new_records.append({"id": card_id, "source": rel, "sha256": sha256})

    if new_records:
        combined = existing + new_records
        tmp = ARCHIVE_JSON.with_suffix(".json.tmp")
        tmp.write_text(json.dumps(combined, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        tmp.replace(ARCHIVE_JSON)
    print(f"Added {len(new_records)} new scans. Total in pdf_archive.json: {len(existing) + len(new_records)}")


if __name__ == "__main__":
    main()
