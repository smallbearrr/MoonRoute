local r={}; for x in ("abc"):gmatch("()") do r[#r+1]=x end; print(table.concat(r,"|"))
