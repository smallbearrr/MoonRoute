print(xpcall(function(a) error(a,0) end, function(e) return e..'!' end,'x'))
