for n = 0, 20 do
  local t = {}
  for i = 1, n do t[i] = n - i + 1 end
  table.sort(t)
  print(n, table.concat(t, ","))
end
