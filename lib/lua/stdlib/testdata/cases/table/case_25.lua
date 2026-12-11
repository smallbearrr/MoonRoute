local backing = { "a", "b" }
local proxy = setmetatable({}, {
  __index = backing,
  __newindex = backing,
  __len = function() return #backing end
})
table.insert(proxy, 2, "x")
print(table.concat(proxy, ",", 1, 3), table.unpack(proxy, 1, 3))
