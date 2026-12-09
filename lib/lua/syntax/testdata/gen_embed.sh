#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

data_dir=lib/lua/syntax/testdata
temp_dir=$(mktemp -d "$data_dir/.embed.XXXXXXXX")
trap 'rm -r "$temp_dir"' EXIT
source "$data_dir/corpus.sh"

emit_text() {
  awk '{ print "        #|" $0 }' "$1"
  if [[ ! -s $1 || $(tail -c 1 "$1" | od -An -tu1) =~ ^[[:space:]]*10[[:space:]]*$ ]]; then
    printf '        #|\n'
  fi
}

visit_case() {
  local name=$1 source_file=$2 expected=$3
  local encoding="false"
  printf '    (\n      "%s",\n      (\n' "$name"
  if ! iconv -f UTF-8 -t UTF-8 "$source_file" >/dev/null 2>&1; then
    encoding="true"
    printf '        #|'
    od -An -v -tx1 "$source_file" | tr -d ' \n'
    printf '\n'
  else
    emit_text "$source_file"
  fi
  printf '      ),\n      (\n'
  if [[ -n $expected ]]; then
    emit_text "$expected"
  else
    printf '        #|ok\n        #|\n'
  fi
  printf '      ),\n      %s,\n    ),\n' "$encoding"
}

{
  cat <<'HEADER'
// MoonRoute infrastructure, no OSRM source.

///|
fn syntax_corpus() -> Array[(String, String, String, Bool)] {
  [
HEADER
  enumerate_cases
  printf '  ]\n}\n'
} > "$temp_dir/corpus_embed_test.mbt"
mv "$temp_dir/corpus_embed_test.mbt" lib/lua/syntax/corpus_embed_test.mbt
