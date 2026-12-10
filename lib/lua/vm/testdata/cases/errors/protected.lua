local ok, message = pcall(function() error("stop") end)
print(ok, message)
