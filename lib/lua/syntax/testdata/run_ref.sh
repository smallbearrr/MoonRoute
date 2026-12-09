#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

lua=$(realpath "${1:?Lua executable required}")
cd "$(dirname "${BASH_SOURCE[0]}")/../../../.."
data_dir=lib/lua/syntax/testdata
temp_dir=$(mktemp -d "$data_dir/.ref.XXXXXXXX")
trap 'rm -r "$temp_dir"' EXIT
source "$data_dir/corpus.sh"

printf 'ok\n' > "$temp_dir/ok"
failed=0
visit_case() {
  local name=$1 source_file=$2 expected=${3:-$temp_dir/ok}
  if ! "$lua" "$data_dir/ref_load.lua" "$source_file" > "$temp_dir/actual" ||
     ! cmp -s "$expected" "$temp_dir/actual"; then
    printf '%s\n' "$name" >&2
    diff -u "$expected" "$temp_dir/actual" >&2 || true
    failed=1
  fi
}

enumerate_cases
exit "$failed"
