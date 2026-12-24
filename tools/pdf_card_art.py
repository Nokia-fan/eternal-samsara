"""Create compact, transparent card-face WebP files from the same-number PDFs."""
from __future__ import annotations

import hashlib
from dataclasses import dataclass
from io import BytesIO
from pathlib import Path

import pymupdf
from PIL import Image, ImageDraw


@dataclass(frozen=True)
class CardArtResult:
    card_id: str
    output: Path
    source_sha256: str
    input_size: tuple[int, int]
    cropped_size: tuple[int, int]
    output_size: tuple[int, int]
    cutout_method: str
    output_bytes: int
    corner_alpha: tuple[int, int, int, int]


def _pdf_card_rgba(pdf_path: Path) -> tuple[Image.Image, str]:
    with pymupdf.open(pdf_path) as doc:
        if len(doc) != 1:
            raise ValueError(f"{pdf_path}: expected one page, found {len(doc)}")
        images = doc[0].get_images(full=True)
        candidates = [
            row for row in images
            if (row[2] >= 900 and row[3] >= 1300)
            or (row[2] >= 1300 and row[3] >= 900)
        ]
        if len(candidates) != 1:
            raise ValueError(f"{pdf_path}: expected one high-resolution card image, found {len(candidates)}")
        image_info = candidates[0]
        base = pymupdf.Pixmap(doc, image_info[0])
        if image_info[1]:
            mask = pymupdf.Pixmap(doc, image_info[1])
            if (base.width, base.height) != (mask.width, mask.height):
                raise ValueError(f"{pdf_path}: card image and soft mask dimensions differ")
            combined = pymupdf.Pixmap(base, mask)
            rgba = pymupdf.Pixmap(pymupdf.csRGB, combined)
            if not rgba.alpha or rgba.n != 4:
                raise ValueError(f"{pdf_path}: could not preserve the PDF soft mask")
            result = Image.open(BytesIO(rgba.tobytes("png"))).convert("RGBA")
            return result, "pdf_soft_mask"

        # A few PDFs flatten the card onto the image. Use only a geometric
        # rounded rectangle in that case; never infer transparency from color.
        rgb = pymupdf.Pixmap(pymupdf.csRGB, base)
        result = Image.frombytes("RGB", (rgb.width, rgb.height), rgb.samples).convert("RGBA")
        radius = max(1, round(min(rgb.width, rgb.height) * 0.022))
        alpha = Image.new("L", result.size, 0)
        ImageDraw.Draw(alpha).rounded_rectangle(
            (0, 0, rgb.width - 1, rgb.height - 1), radius=radius, fill=255
        )
        result.putalpha(alpha)
        return result, "geometric_rounded_mask"


def render_pdf_card_webp(
    pdf_path: Path,
    output_path: Path,
    *,
    expected_sha256: str = "",
    max_edge: int = 735,
    quality: int = 84,
) -> CardArtResult:
    pdf_path = Path(pdf_path)
    output_path = Path(output_path)
    digest = hashlib.sha256(pdf_path.read_bytes()).hexdigest()
    if expected_sha256 and digest != expected_sha256:
        raise ValueError(f"{pdf_path}: PDF hash differs from card data")
    image, cutout_method = _pdf_card_rgba(pdf_path)
    input_size = image.size

    alpha = image.getchannel("A")
    opaque = alpha.point(bytes(255 if value >= 128 else 0 for value in range(256)))
    bounds = opaque.getbbox()
    if bounds is None:
        raise ValueError(f"{pdf_path}: no visible card area in PDF mask")
    left, top, right, bottom = bounds
    pad = 2
    bounds = (
        max(0, left - pad),
        max(0, top - pad),
        min(image.width, right + pad),
        min(image.height, bottom + pad),
    )
    image = image.crop(bounds)
    cropped_size = image.size

    # Discard only near-transparent soft-mask fringe pixels. This makes the
    # rounded card corners unambiguously transparent without cutting the art.
    alpha = image.getchannel("A").point(bytes(0 if value <= 16 else value for value in range(256)))
    image.putalpha(alpha)

    factor = min(1.0, max_edge / max(image.size))
    if factor < 1.0:
        target = (max(1, round(image.width * factor)), max(1, round(image.height * factor)))
        image = image.resize(target, Image.Resampling.LANCZOS)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    image.save(
        output_path,
        format="WEBP",
        lossless=False,
        quality=quality,
        method=6,
        alpha_quality=100,
        exact=True,
    )
    with Image.open(output_path) as check:
        if check.mode != "RGBA":
            raise ValueError(f"{output_path}: WebP output has no alpha channel ({check.mode})")
        corner_alpha = tuple(
            check.getpixel(point)[3]
            for point in (
                (0, 0),
                (check.width - 1, 0),
                (0, check.height - 1),
                (check.width - 1, check.height - 1),
            )
        )
        # Antialiased rounded corners may retain a few low-alpha WebP values.
        # These are visually transparent; larger values indicate a square crop.
        if any(value > 5 for value in corner_alpha):
            raise ValueError(f"{output_path}: card corner alpha was not preserved: {corner_alpha}")
        output_size = check.size

    return CardArtResult(
        card_id=pdf_path.stem,
        output=output_path,
        source_sha256=digest,
        input_size=input_size,
        cropped_size=cropped_size,
        output_size=output_size,
        cutout_method=cutout_method,
        output_bytes=output_path.stat().st_size,
        corner_alpha=corner_alpha,
    )


def export_print_webps(
    cards: list[dict],
    pdf_root: Path,
    output_dir: Path,
    *,
    max_edge: int = 735,
    quality: int = 84,
) -> tuple[list[CardArtResult], list[str], list[tuple[str, str]]]:
    """Export same-number PDF art for all supplied card records."""
    jobs: list[tuple[str, Path, Path, str, int, int]] = []
    missing: list[str] = []
    for card in cards:
        code = card["id"]
        source = Path(pdf_root) / code.split("-", 1)[0] / f"{code}.pdf"
        if not source.is_file():
            missing.append(code)
            continue
        expected = card.get("sha256", card.get("pdf_sha256", ""))
        jobs.append((code, source, Path(output_dir) / f"{code}.webp", expected, max_edge, quality))

    results: list[CardArtResult] = []
    failures: list[tuple[str, str]] = []
    # PyMuPDF is not thread-safe. A sequential loop keeps this reusable helper
    # safe when called by the existing import_prints.py top-level script.
    for code, source, output, expected, edge, quality_value in jobs:
        try:
            results.append(render_pdf_card_webp(
                source,
                output,
                expected_sha256=expected,
                max_edge=edge,
                quality=quality_value,
            ))
        except Exception as error:  # Keep processing the other source PDFs.
            failures.append((code, str(error)))
    results.sort(key=lambda result: result.card_id)
    failures.sort(key=lambda item: item[0])
    missing.sort()
    return results, missing, failures
