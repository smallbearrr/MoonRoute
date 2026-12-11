local r={}; for x in ("abc"):gmatch("%a",2) do r[#r+1]=x end; print(table.concat(r,"|"))
