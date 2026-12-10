// MoonRoute infrastructure, no OSRM source.

///|
test "double formatting matches the reference across binary64 values" {
  let failures = []
  for line in format_reference().split("\n") {
    if line.is_empty() {
      continue
    }
    let columns = line.split("\t").to_array()
    let bits = @string.parse_uint64(columns[0], radix=16)
    let spec = columns[1].to_owned()
    let alternate = spec[1] == '#'
    let start = if alternate { 3 } else { 2 }
    let precision = @string.parse_int(spec[start:spec.length() - 1])
    let conversion = spec[spec.length() - 1].to_int().unsafe_to_char()
    let expected = columns[2].to_owned()
    let actual = @vm.format_double(
      bits.reinterpret_as_double(),
      conversion,
      precision,
      alternate,
    )
    if actual != expected {
      failures.push("\{columns[0]} \{spec}: \{actual} != \{expected}")
    }
  }
  assert_eq(failures, [])
}
