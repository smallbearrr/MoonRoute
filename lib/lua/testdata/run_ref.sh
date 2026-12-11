set -euo pipefail
lua=$(realpath "$1")
root=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$root/lib/lua/testdata/cases/profile"
failed=0
for script in driver_*.lua; do
  if ! LUATEST_PROFILES="$root/profiles" "$lua" -l mock_host "$script" | cmp - "${script%.lua}.expected"; then
    printf 'difference: %s\n' "$script" >&2
    failed=1
  fi
done
exit "$failed"
