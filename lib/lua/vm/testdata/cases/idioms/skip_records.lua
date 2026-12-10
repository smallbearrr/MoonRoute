local values={1,0,-1,3}; local sum=0; for _,v in ipairs(values) do if v<=0 then goto skip end; do local weight=v*2; sum=sum+weight end; ::skip:: end; print(sum)
