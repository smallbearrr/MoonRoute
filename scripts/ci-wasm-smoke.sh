#!/usr/bin/env bash
# MoonRoute infrastructure, no OSRM source.
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
TEMP_DIR=$(mktemp -d)
trap 'rm -rf -- "$TEMP_DIR"' EXIT

cd "$ROOT"
bash scripts/build-wasm.sh

find_command() {
  local executable
  executable=$(find "$ROOT/_build/native/release/build" -type f -name "$1.exe" -print -quit)
  if [[ ! -x "$executable" ]]; then
    printf 'Missing native executable: %s.exe\n' "$1" >&2
    exit 1
  fi
  printf '%s\n' "$executable"
}

extract=$(find_command osrm-extract)
contract=$(find_command osrm-contract)
prefix="$TEMP_DIR/map"
"$extract" -p "$ROOT/profiles/car.lua" "$ROOT/src/osrm_extract/testdata/monaco.osm.pbf" -o "$prefix"
"$contract" "$prefix"

node scripts/wasm-smoke.mjs \
  "$ROOT/demo/moonroute.wasm" "$TEMP_DIR"
