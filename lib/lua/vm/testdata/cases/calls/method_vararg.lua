local t={x=7}; function t:m(...) return self.x,select('#',...),... end; print(t:m(3,nil))
