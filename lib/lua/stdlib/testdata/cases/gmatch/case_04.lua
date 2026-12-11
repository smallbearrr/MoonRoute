local r={}; for x in ("a;b;;c"):gmatch("([^;]*)") do r[#r+1]=x end; print(table.concat(r,"|"))
