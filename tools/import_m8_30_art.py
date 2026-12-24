"""Rebuild M8-30's catalog art and transparent WebP card-face samples from V4 PDFs."""
from __future__ import annotations

import base64
import hashlib
import json
import os
import sys
from pathlib import Path

import pymupdf
from pdf_card_art import render_pdf_card_webp

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_PDF_ROOT = Path("/mnt/M/媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版")
PDF_ROOT = Path(os.environ.get("ETERNAL_SAMSARA_PDF_ROOT", DEFAULT_PDF_ROOT))
PDF = PDF_ROOT / "M8" / "M8-30.pdf"
HTML = ROOT / "docs" / "cards" / "m8" / "M8.html"
ART = ROOT / "assets" / "prints" / "M8-30.jpg"
CARDS = ROOT / "data" / "cards" / "prints.json"
EXPANSION = ROOT / "data" / "cards" / "expansion.json"
WEBP_DIR = ROOT / "assets" / "prints" / "webp"
MAX_EDGE = 735
WEBP_QUALITY = 84


def _known_pdf_hashes() -> dict[str, str]:
    known: dict[str, str] = {}
    for source_file in (CARDS, EXPANSION):
        rows = json.loads(source_file.read_text(encoding="utf-8"))
        for row in rows:
            digest = row.get("sha256", row.get("pdf_sha256", ""))
            if digest:
                known[row["id"]] = digest
    return known


def _pdf_path(code: str) -> Path:
    series = code.split("-", 1)[0]
    return PDF_ROOT / series / f"{code}.pdf"


def render_transparent_webp(code: str, known_hashes: dict[str, str]) -> None:
    source = _pdf_path(code)
    if not source.is_file():
        raise FileNotFoundError(source)
    result = render_pdf_card_webp(
        source,
        WEBP_DIR / f"{code}.webp",
        expected_sha256=known_hashes.get(code, ""),
        max_edge=MAX_EDGE,
        quality=WEBP_QUALITY,
    )
    print(f"Prepared {result.output} from {source.name} ({result.cutout_method})")


def main() -> None:
    webp_ids = sys.argv[1:] or ["M8-30", "M1-08"]
    if not PDF.is_file():
        raise FileNotFoundError(PDF)
    cards = json.loads(CARDS.read_text(encoding="utf-8"))
    card = next(row for row in cards if row["id"] == "M8-30")
    digest = hashlib.sha256(PDF.read_bytes()).hexdigest()
    if card.get("sha256") != digest:
        raise ValueError("M8-30 PDF hash differs from data/cards/prints.json")

    with pymupdf.open(PDF) as doc:
        if len(doc) != 1:
            raise ValueError(f"Expected one PDF page, found {len(doc)}")
        page = doc[0]
        images = page.get_images(full=True)
        if len(images) != 1:
            raise ValueError(f"Expected one embedded card face, found {len(images)}")
        _, _, image_w, image_h = images[0][:4]
        if image_w < 1000 or image_h < 1400:
            raise ValueError(f"Embedded card face is too small: {image_w}x{image_h}")
        scale = max(image_w / page.rect.width, image_h / page.rect.height)
        pix = page.get_pixmap(
            matrix=pymupdf.Matrix(scale, scale),
            colorspace=pymupdf.csRGB,
            alpha=False,
        )
        ART.parent.mkdir(parents=True, exist_ok=True)
        pix.save(ART, jpg_quality=93)

    encoded = "data:image/jpeg;base64," + base64.b64encode(ART.read_bytes()).decode("ascii")
    source = HTML.read_text(encoding="utf-8")
    start = source.index("const cards=") + len("const cards=")
    end = source.index(", $=id=>", start)
    rows = json.loads(source[start:end])
    row = next(row for row in rows if row["id"] == "M8-30")
    row["image"] = encoded
    compact = json.dumps(rows, ensure_ascii=False, separators=(",", ":"))
    updated = source[:start] + compact + source[end:]
    temporary = HTML.with_suffix(HTML.suffix + ".tmp")
    temporary.write_text(updated, encoding="utf-8")
    temporary.replace(HTML)
    print(f"M8-30: {pix.width}x{pix.height} from PDF {digest}")
    known_hashes = _known_pdf_hashes()
    for code in webp_ids:
        render_transparent_webp(code, known_hashes)


if __name__ == "__main__":
    main()
