#!/usr/bin/env python3
"""Rebuild static lookup pages without running OCR or changing the published catalog."""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import re
import shutil

from build_lookup_seo import generate_seo_assets


def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def refresh(old, source, new):
    if new.exists():
        raise FileExistsError("Use a fresh output path")
    items = {}
    for line in (old / "site.sha256").read_text(encoding="utf-8").splitlines():
        sha, name = line.split("  ", 1)
        f = old / name
        if (not f.resolve().is_relative_to(old.resolve()) or f.is_symlink() or
                f.relative_to(old).as_posix() != name or name in items or
                not f.is_file() or digest(f) != sha):
            raise ValueError("The source site differs from its manifest")
        items[name] = sha
    new.mkdir(parents=True)
    keep = {"catalog.json", "catalog.json.gz", "cards.json", "scans.json",
            "app.css", "app.css.gz", "favicon.svg", "logo.svg"}
    if not keep.issubset(items):
        raise ValueError("The release is incomplete")
    for name in items:
        if name in keep or re.fullmatch(r"images/[A-Za-z0-9_-]+[.]webp", name):
            (new / name).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(old / name, new / name)
    catalog = json.loads((new / "catalog.json").read_bytes())
    token = items["catalog.json"][:10]
    if gzip.decompress((new / "catalog.json.gz").read_bytes()) != (new / "catalog.json").read_bytes():
        raise ValueError("Compressed catalog diverges")
    script = (source / "app.js").read_text(encoding="utf-8")
    if script.count('fetch("./catalog.json")') != 1:
        raise ValueError("Check catalog version token handling")
    (new / "app.js").write_text(script.replace('fetch("./catalog.json")', f'fetch("./catalog.json?v={token}")'), encoding="utf-8")
    shutil.copy2(source / "index.html", new / "index.html")
    info = json.loads((old / "build_manifest.json").read_bytes())
    info.update(generate_seo_assets(catalog, source, new, previous_dir=old))
    for path in ("app.js", "index.html"):
        (new / (path + ".gz")).write_bytes(gzip.compress((new / path).read_bytes(), compresslevel=9, mtime=0))
    (new / "build_manifest.json").write_text(json.dumps(info, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    manifest = {f.relative_to(new).as_posix(): digest(f) for f in sorted(new.rglob("*")) if f.is_file()}
    if not set(items).issubset(manifest):
        raise ValueError("A previously published path disappeared. Review before release.")
    assert all(manifest[n] == h for n, h in items.items() if n.startswith("images/") or n in keep)
    (new / "site.sha256").write_text("".join(f"{h}  {n}\n" for n, h in manifest.items()), encoding="utf-8")
    print("Public pages", info["sitemap_urls"], "detail pages", info["seo_card_pages"],
          "files (excluding manifest)", len(manifest), "catalog and images unchanged")


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[1] / "docs/cards/lookup"
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("output", type=Path)
    ap.add_argument("--source", type=Path, default=root)
    ap.add_argument("--old", type=Path, default=root / "dist")
    opt = ap.parse_args()
    refresh(opt.old, opt.source, opt.output)
