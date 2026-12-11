local ok,e=pcall(function() return -"a" end); print(ok,e:match("attempt.*"))
