#!/usr/bin/env python3
"""Read-only comparison of local print caches with their exact source pages.

Requires PyMuPDF, numpy and opencv-python-headless. Correlation only ranks
items for visual review. A digest mismatch and a visual difference are distinct.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import cv2
import numpy as np
import pymupdf

ROOT = Path(__file__).resolve().parents[1]
PDF_ROOT = Path(os.environ.get("ETERNAL_SAMSARA_PDF_ROOT",
                              "/mnt/M/媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版"))
V3_ROOT = Path(os.environ.get("ETERNAL_SAMSARA_V3_ROOT", "/mnt/TheFirst/永轮图鉴v3.3"))
cv2.setNumThreads(1)


def sources():
    for registry in ["docs/cards/pdf_archive.json", "data/cards/prints.json"]:
        for row in json.loads((ROOT / registry).read_text()):
            name = row["source"]
            if "/" not in name:
                name = row["id"].split("-")[0] + "/" + name
            yield row["id"], name, row.get("sha256") or row.get("pdf_sha256")


def read_image(raw: bytes) -> np.ndarray:
    image = cv2.imdecode(np.frombuffer(raw, np.uint8), cv2.IMREAD_GRAYSCALE)
    if image is None:
        raise ValueError("undecodable file")
    return image


def fingerprint(image: np.ndarray) -> np.ndarray:
    # Compare the drawing, excluding outer bleed and the bulk of the text box.
    h, w = image.shape
    area = image[int(h * 0.12):int(h * 0.58), int(w * 0.12):int(w * 0.88)]
    return cv2.resize(area, (22, 18), interpolation=cv2.INTER_AREA).astype(np.float32)


def score(a: np.ndarray, b: np.ndarray) -> float:
    return round(float(cv2.matchTemplate(a, b, cv2.TM_CCOEFF_NORMED)[0, 0]), 4)


def inspect(job):
    card, name, sha = job
    result = {"id": card, "source": name}
    try:
        filename, _, fragment = name.partition("#")
        path = V3_ROOT / filename[5:] if filename.startswith("V3.3/") else PDF_ROOT / filename
        raw = path.read_bytes()
        face_bytes = (ROOT / "archive" / f"{card}.webp").read_bytes()
        face = fingerprint(read_image(face_bytes))
        thumb = ROOT / "thumbs" / f"{card}.webp"
        if thumb.is_file():
            result["thumbnail"] = score(face, fingerprint(read_image(thumb.read_bytes())))
        if fragment:
            if fragment != card or not card.startswith("C1-"):
                raise ValueError("unknown aggregate image fragment")
            # C1 hashes identify the individual archived WebP cuts, not a complete
            # original sheet. The fifth sheet is damaged. Do not infer its text.
            result["sheet_sha256"] = hashlib.sha256(raw).hexdigest()
            result["sha256"] = hashlib.sha256(face_bytes).hexdigest()
            result["verified"] = bool(sha) and result["sha256"] == sha
            return result
        digest = hashlib.sha256(raw).hexdigest()
        result["sha256"] = digest
        result["verified"] = bool(sha) and digest == sha
        if path.suffix.lower() == ".pdf":
            pymupdf.TOOLS.store_shrink(100)
            with pymupdf.open(stream=raw, filetype="pdf") as doc:
                page = doc[0]
                scale = 160.0 / max(page.rect.width, page.rect.height)
                pix = page.get_pixmap(matrix=pymupdf.Matrix(scale, scale), colorspace=pymupdf.csGRAY)
                reference = fingerprint(np.frombuffer(pix.samples, np.uint8).reshape(pix.height, pix.width))
        else:
            reference = fingerprint(read_image(raw))
        result["similarity"] = score(reference, face)
    except Exception as exc:
        result["reason"] = str(exc)
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ids", nargs="*", help="only these file IDs")
    parser.add_argument("--jobs", type=int, default=2)
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    rows = [item for item in sources() if not args.ids or item[0] in args.ids]
    missing = set(args.ids) - {item[0] for item in rows}
    if missing:
        parser.error(f"Unknown print IDs: {sorted(missing)}")
    # Recycle after 40 pages to bound large pixmap allocations in MuPDF.
    options = {"max_tasks_per_child": 10} if sys.version_info >= (3, 11) else {}
    with ProcessPoolExecutor(args.jobs, **options) as pool:
        data = list(pool.map(inspect, rows, chunksize=4))
    data.sort(key=lambda row: min(row.get("similarity", 1), row.get("thumbnail", -1)))
    if args.report:
        args.report.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
    suspects = [r for r in data if not r.get("verified") or "reason" in r
                or r.get("similarity", 1) < 0.75 or r.get("thumbnail", -1) < 0.90]
    print(f"{len(data)} sources, {sum(bool(r.get('verified')) for r in data)} hashes verified,"
          f" {len(suspects)} candidates for visual review")
    for row in suspects[:48]:
        print(row["id"], row.get("similarity"), row.get("thumbnail"), row.get("reason", row["source"]))


if __name__ == "__main__":
    main()
