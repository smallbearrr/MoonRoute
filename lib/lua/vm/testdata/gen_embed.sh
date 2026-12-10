#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

script_dir=$(cd "$(dirname "$0")" && pwd)
package_dir=$(cd "$script_dir/.." && pwd)
cases="$script_dir/cases"
temporary=$(mktemp "$package_dir/.corpus-XXXXXXXX")
trap 'rm "$temporary"' EXIT

emit_literal() {
  local file=$1
  while IFS= read -r line; do
    printf '        #|%s\n' "$line"
  done < "$file"
  printf '        #|%s\n' "$line"
}

emit_bytes() {
  local file=$1
  if [[ ! -f $file ]]; then
    printf '      "",\n      false,\n'
  elif iconv -f UTF-8 -t UTF-8 "$file" >/dev/null 2>&1 &&
       cmp -s "$file" <(tr -d '\000\015' < "$file"); then
    printf '      (\n'
    emit_literal "$file"
    printf '      ),\n      false,\n'
  else
    printf '      (\n'
    od -An -v -tx1 "$file" | awk '{$1=$1; gsub(/ /,""); print "        #|" $0}'
    printf '      ),\n      true,\n'
  fi
}

{
  cat <<'HEADER'
// MoonRoute infrastructure, no OSRM source.

///|
fn vm_corpus() -> Array[(String, String, String, Bool, String, Bool, String?)] {
  [
HEADER
  while IFS= read -r source; do
    name=${source#"$cases/"}
    chunk=${source##*/}
    stem=${source%.lua}
    if [[ ! -f $stem.expected && ! -f $stem.error ]]; then
      printf '%s has no reference result\n' "$source" >&2
      exit 1
    fi
    printf '    (\n      "%s",\n      "@%s",\n' "$name" "$chunk"
    emit_bytes "$source"
    emit_bytes "$stem.expected"
    if [[ -f $stem.error ]]; then
      printf '      Some(\n'
      emit_literal "$stem.error"
      printf '      ),\n'
    else
      printf '      None,\n'
    fi
    printf '    ),\n'
  done < <(find "$cases" -mindepth 2 -maxdepth 2 -type f -name '*.lua' -print | sort)
  printf '  ]\n}\n'
} > "$temporary"
chmod 644 "$temporary"
mv "$temporary" "$package_dir/corpus_embed_test.mbt"
trap - EXIT

{
  cat <<'HEADER'
// MoonRoute infrastructure, no OSRM source.

///|
fn format_reference() -> String {
HEADER
  emit_literal "$script_dir/format_values.expected"
  printf '}\n'
} > "$package_dir/format_embed_test.mbt"

mt fmt
