#!/usr/bin/env bash
# Ported from osrm-backend v26.11.0 (BSD-2-Clause): cucumber.mjs, package.json
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
RUNNER_TEMP=${RUNNER_TEMP:?RUNNER_TEMP must be set}
OSRM_BUILD_DIR="$RUNNER_TEMP/cucumber/osrm-build"
CUCUMBER_ROOT="$RUNNER_TEMP/cucumber"
export OSRM_BUILD_DIR
export CUCUMBER_LOGS_PATH="$CUCUMBER_ROOT/logs"
export CUCUMBER_CACHE_PATH="$CUCUMBER_ROOT/cache"
export TMPDIR="$CUCUMBER_ROOT/tmp"
export OSRM_IP=127.0.0.1
export OSRM_PORT=55139
mkdir -p "$OSRM_BUILD_DIR" "$CUCUMBER_LOGS_PATH" "$CUCUMBER_CACHE_PATH" "$TMPDIR"

bash "$ROOT/scripts/osrm-build-dir.sh"

for command in osrm-extract osrm-contract osrm-partition osrm-customize osrm-routed osrm-datastore osrm-components; do
    executable=$(find "$ROOT/_build/native/release/build" -type f -name "$command.exe" -print -quit)
    if [[ ! -x "$executable" ]]; then
        printf 'Missing native command executable: %s.exe\n' "$command" >&2
        exit 1
    fi
    ln -sfn "$executable" "$OSRM_BUILD_DIR/$command"
done

FLATC=${FLATC:?FLATC must point to the FlatBuffers compiler}
npm ci --ignore-scripts
FLATC="$FLATC" bash "$ROOT/scripts/regenerate_fbresult_js.sh"

npx cucumber-js -p default -p ch -p directly 2>&1 | tee "$CUCUMBER_LOGS_PATH/ch.log"
npx cucumber-js -p default -p mld -p directly 2>&1 | tee "$CUCUMBER_LOGS_PATH/mld.log"
