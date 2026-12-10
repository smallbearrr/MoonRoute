local x = {value = 6}
function x:sum(n) return self.value + n end
print(x:sum(9))
