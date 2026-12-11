for n = 0, 20 do
  local values = {}
  for i = 1, n do values[i] = (i * 7 + 3) % 11 end
  table.sort(values)
  print(n, table.concat(values, ','))
  table.sort(values, function(a, b) return a > b end)
  print(n, table.concat(values, ','))
  for shift = 0, n do
    local permutation = {}
    for i = 1, n do permutation[i] = (i + shift) % n + 1 end
    table.sort(permutation)
    for i = 1, n do assert(permutation[i] == i) end
    table.sort(permutation, function(a, b) return a > b end)
    for i = 1, n do assert(permutation[i] == n - i + 1) end
  end
end
local values = {}
for i = 1, 12 do values[i] = {key = i % 3, id = i} end
table.sort(values, function(a, b) return a.key < b.key end)
local ids = {}
for i = 1, #values do ids[i] = values[i].id end
print(table.concat(ids, ','))
local ok, message = pcall(table.sort, {1,2,3,4,5,6,7}, function() return true end)
print(ok, message)
local storage = {5, 1, 4, 2, 3}
local proxy = setmetatable({}, {
  __len = function() return #storage end,
  __index = storage,
  __newindex = storage
})
table.sort(proxy)
print(table.concat(storage, ','))
