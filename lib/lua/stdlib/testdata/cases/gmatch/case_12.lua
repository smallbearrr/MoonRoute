local r={}; for x in ("a1b2"):gmatch("(%a)(%d)") do r[#r+1]=x end; print(table.concat(r,"|"))
