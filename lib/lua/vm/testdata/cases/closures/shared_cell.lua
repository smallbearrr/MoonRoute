local x=0; local a=function() x=x+3 end; local b=function() return x end; a(); a(); print(b())
