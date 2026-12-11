local r={}; for x in ("1,22,333"):gmatch("%d+") do r[#r+1]=x end; print(table.concat(r,"|"))
