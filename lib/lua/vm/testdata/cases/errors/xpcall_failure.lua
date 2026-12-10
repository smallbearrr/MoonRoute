print(xpcall(function() error('x',0) end,function() error('y',0) end))
