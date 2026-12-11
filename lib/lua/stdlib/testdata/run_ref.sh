set -eu

reference=$1
case "$reference" in
  /*) ;;
  *) reference="$PWD/$reference" ;;
esac
cases_dir=$(cd "$(dirname "$0")/cases" && pwd)
failed=0

for source in "$cases_dir"/*/*.lua; do
  [ -f "$source" ] || continue
  directory=${source%/*}
  filename=${source##*/}
  stem=${source%.lua}
  actual=$(mktemp "$directory/.reference.XXXXXX")
  errors=$(mktemp "$directory/.reference.XXXXXX")
  trap 'rm -f "$actual" "$errors"' EXIT
  status=0
  (cd "$directory" && env LUATEST_NAME=reader LUATEST_EMPTY= "$reference" "$filename") > "$actual" 2> "$errors" || status=$?
  if ! cmp -s "$stem.expected" "$actual"; then
    printf '%s stdout differs\n' "${source#"$cases_dir/"}"
    failed=1
  fi
  if [ -f "$stem.error" ]; then
    sed -n '1{s/^[^:]*: //;p;}' "$errors" > "$actual"
    if [ "$status" -eq 0 ] || ! cmp -s "$stem.error" "$actual"; then
      printf '%s error differs\n' "${source#"$cases_dir/"}"
      failed=1
    fi
  elif [ "$status" -ne 0 ]; then
    printf '%s failed with exit code %s\n' "${source#"$cases_dir/"}" "$status"
    failed=1
  fi
  rm -f "$actual" "$errors"
  trap - EXIT
done
exit "$failed"
