#!/bin/sh
# MoonRoute infrastructure, no OSRM source.
# Builds the browser module and copies it to demo/moonroute.wasm.
# The demo ignores this file. Set MOON to select an installed MoonBit toolchain.
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
build_dir=$(mktemp -d)
trap 'rm -rf -- "$build_dir"' EXIT
trap 'exit 1' HUP INT TERM

nice -n 19 "${MOON:-moon}" build --target wasm-gc --release -j 1 \
  --target-dir "$build_dir" src/wasm_api
cp "$build_dir/wasm-gc/release/build/src/wasm_api/wasm_api.wasm" demo/moonroute.wasm
