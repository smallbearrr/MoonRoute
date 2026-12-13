#!/usr/bin/env bash
# MoonRoute infrastructure, no OSRM source.
set -euo pipefail

MAP=${MAP:?set MAP to an .osm.pbf file}
PROFILE=${PROFILE:?set PROFILE to a .lua profile}
ALGORITHM=${ALGORITHM:-ch}
WORK=${WORK:?set WORK to a working directory}
COUNT=${COUNT:-100}
SEED=${SEED:-1}
BBOX=${BBOX:?set BBOX to west,south,east,north}
MOONROUTE_BIN=${MOONROUTE_BIN:?set MOONROUTE_BIN to the MoonRoute command directory}
REFERENCE_CMD=${REFERENCE_CMD:-}
PORT=${PORT:-}
SCRIPT_DIR=$(cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(cd -- "$SCRIPT_DIR/../.." && pwd)
cd "$ROOT"
mkdir -p "$WORK/reference" "$WORK/moonroute"

if [[ -z "$PORT" ]]; then
  PORT=$(python3 - <<'PY'
import socket
s = socket.socket()
s.bind(("127.0.0.1", 0))
print(s.getsockname()[1])
s.close()
PY
)
fi
read -r -a REF <<< "$REFERENCE_CMD"
ref() { if ((${#REF[@]})); then "${REF[@]}" "$@"; else "$@"; fi; }
start_reference_router() {
  if ((${#REF[@]})); then
    exec "${REF[@]}" osrm-routed "$@"
  else
    exec osrm-routed "$@"
  fi
}
timed() {
  local label=$1
  shift
  local start=$SECONDS
  "$@"
  printf '%s took %ss\n' "$label" "$((SECONDS - start))"
}
reference_server=
cleanup() {
  if [[ -n "$reference_server" ]]; then kill "$reference_server" 2>/dev/null || true; wait "$reference_server" 2>/dev/null || true; fi
}
trap cleanup EXIT INT TERM

timed reference-extract ref osrm-extract -p "$PROFILE" "$MAP" -o "$WORK/reference/map"
if [[ "$ALGORITHM" == mld ]]; then
  timed reference-partition ref osrm-partition "$WORK/reference/map"
  timed reference-customize ref osrm-customize "$WORK/reference/map"
else
  timed reference-contract ref osrm-contract "$WORK/reference/map"
fi
timed moonroute-extract "$MOONROUTE_BIN/osrm-extract" -p "$PROFILE" "$MAP" -o "$WORK/moonroute/map"
if [[ "$ALGORITHM" == mld ]]; then
  timed moonroute-partition "$MOONROUTE_BIN/osrm-partition" "$WORK/moonroute/map"
  timed moonroute-customize "$MOONROUTE_BIN/osrm-customize" "$WORK/moonroute/map"
else
  timed moonroute-contract "$MOONROUTE_BIN/osrm-contract" "$WORK/moonroute/map"
fi
timed map-hash python3 - "$MAP" "$WORK/meta.json" "$ALGORITHM" <<'PY'
import hashlib, json, sys
path, metadata, algorithm = sys.argv[1:]
h = hashlib.sha256()
with open(path, "rb") as source:
    for block in iter(lambda: source.read(1024 * 1024), b""):
        h.update(block)
with open(metadata, "w", encoding="utf-8") as output:
    json.dump({"map": path, "sha256": h.hexdigest(), "algorithm": algorithm}, output, indent=2)
PY

server_start=$SECONDS
start_reference_router --algorithm "$ALGORITHM" --ip 127.0.0.1 --port "$PORT" "$WORK/reference/map" >"$WORK/reference/routed.log" 2>&1 &
reference_server=$!
ready=0
for _ in $(seq 1 100); do
  if python3 - "$PORT" <<'PY'
import socket, sys
s = socket.socket(); s.settimeout(.2)
try: s.connect(("127.0.0.1", int(sys.argv[1])))
except OSError: raise SystemExit(1)
finally: s.close()
PY
  then ready=1; break; fi
  sleep .1
done
if [[ "$ready" != 1 ]]; then cat "$WORK/reference/routed.log"; exit 1; fi
printf 'reference-server-start took %ss\n' "$((SECONDS - server_start))"

timed generate "$MOONROUTE_BIN/osrm-difftest" gen --bbox "$BBOX" --seed "$SEED" --count "$COUNT" --out "$WORK/queries.jsonl"
timed fetch-reference python3 "$SCRIPT_DIR/fetch_reference.py" "http://127.0.0.1:$PORT" "$WORK/queries.jsonl" "$WORK/reference.jsonl"
timed moonroute-run "$MOONROUTE_BIN/osrm-difftest" run --data "$WORK/moonroute/map" --algorithm "$ALGORITHM" --queries "$WORK/queries.jsonl" --out "$WORK/moonroute.jsonl"
timed compare "$MOONROUTE_BIN/osrm-difftest" compare --queries "$WORK/queries.jsonl" --reference "$WORK/reference.jsonl" --candidate "$WORK/moonroute.jsonl" --out-dir "$WORK/report"
