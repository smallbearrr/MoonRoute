#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

if [[ $# -ne 1 ]]; then
  printf 'usage: bash testdata/run_ref.sh <lua-interpreter>\n' >&2
  exit 2
fi

reference=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
script_dir=$(cd "$(dirname "$0")" && pwd)
temporary=$(mktemp -d "$script_dir/.reference-XXXXXXXX")
trap 'rm -r "$temporary"' EXIT
failed=0

while IFS= read -r source; do
  directory=${source%/*}
  name=${source##*/}
  stem=${source%.lua}
  status=0
  (cd "$directory" && "$reference" "$name") > "$temporary/stdout" 2> "$temporary/stderr" || status=$?

  if [[ -f $stem.error ]]; then
    # The interpreter prefixes the first diagnostic with its executable name.
    sed -n '1{s|^.*lua: ||;p;}' "$temporary/stderr" > "$temporary/first-line"
    if [[ $status -ne 1 ]] || ! cmp -s "$stem.error" "$temporary/first-line"; then
      printf '%s error differs from its saved reference\n' "$source" >&2
      failed=1
    fi
  elif [[ $status -ne 0 ]] || [[ ! -f $stem.expected ]]; then
    printf '%s lacks a successful reference result\n' "$source" >&2
    failed=1
  fi

  if [[ -f $stem.expected ]]; then
    if ! cmp -s "$stem.expected" "$temporary/stdout"; then
      printf '%s output differs from its saved reference\n' "$source" >&2
      failed=1
    fi
  elif [[ -s $temporary/stdout ]]; then
    printf '%s emitted unexpected output\n' "$source" >&2
    failed=1
  fi
done < <(find "$script_dir/cases" -mindepth 2 -maxdepth 2 -type f -name '*.lua' -print | sort)

if [[ -f $script_dir/format_values.lua ]]; then
  "$reference" "$script_dir/format_values.lua" > "$temporary/format"
  if ! cmp -s "$script_dir/format_values.expected" "$temporary/format"; then
    printf 'format_values.lua output differs from its saved reference\n' >&2
    failed=1
  fi
fi

exit "$failed"
