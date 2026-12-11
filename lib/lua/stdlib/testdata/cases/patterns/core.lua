print(string.match("road42", "^(%a+)(%d+)$"))
print(string.match("ab abab", "(ab)%s+%1"))
print(string.match("(a(b)c)", "%b()"))
print(string.match(" one two", "%f[%a](%a+)"))
print(string.match("aaaab", "a-b"))
local first, last, left, right = string.find("key=27", "(%a+)=(%d+)")
print(first, last, left, right)
local replaced, count = string.gsub("a1 b2", "(%a)(%d)", "%2:%1:%0:%%")
print(replaced, count)
for capture in string.gmatch("a;b;;c", "([^;]*)") do
  print("[" .. capture .. "]")
end
for _, pattern in ipairs({"%", "[", "%f", "%1", ")"}) do
  local ok, message = pcall(string.match, "a", pattern)
  print(ok, message)
end
