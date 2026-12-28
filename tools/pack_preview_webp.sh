#!/usr/bin/env bash
# Use the same bounded, atomic encoder for package contact sheets.
set -euo pipefail
exec bash "$(dirname -- "$0")/pack_illustrations.sh" --previews
