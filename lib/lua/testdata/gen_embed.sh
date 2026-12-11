set -eu
root=lib/lua
output="$root/corpus_embed_test.mbt"
emit_text() {
  printf '    (\n'
  sed 's/^/      #|/' "$1"
  if [ -s "$1" ] && [ "$(tail -c 1 "$1" | wc -l)" -eq 0 ]; then
    printf '\n'
  fi
  if [ ! -s "$1" ] || [ "$(tail -c 1 "$1" | wc -l)" -eq 1 ]; then
    printf '      #|\n'
  fi
  printf '    ),\n'
}
{
  printf '// MoonRoute infrastructure, no OSRM source.\n\n///|\n'
  printf 'let corpus_cases : Array[(String, String, String)] = [\n'
  for source in "$root"/testdata/cases/*/*.lua; do
    [ -f "$source" ] || continue
    [ -f "${source%.lua}.expected" ] || continue
    name=${source#"$root/testdata/cases/"}
    printf '  (\n    "%s",\n' "$name"
    emit_text "$source"
    emit_text "${source%.lua}.expected"
    printf '  ),\n'
  done
  printf ']\n\n///|\n'
  printf 'let profile_files : Array[(String, String)] = [\n'
  while IFS= read -r source; do
    printf '  (\n    "%s",\n' "$source"
    emit_text "$source"
    printf '  ),\n'
  done < <(find profiles -type f -name '*.lua' | LC_ALL=C sort)
  printf ']\n'
} > "$output"
