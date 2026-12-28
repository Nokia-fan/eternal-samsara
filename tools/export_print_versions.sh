#!/usr/bin/env bash
# Re-extract exact PDF pages by manifest key. Never replace a live cache here.
set -euo pipefail
if (( $# < 2 )); then
  echo 'Usage: PYTHON=/path/to/python tools/export_print_versions.sh NEW_DIRECTORY card_id ...' >&2
  exit 2
fi
out=$1
shift
mkdir -- "$out"
out=$(realpath "$out")
mkdir -- "$out"/{archive,thumbs}
cd "$(dirname "$0")"
for id in "$@"; do
  [[ "$id" =~ ^[A-Za-z0-9_-]+$ ]] || { echo "Invalid card ID" >&2; exit 2; }
  "${PYTHON:-python3}" - "$id" <<'PY' | ffmpeg -v error -nostdin -i pipe:0 -frames:v 1 -vf scale=-2:828:flags=lanczos -c:v libwebp -quality 90 -compression_level 6 "$out/archive/$id.webp"
import hashlib
import sys
from check_print_sources import PDF_ROOT, pymupdf, sources

card_id = sys.argv[1]
[(key, name, expected)] = [row for row in sources() if row[0] == card_id]
path = PDF_ROOT / name
raw = path.read_bytes()
if path.suffix.lower() != ".pdf" or hashlib.sha256(raw).hexdigest() != expected:
    sys.exit(f"Unverified source {key} {name}")
with pymupdf.open(stream=raw, filetype="pdf") as pdf:
    if len(pdf) != 1:
        sys.exit(f"Ambiguous source {key} {name}")
    page = pdf[0]
    scale = 1656.0 / page.rect.height
    sys.stdout.buffer.write(page.get_pixmap(matrix=pymupdf.Matrix(scale, scale), alpha=True).tobytes("png"))
PY
  ffmpeg -v error -nostdin -i "$out/archive/$id.webp" -frames:v 1 -vf scale=240:-2:flags=lanczos -c:v libwebp -quality 74 -compression_level 5 "$out/thumbs/$id.webp"
  echo "$id"
done
