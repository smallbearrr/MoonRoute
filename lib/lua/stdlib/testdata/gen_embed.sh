set -eu

root=lib/lua/stdlib
output="$root/corpus_embed_test.mbt"

emit_text() {
  printf '    (\n'
  sed 's/^/      #|/' "$1"
  if [ -s "$1" ] && [ "$(tail -c 1 "$1" | wc -l)" -eq 0 ]; then
    printf '\n'
  fi
  printf '      #|\n    ),\n'
}

{
  printf '// MoonRoute infrastructure, no OSRM source.\n\n///|\n'
  printf 'let corpus_cases : Array[(String, String, String, String?)] = [\n'
  for source in "$root"/testdata/cases/*/*.lua; do
    [ -f "$source" ] || continue
    name=${source#"$root/testdata/cases/"}
    name=${name%.lua}
    printf '  (\n    "%s",\n' "$name"
    emit_text "$source"
    emit_text "${source%.lua}.expected"
    if [ -f "${source%.lua}.error" ]; then
      printf '    Some(\n'
      emit_text "${source%.lua}.error"
      printf '    ),\n'
    else
      printf '    None,\n'
    fi
    printf '  ),\n'
  done
  printf ']\n\n///|\n'
  mapfile -t modules < <(find "$root/testdata/cases" -type f -path '*/mods/*' -name '*.lua' | LC_ALL=C sort)
  if [ "${#modules[@]}" -eq 0 ]; then
    printf 'let corpus_files : Array[(String, String)] = []\n'
  else
    printf 'let corpus_files : Array[(String, String)] = [\n'
    for source in "${modules[@]}"; do
      name=${source#"$root/testdata/cases/"}
      printf '  (\n    "%s",\n' "$name"
      emit_text "$source"
      printf '  ),\n'
    done
    printf ']\n'
  fi
} > "$output"
