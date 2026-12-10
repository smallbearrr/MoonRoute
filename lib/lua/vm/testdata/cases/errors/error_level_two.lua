local function f() error('x',2) end
print(pcall(function() f() end))
