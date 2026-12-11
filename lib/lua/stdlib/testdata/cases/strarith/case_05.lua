local ok,e=pcall(function() return "a"+1 end); print(ok,e:match("attempt.*"))
