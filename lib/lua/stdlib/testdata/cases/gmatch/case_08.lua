local r={}; for x in ("ab12cd34"):gmatch("(%a+)(%d+)") do r[#r+1]=x end; print(table.concat(r,"|"))
