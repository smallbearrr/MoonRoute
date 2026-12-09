# Shared enumeration. The caller supplies visit_case(name, source, expected).
enumerate_cases() {
  local file group line
  for group in ok err; do
    while IFS= read -r -d '' file; do
      visit_case "$group/${file##*/}" "$file" "${file%.lua}.expected"
    done < <(find "$data_dir/cases/$group" -type f -name '*.lua' -print0 | sort -z)
  done

  while IFS= read -r -d '' file; do
    visit_case "$file" "$file" ""
  done < <(find profiles -type f -name '*.lua' -print0 | sort -z)

  while IFS= read -r -d '' file; do
    awk -v dir="$temp_dir" '
      active && /^[[:space:]]*"""[[:space:]]*$/ { close(out); active = 0; next }
      active { print > out; next }
      waiting && /^[[:space:]]*"""[[:space:]]*$/ {
        out = dir "/" waiting ".lua"
        printf "%s", "" > out
        print waiting
        active = 1
        waiting = 0
        next
      }
      /^[[:space:]]*(Given|When|Then|And|But) the profile file( "[^"]*" initialized with)?[[:space:]]*$/ {
        waiting = NR
        next
      }
      { waiting = 0 }
      END { if (active || waiting) exit 1 }
    ' "$file" > "$temp_dir/locations"
    while IFS= read -r line; do
      visit_case "$file:$line" "$temp_dir/$line.lua" ""
      rm "$temp_dir/$line.lua"
    done < "$temp_dir/locations"
  done < <(find features -type f -name '*.feature' -print0 | sort -z)
}
