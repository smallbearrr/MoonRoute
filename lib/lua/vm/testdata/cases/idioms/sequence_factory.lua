local function Sequence(items) local result={}; for _,item in ipairs(items) do result[#result+1]=item end; return result end; print(#Sequence{2,4,6})
