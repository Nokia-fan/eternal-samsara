#!/usr/bin/env python3
"""Download and/or import ALL card image attachments (including 修复打印候选,
原始卡图, 单卡原图摘取, and 参考图) from the Feishu Base
`NURUbHSZBaqymJsP6kMcScydnVc` (永恒之轮卡面收集).

Two supported, documented modes:
1) --import-zips <dir_or_zip...>
   Import one or more attachment ZIP archives exported by the Feishu Desktop
   client (Bulk Download / Export with attachments).
2) --sync-api
   Pull every attachment token and file directly via Feishu's official OpenAPI
   (requires FEISHU_USER_TOKEN or FEISHU_APP_ID + FEISHU_APP_SECRET).

Safety guarantees:
- Never downgrades an existing higher-resolution image in archive/.
- Tracks downloaded files in a manifest for resumable, idempotent runs.
- Recognizes real printed card IDs such as `实印WD-110`, `原印ST2-61`, `S11C-20`.
"""

from __future__ import annotations

import argparse
import io
import json
import os
import re
import sys
import urllib.parse
import urllib.request
import zipfile
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP_TOKEN = "NURUbHSZBaqymJsP6kMcScydnVc"
ARCHIVE_DIR = ROOT / "archive"
RAW_DIR = ROOT / "docs" / "cards" / "sources" / "feishu" / "attachments"
MANIFEST_PATH = ROOT / "docs" / "cards" / "lookup" / "feishu_attachments_manifest.json"
MISSING_CARDS_PATH = ROOT / "docs" / "cards" / "lookup" / "feishu_missing_cards.json"

IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".bmp"}
PDF_EXTS = {".pdf"}
ATTACHMENT_FIELDS = ("原始卡图", "修复打印候选", "单卡原图摘取", "参考图", "原图对照")
PRIORITY_WEIGHT = {
    "原始卡图": 3,
    "修复打印候选": 2,
    "单卡原图摘取": 2,
    "参考图": 1,
    "原图对照": 1,
}


def norm_card_id(raw: str) -> str:
    s = str(raw or "").strip().upper().replace("—", "-").replace("–", "-").replace(" ", "")
    m = re.match(r"^([A-Z0-9]+)-0*(\d+)([A-Z0-9]*)$", s)
    if m:
        return f"{m.group(1)}-{int(m.group(2)):02d}{m.group(3)}"
    return s


def extract_card_id_from_filename(name: str) -> str:
    """Prefer explicit printed IDs (`实印...`, `原印...`) over legacy IDs."""
    stem = Path(name).stem
    for pat in (
        r"(?:实印|原印)\s*([A-Za-z0-9]+-\s*[A-Za-z]?\d+[A-Za-z0-9]*)",
        r"查卡器参考_([A-Za-z0-9]+-\s*[A-Za-z]?\d+[A-Za-z0-9]*)",
        r"^([A-Za-z0-9]+-\s*[A-Za-z]?\d+[A-Za-z0-9]*)(?:[_\s\.\-]|$)",
    ):
        m = re.search(pat, stem, re.IGNORECASE)
        if m:
            return norm_card_id(m.group(1))
    return ""


def image_area(path: Path) -> int:
    if not path.is_file():
        return 0
    try:
        from PIL import Image
        with Image.open(path) as im:
            return im.size[0] * im.size[1]
    except Exception:
        return 0


def convert_to_webp_if_better(src_path: Path, card_id: str, dry_run: bool = False) -> tuple[bool, str]:
    """Convert JPG/PNG/PDF to WebP in archive/ only if strictly larger resolution."""
    from PIL import Image

    ext = src_path.suffix.lower()
    if ext in PDF_EXTS:
        import pymupdf
        doc = pymupdf.open(src_path)
        page = doc[0]
        zoom = 600.0 / page.rect.width
        pix = page.get_pixmap(matrix=pymupdf.Matrix(zoom, zoom), alpha=False)
        im = Image.frombytes("RGB", [pix.width, pix.height], pix.samples)
    elif ext in IMAGE_EXTS:
        im = Image.open(src_path).convert("RGB")
    else:
        return False, f"skip unsupported ext {ext}"

    new_w, new_h = im.size
    new_area = new_w * new_h
    dst = ARCHIVE_DIR / f"{card_id}.webp"
    old_area = image_area(dst)
    if old_area and new_area <= old_area:
        return False, f"keep existing {dst.name} ({old_area} >= {new_area})"

    if not dry_run:
        im.save(dst, format="WEBP", quality=90, method=6)
    return True, f"updated {dst.name} -> {new_w}x{new_h} (was {old_area} px)"


def update_missing_cards_json(updated_ids: dict[str, str]) -> None:
    if not updated_ids or not MISSING_CARDS_PATH.is_file():
        return
    cards = json.loads(MISSING_CARDS_PATH.read_text(encoding="utf-8"))
    changed = 0
    for c in cards:
        cid = c["id"]
        if cid in updated_ids:
            c["image"] = f"/archive/{cid}.webp"
            c["image_kind"] = updated_ids[cid]
            changed += 1
    if changed:
        MISSING_CARDS_PATH.write_text(json.dumps(cards, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Updated {changed} entries in {MISSING_CARDS_PATH.name}")


def import_zips(paths: list[str], dry_run: bool = False) -> None:
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    zip_files: list[Path] = []
    for raw in paths:
        p = Path(raw)
        if p.is_dir():
            zip_files.extend(sorted(p.glob("*.zip")))
        elif p.is_file() and p.suffix.lower() == ".zip":
            zip_files.append(p)
    if not zip_files:
        print("No .zip files found in the provided paths.", file=sys.stderr)
        sys.exit(1)

    updated: dict[str, str] = {}
    scanned = kept = skipped = 0
    for zp in zip_files:
        print(f"Scanning {zp} ...")
        with zipfile.ZipFile(zp) as z:
            for info in z.infolist():
                if info.is_dir():
                    continue
                base_name = Path(info.filename).name
                ext = Path(base_name).suffix.lower()
                if ext not in IMAGE_EXTS and ext not in PDF_EXTS:
                    continue
                scanned += 1
                cid = extract_card_id_from_filename(base_name)
                if not cid:
                    skipped += 1
                    continue
                out_raw = RAW_DIR / base_name
                if not dry_run and not out_raw.is_file():
                    out_raw.write_bytes(z.read(info))
                src_for_conv = out_raw if out_raw.is_file() else None
                if dry_run:
                    tmp_bytes = z.read(info)
                    if ext in IMAGE_EXTS:
                        from PIL import Image
                        with Image.open(io.BytesIO(tmp_bytes)) as im:
                            na = im.size[0] * im.size[1]
                        oa = image_area(ARCHIVE_DIR / f"{cid}.webp")
                        if na > oa:
                            updated[cid] = "feishu_candidate"
                        else:
                            kept += 1
                    else:
                        updated[cid] = "feishu_pdf"
                    continue
                ok, _ = convert_to_webp_if_better(src_for_conv, cid, dry_run=False)
                if ok:
                    updated[cid] = "feishu_pdf" if ext in PDF_EXTS else "feishu_candidate"
                else:
                    kept += 1

    if not dry_run:
        update_missing_cards_json(updated)
    print(f"Done: scanned={scanned}, upgraded_or_added={len(updated)}, kept_existing={kept}, unmatched_name={skipped}")


import time


def api_request(url: str, token: str, method: str = "GET", payload: dict | None = None) -> dict:
    data = json.dumps(payload).encode("utf-8") if payload is not None else None
    last_exc = None
    for attempt in range(4):
        req = urllib.request.Request(
            url,
            data=data,
            method=method,
            headers={
                "Authorization": f"Bearer {token}",
                "Content-Type": "application/json; charset=utf-8",
            },
        )
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except Exception as exc:
            last_exc = exc
            time.sleep(0.8 * (attempt + 1))
    raise last_exc


def get_feishu_token() -> str:
    user_token = os.environ.get("FEISHU_USER_TOKEN", "").strip()
    if user_token:
        return user_token
    app_id = os.environ.get("FEISHU_APP_ID", "").strip()
    app_secret = os.environ.get("FEISHU_APP_SECRET", "").strip()
    if not (app_id and app_secret):
        raise SystemExit(
            "Missing credentials. Set FEISHU_USER_TOKEN or both FEISHU_APP_ID and FEISHU_APP_SECRET "
            "to use --sync-api, or use --import-zips with ZIPs exported from Feishu Desktop."
        )
    req = urllib.request.Request(
        "https://open.feishu.cn/open-apis/auth/v3/tenant_access_token/internal",
        data=json.dumps({"app_id": app_id, "app_secret": app_secret}).encode("utf-8"),
        method="POST",
        headers={"Content-Type": "application/json; charset=utf-8"},
    )
    with urllib.request.urlopen(req, timeout=30) as resp:
        body = json.loads(resp.read().decode("utf-8"))
    if body.get("code") != 0:
        raise SystemExit(f"Failed to obtain tenant_access_token: {body}")
    return body["tenant_access_token"]


def fetch_tmp_urls_batch(file_tokens: list[str], token: str) -> dict[str, str]:
    """Batch-fetch temporary download URLs (up to 5 tokens per request per Feishu limit)."""
    qs = "&".join(f"file_tokens={urllib.parse.quote(ft)}" for ft in file_tokens)
    body = api_request(
        f"https://open.feishu.cn/open-apis/drive/v1/medias/batch_get_tmp_download_url?{qs}",
        token,
    )
    out: dict[str, str] = {}
    for item in (body.get("data") or {}).get("tmp_download_urls") or []:
        ft = item.get("file_token")
        url = item.get("tmp_download_url")
        if ft and url:
            out[ft] = url
    return out


def download_from_url(url: str, dst: Path) -> None:
    if dst.is_file() and dst.stat().st_size > 0:
        return
    last_exc = None
    for attempt in range(3):
        try:
            with urllib.request.urlopen(urllib.request.Request(url), timeout=120) as resp:
                data = resp.read()
            if data:
                dst.write_bytes(data)
            return
        except Exception as exc:
            last_exc = exc
            time.sleep(0.5 * (attempt + 1))
    raise last_exc


def sync_api(workers: int = 6, dry_run: bool = False, series_only: bool = False) -> None:
    token = get_feishu_token()
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8")) if MANIFEST_PATH.is_file() else {}
    skip_tables = {"00 收集总览", "01 待你核验", "02 原始素材与识别线索", "03 逐卡区域与交叉核验", "04 卡牌工艺总览"} if series_only else {"00 收集总览"}

    # 1. List all tables
    tables: list[dict] = []
    page_token = ""
    while True:
        qs = f"?page_size=100" + (f"&page_token={urllib.parse.quote(page_token)}" if page_token else "")
        body = api_request(f"https://open.feishu.cn/open-apis/bitable/v1/apps/{APP_TOKEN}/tables{qs}", token)
        if body.get("code") != 0:
            raise SystemExit(f"List tables failed: {body}")
        data = body.get("data") or {}
        tables.extend(data.get("items") or [])
        if not data.get("has_more"):
            break
        page_token = data.get("page_token") or ""

    print(f"Found {len(tables)} tables in Feishu Base.")

    # 2. Gather attachment download tasks
    tasks: list[tuple[str, str, str, str]] = []  # (card_id, field_name, file_token, filename)
    for t in tables:
        tid, tname = t["table_id"], t["name"]
        if tname in skip_tables:
            continue
        page_token = ""
        while True:
            qs = f"?page_size=500" + (f"&page_token={urllib.parse.quote(page_token)}" if page_token else "")
            body = api_request(
                f"https://open.feishu.cn/open-apis/bitable/v1/apps/{APP_TOKEN}/tables/{tid}/records{qs}",
                token,
            )
            if body.get("code") != 0:
                print(f"WARN table {tname}: {body}", file=sys.stderr)
                break
            data = body.get("data") or {}
            for rec in data.get("items") or []:
                fields = rec.get("fields") or {}
                raw_id = fields.get("卡号") or fields.get("标准卡号") or fields.get("卡号或临时编号") or ""
                if isinstance(raw_id, list):
                    raw_id = "".join(x.get("text", "") if isinstance(x, dict) else str(x) for x in raw_id)
                for fname in sorted(ATTACHMENT_FIELDS, key=lambda n: -PRIORITY_WEIGHT.get(n, 0)):
                    atts = fields.get(fname)
                    if not isinstance(atts, list):
                        continue
                    for att in atts:
                        ft = att.get("file_token")
                        fn = att.get("name") or f"{ft}.bin"
                        if not ft or ft in manifest:
                            continue
                        cid = norm_card_id(str(raw_id)) if raw_id else extract_card_id_from_filename(fn)
                        tasks.append((cid, fname, ft, fn))
            if not data.get("has_more"):
                break
            page_token = data.get("page_token") or ""

    print(f"Queued {len(tasks)} new attachment files to download.")
    if dry_run or not tasks:
        return

    updated: dict[str, str] = {}
    batch_size = 5
    done = 0
    failed = 0
    # Process in waves of 50 (10 batched URL lookups -> concurrent CDN downloads)
    wave_size = 50
    for wstart in range(0, len(tasks), wave_size):
        wave = tasks[wstart : wstart + wave_size]
        url_map: dict[str, str] = {}
        for i in range(0, len(wave), batch_size):
            chunk = [t[2] for t in wave[i : i + batch_size]]
            try:
                url_map.update(fetch_tmp_urls_batch(chunk, token))
            except Exception as exc:
                print(f"WARN batch url lookup failed at {wstart+i}: {exc}", file=sys.stderr)
            time.sleep(0.15)
        with ThreadPoolExecutor(max_workers=workers) as pool:
            futs = {}
            for cid, fname, ft, fn in wave:
                url = url_map.get(ft)
                if not url:
                    failed += 1
                    done += 1
                    continue
                safe_name = f"{ft}_{Path(fn).name}"
                dst = RAW_DIR / safe_name
                futs[pool.submit(download_from_url, url, dst)] = (cid, fname, ft, fn, dst)
            for fut in as_completed(futs):
                cid, fname, ft, fn, dst = futs[fut]
                try:
                    fut.result()
                    manifest[ft] = {"card_id": cid, "field": fname, "name": fn, "file": dst.name}
                    if cid and dst.suffix.lower() in (IMAGE_EXTS | PDF_EXTS):
                        ok, _ = convert_to_webp_if_better(dst, cid, dry_run=False)
                        if ok:
                            updated[cid] = "feishu_pdf" if dst.suffix.lower() in PDF_EXTS else "feishu_candidate"
                except Exception as exc:
                    failed += 1
                    print(f"WARN failed {fn} ({ft}): {exc}", file=sys.stderr)
                done += 1
        MANIFEST_PATH.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"Progress: {done}/{len(tasks)} (ok={len(manifest)}, upgraded={len(updated)}, failed={failed})", flush=True)

    update_missing_cards_json(updated)
    print(f"Finished API sync: downloaded={len(manifest)}, upgraded_or_added={len(updated)}, failed={failed}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--import-zips", nargs="+", help="ZIP file(s) or directory exported from Feishu Desktop")
    parser.add_argument("--sync-api", action="store_true", help="Download all attachments via official Feishu OpenAPI")
    parser.add_argument("--workers", type=int, default=6, help="Concurrent downloads for --sync-api (default: 6)")
    parser.add_argument("--series-only", action="store_true", help="Only download attachments from the 65 card series tables")
    parser.add_argument("--dry-run", action="store_true", help="Inspect without writing archive WebP files")
    args = parser.parse_args()

    if args.import_zips:
        import_zips(args.import_zips, dry_run=args.dry_run)
    elif args.sync_api:
        sync_api(workers=args.workers, dry_run=args.dry_run, series_only=args.series_only)
    else:
        parser.print_help()


if __name__ == "__main__":
    main()
