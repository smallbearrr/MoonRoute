#!/usr/bin/env bash

set -eu

if (( $# != 0 )); then
    printf '%s\n' 'This script takes no arguments.' >&2
    exit 2
fi

if [[ ${OSRM_BUILD_DIR:-} != /* ]]; then
    printf '%s\n' 'OSRM_BUILD_DIR must be set to an absolute path.' >&2
    exit 2
fi

mkdir -p -- "$OSRM_BUILD_DIR"

for library in libosrm.a libosrm_extract.a libosrm_contract.a libosrm_customize.a libosrm_partition.a; do
    archive="$OSRM_BUILD_DIR/$library"
    if [[ ! -e "$archive" && ! -L "$archive" ]]; then
        : >> "$archive"
    fi
done
