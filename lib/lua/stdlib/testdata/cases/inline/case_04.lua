local tokens={}; for word in ("a b c"):gmatch("%S+") do tokens[#tokens+1]=word end; print(table.concat(tokens,","))
