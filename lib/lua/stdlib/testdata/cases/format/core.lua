print(string.format("%d|%i|%u|%x|%X|%o|%.0d|%.4x", -42, -42, -1, -1, -1, 8, 0, 15))
print(string.format("%s|%.2s|%e|%E|%f|%g|%G", "text", "abc", 1.25, 1.25, 1.25, 1.25, 1.25))
print(string.format("%#.0a|%.1a|%010a|%+8.1f", 1.5, 1.5, 1.0, 2.25))
for _, format in ipairs({ "%100d", "%.100s", "%#q", "%F", "%#d", "%+s", "%05s", "%#c" }) do
  local ok, message = pcall(string.format, format, 1)
  print(ok, message)
end
