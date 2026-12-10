// MoonRoute infrastructure, no OSRM source.

///|
fn vm_corpus() -> Array[(String, String, String, Bool, String, Bool, String?)] {
  [
    (
      "arith/basic.lua",
      "@basic.lua",
      (
        #|print(7 // 3, -7 % 3, 2 ^ 10, 9 / 2)
        #|
      ),
      false,
      (
        #|2	2	1024.0	4.5
        #|
      ),
      false,
      None,
    ),
    (
      "arith/bit_operators.lua",
      "@bit_operators.lua",
      (
        #|print(15 & 6, 8 | 3, 15 ~ 5, ~0, 8.0 & 3.0)
        #|
      ),
      false,
      (
        #|6	11	10	-1	0
        #|
      ),
      false,
      None,
    ),
    (
      "arith/exponent.lua",
      "@exponent.lua",
      (
        #|print(2^53, 2^53 == 2^53 + 1, 2^-3, 4 / 2)
        #|
      ),
      false,
      (
        #|9.007199254741e+15	true	0.125	2.0
        #|
      ),
      false,
      None,
    ),
    (
      "arith/float_floor.lua",
      "@float_floor.lua",
      (
        #|print(-7.0 // 3, 7 // -3.0, 7.0 // 3.0)
        #|
      ),
      false,
      (
        #|-3.0	-3.0	2.0
        #|
      ),
      false,
      None,
    ),
    (
      "arith/float_overflow.lua",
      "@float_overflow.lua",
      (
        #|print(1e100 * 1e300, -1e100 * 1e300, 5.0 % (1.0 / 0))
        #|
      ),
      false,
      (
        #|inf	-inf	5.0
        #|
      ),
      false,
      None,
    ),
    (
      "arith/float_remainder.lua",
      "@float_remainder.lua",
      (
        #|print(-7.5 % 3, 7.5 % -3, 7.5 % 3)
        #|
      ),
      false,
      (
        #|1.5	-1.5	1.5
        #|
      ),
      false,
      None,
    ),
    (
      "arith/floor_signs.lua",
      "@floor_signs.lua",
      (
        #|print(-7 // 3, 7 // -3, -7 // -3, 7 // 3)
        #|
      ),
      false,
      (
        #|-3	-3	2	2
        #|
      ),
      false,
      None,
    ),
    (
      "arith/fractional_order.lua",
      "@fractional_order.lua",
      (
        #|print(-2 < -1.5, -1.5 < -1, -1 <= -1.0, 1.5 < 1, 1 < 1.5)
        #|
      ),
      false,
      (
        #|true	true	true	false	true
        #|
      ),
      false,
      None,
    ),
    (
      "arith/infinity.lua",
      "@infinity.lua",
      (
        #|local x, y = 1.0/0, 0.0/0; print(x, -x, y ~= y, y < 0, y <= y)
        #|
      ),
      false,
      (
        #|inf	-inf	true	false	false
        #|
      ),
      false,
      None,
    ),
    (
      "arith/min_division.lua",
      "@min_division.lua",
      (
        #|local n = -9223372036854775807 - 1; print(n // -1, n % -1)
        #|
      ),
      false,
      (
        #|-9223372036854775808	0
        #|
      ),
      false,
      None,
    ),
    (
      "arith/mixed.lua",
      "@mixed.lua",
      (
        #|print(1 + 2.0, 2.0 - 1, 3 * 3.0, -4.0)
        #|
      ),
      false,
      (
        #|3.0	1.0	9.0	-4.0
        #|
      ),
      false,
      None,
    ),
    (
      "arith/mixed_boundaries.lua",
      "@mixed_boundaries.lua",
      (
        #|print(9223372036854775807 < 9223372036854775808.0, 9223372036854775807 == 9223372036854775808.0, -9223372036854775807-1 == -9223372036854775808.0)
        #|
      ),
      false,
      (
        #|true	false	true
        #|
      ),
      false,
      None,
    ),
    (
      "arith/mixed_comparison.lua",
      "@mixed_comparison.lua",
      (
        #|print(9007199254740993 < 9007199254740992.0, 9007199254740992.0 < 9007199254740993, 9007199254740993 == 9007199254740992.0)
        #|
      ),
      false,
      (
        #|false	true	false
        #|
      ),
      false,
      None,
    ),
    (
      "arith/mod_signs.lua",
      "@mod_signs.lua",
      (
        #|print(-7 % 3, 7 % -3, -7 % -3, 7 % 3)
        #|
      ),
      false,
      (
        #|2	-2	-1	1
        #|
      ),
      false,
      None,
    ),
    (
      "arith/shift_limits.lua",
      "@shift_limits.lua",
      (
        #|print(1 << 64, 1 >> 64, 8 << -2, 1 >> -63, -1 >> 1, 1 << 200)
        #|
      ),
      false,
      (
        #|0	0	2	-9223372036854775808	9223372036854775807	0
        #|
      ),
      false,
      None,
    ),
    (
      "arith/wrap.lua",
      "@wrap.lua",
      (
        #|print(9223372036854775807 + 1, -9223372036854775807 - 2, (1 << 62) * 4)
        #|
      ),
      false,
      (
        #|-9223372036854775808	9223372036854775807	0
        #|
      ),
      false,
      None,
    ),
    (
      "base/core.lua",
      "@core.lua",
      (
        #|print(type(nil), type(false), _VERSION, tonumber("ff", 16))
        #|
      ),
      false,
      (
        #|nil	boolean	Lua 5.4	255
        #|
      ),
      false,
      None,
    ),
    (
      "base/globals.lua",
      "@globals.lua",
      (
        #|print(_G == _G._G, _G.print == print, _VERSION)
        #|
      ),
      false,
      (
        #|true	true	Lua 5.4
        #|
      ),
      false,
      None,
    ),
    (
      "base/ipairs_hole.lua",
      "@ipairs_hole.lua",
      (
        #|local t={1,2,nil,4}; for k,v in ipairs(t) do print(k,v) end
        #|
      ),
      false,
      (
        #|1	1
        #|2	2
        #|
      ),
      false,
      None,
    ),
    (
      "base/ipairs_index.lua",
      "@ipairs_index.lua",
      (
        #|local t=setmetatable({}, {__index=function(_,k) if k<4 then return k*3 end end}); for k,v in ipairs(t) do print(k,v) end
        #|
      ),
      false,
      (
        #|1	3
        #|2	6
        #|3	9
        #|
      ),
      false,
      None,
    ),
    (
      "base/load_env.lua",
      "@load_env.lua",
      (
        #|local env={n=4}; local f=assert(load('n=n+1; return n', '@env.lua', 't', env)); print(f(),env.n,n)
        #|
      ),
      false,
      (
        #|5	5	nil
        #|
      ),
      false,
      None,
    ),
    (
      "base/load_location.lua",
      "@load_location.lua",
      (
        #|local f=assert(load("error('stop')",'@child.lua')); print(pcall(f))
        #|
      ),
      false,
      (
        #|false	child.lua:1: stop
        #|
      ),
      false,
      None,
    ),
    (
      "base/load_mode.lua",
      "@load_mode.lua",
      (
        #|print(load('return 5','test','b'))
        #|
      ),
      false,
      (
        #|nil	attempt to load a text chunk (mode is 'b')
        #|
      ),
      false,
      None,
    ),
    (
      "base/load_source.lua",
      "@load_source.lua",
      (
        #|local f=assert(load('return 4, 5')); print(f())
        #|
      ),
      false,
      (
        #|4	5
        #|
      ),
      false,
      None,
    ),
    (
      "base/load_syntax.lua",
      "@load_syntax.lua",
      (
        #|local f,err=load('x = = 1'); print(f,err)
        #|
      ),
      false,
      (
        #|nil	[string "x = = 1"]:1: unexpected symbol near '='
        #|
      ),
      false,
      None,
    ),
    (
      "base/load_varargs.lua",
      "@load_varargs.lua",
      (
        #|local f=assert(load('return ...')); print(f(4,5,nil))
        #|
      ),
      false,
      (
        #|4	5	nil
        #|
      ),
      false,
      None,
    ),
    (
      "base/metatable_set.lua",
      "@metatable_set.lua",
      (
        #|local t={}; local mt={}; print(setmetatable(t,mt)==t,getmetatable(t)==mt); setmetatable(t,nil); print(getmetatable(t))
        #|
      ),
      false,
      (
        #|true	true
        #|nil
        #|
      ),
      false,
      None,
    ),
    (
      "base/number_base.lua",
      "@number_base.lua",
      (
        #|print(tonumber('  +101 ',2), tonumber(' -F ',16), tonumber('z',35))
        #|
      ),
      false,
      (
        #|5	-15	nil
        #|
      ),
      false,
      None,
    ),
    (
      "base/pairs_identity.lua",
      "@pairs_identity.lua",
      (
        #|local iterator,context,key=pairs({9}); print(iterator==next,context[1],key)
        #|
      ),
      false,
      (
        #|true	9	nil
        #|
      ),
      false,
      None,
    ),
    (
      "base/raw_equal.lua",
      "@raw_equal.lua",
      (
        #|local t={}; print(rawequal(t,t),rawequal(t,{}),rawequal(3,3.0),rawequal(0/0,0/0))
        #|
      ),
      false,
      (
        #|true	false	true	false
        #|
      ),
      false,
      None,
    ),
    (
      "base/raw_len.lua",
      "@raw_len.lua",
      (
        #|local t=setmetatable({3,4},{__len=function() return 99 end}); print(rawlen(t),rawlen('é'),#t)
        #|
      ),
      false,
      (
        #|2	2	99
        #|
      ),
      false,
      None,
    ),
    (
      "base/select_positions.lua",
      "@select_positions.lua",
      (
        #|print(select('#', nil,nil)); print(select(-2,10,nil,30)); print(select(2,10,20)); print(select('#',select(50,1,2)))
        #|
      ),
      false,
      (
        #|2
        #|nil	30
        #|20
        #|0
        #|
      ),
      false,
      None,
    ),
    (
      "base/tostring_nil_bool.lua",
      "@tostring_nil_bool.lua",
      (
        #|print(tostring(false),tostring(true),tostring(nil),tostring(3.0))
        #|
      ),
      false,
      (
        #|false	true	nil	3.0
        #|
      ),
      false,
      None,
    ),
    (
      "base/type_names.lua",
      "@type_names.lua",
      (
        #|print(type(nil), type(false), type(2), type(2.0), type(''), type({}), type(print))
        #|
      ),
      false,
      (
        #|nil	boolean	number	number	string	table	function
        #|
      ),
      false,
      None,
    ),
    (
      "calls/chain.lua",
      "@chain.lua",
      (
        #|local function first(x) return function(y) return {sum=x+y} end end; print(first(3)(4).sum)
        #|
      ),
      false,
      (
        #|7
        #|
      ),
      false,
      None,
    ),
    (
      "calls/global_redefine.lua",
      "@global_redefine.lua",
      (
        #|function a() return b() end; function b() return 1 end; print(a()); function b() return 2 end; print(a())
        #|
      ),
      false,
      (
        #|1
        #|2
        #|
      ),
      false,
      None,
    ),
    (
      "calls/method.lua",
      "@method.lua",
      (
        #|local x = {value = 6}
        #|function x:sum(n) return self.value + n end
        #|print(x:sum(9))
        #|
      ),
      false,
      (
        #|15
        #|
      ),
      false,
      None,
    ),
    (
      "calls/method_receiver.lua",
      "@method_receiver.lua",
      (
        #|local n=0; local t={a=5}; function t:m(x) return self.a+x end; local function get() n=n+1;return t end; print(get():m(3),n)
        #|
      ),
      false,
      (
        #|8	1
        #|
      ),
      false,
      None,
    ),
    (
      "calls/method_vararg.lua",
      "@method_vararg.lua",
      (
        #|local t={x=7}; function t:m(...) return self.x,select('#',...),... end; print(t:m(3,nil))
        #|
      ),
      false,
      (
        #|7	2	3	nil
        #|
      ),
      false,
      None,
    ),
    (
      "calls/missing_args.lua",
      "@missing_args.lua",
      (
        #|local function f(a,b,c) return a,b,c end; print(f(7)); print(f(1,2,3,4))
        #|
      ),
      false,
      (
        #|7	nil	nil
        #|1	2	3
        #|
      ),
      false,
      None,
    ),
    (
      "calls/nested_pcall.lua",
      "@nested_pcall.lua",
      (
        #|print(pcall(pcall, function() error('inner',0) end))
        #|
      ),
      false,
      (
        #|true	false	inner
        #|
      ),
      false,
      None,
    ),
    (
      "calls/passed_function.lua",
      "@passed_function.lua",
      (
        #|local function call(f,x) return f(x) end; print(call(function(x) return x*2 end,6))
        #|
      ),
      false,
      (
        #|12
        #|
      ),
      false,
      None,
    ),
    (
      "calls/string_sugar.lua",
      "@string_sugar.lua",
      (
        #|local function f(s) return #s end; print(f"hello")
        #|
      ),
      false,
      (
        #|5
        #|
      ),
      false,
      None,
    ),
    (
      "calls/table_function.lua",
      "@table_function.lua",
      (
        #|local t={}; t[1]=function(x) return x+1 end; print(t[1](9))
        #|
      ),
      false,
      (
        #|10
        #|
      ),
      false,
      None,
    ),
    (
      "calls/table_sugar.lua",
      "@table_sugar.lua",
      (
        #|local function f(t) return t[1]+t[2] end; print(f{2,3})
        #|
      ),
      false,
      (
        #|5
        #|
      ),
      false,
      None,
    ),
    (
      "closures/arg_adjust.lua",
      "@arg_adjust.lua",
      (
        #|local function f() return 3,5 end; print(f(), f()); print(f(), (f()))
        #|
      ),
      false,
      (
        #|3	3	5
        #|3	3
        #|
      ),
      false,
      None,
    ),
    (
      "closures/assign_adjust.lua",
      "@assign_adjust.lua",
      (
        #|local function f() return 2,3 end; local a,b,c=f(),f(); print(a,b,c); a,b,c=f(); print(a,b,c)
        #|
      ),
      false,
      (
        #|2	2	3
        #|2	3	nil
        #|
      ),
      false,
      None,
    ),
    (
      "closures/capture.lua",
      "@capture.lua",
      (
        #|local function make()
        #|  local n = 0
        #|  return function() n = n + 1; return n end
        #|end
        #|local f = make()
        #|print(f(), f())
        #|
      ),
      false,
      (
        #|1	2
        #|
      ),
      false,
      None,
    ),
    (
      "closures/local_recursion.lua",
      "@local_recursion.lua",
      (
        #|local function f(n) if n==0 then return 1 end; return n*f(n-1) end; print(f(6))
        #|
      ),
      false,
      (
        #|720
        #|
      ),
      false,
      None,
    ),
    (
      "closures/loop_cells.lua",
      "@loop_cells.lua",
      (
        #|local f={}; for i=1,3 do local x=i*2; f[i]=function() return i,x end end; for i=1,3 do print(f[i]()) end
        #|
      ),
      false,
      (
        #|1	2
        #|2	4
        #|3	6
        #|
      ),
      false,
      None,
    ),
    (
      "closures/loop_parameters.lua",
      "@loop_parameters.lua",
      (
        #|local f={}; for k,v in ipairs({4,9}) do f[k]=function() return k,v end end; print(f[1]()); print(f[2]())
        #|
      ),
      false,
      (
        #|1	4
        #|2	9
        #|
      ),
      false,
      None,
    ),
    (
      "closures/mutual_recursion.lua",
      "@mutual_recursion.lua",
      (
        #|local a,b; a=function(n) if n==0 then return 'a' end return b(n-1) end; b=function(n) if n==0 then return 'b' end return a(n-1) end; print(a(5),b(5))
        #|
      ),
      false,
      (
        #|b	a
        #|
      ),
      false,
      None,
    ),
    (
      "closures/no_results.lua",
      "@no_results.lua",
      (
        #|local function f() end; print(select('#', f()), select('#', (f()))); local a,b=9,8; a,b=f(); print(a,b)
        #|
      ),
      false,
      (
        #|0	1
        #|nil	nil
        #|
      ),
      false,
      None,
    ),
    (
      "closures/return_parentheses.lua",
      "@return_parentheses.lua",
      (
        #|local function f() return 8,9 end; local function g() return (f()) end; print(select('#',g()),g())
        #|
      ),
      false,
      (
        #|1	8
        #|
      ),
      false,
      None,
    ),
    (
      "closures/separate_calls.lua",
      "@separate_calls.lua",
      (
        #|local function make(x) return function() x=x+1;return x end end; local a,b=make(5),make(9); print(a(),a(),b())
        #|
      ),
      false,
      (
        #|6	7	10
        #|
      ),
      false,
      None,
    ),
    (
      "closures/shared_cell.lua",
      "@shared_cell.lua",
      (
        #|local x=0; local a=function() x=x+3 end; local b=function() return x end; a(); a(); print(b())
        #|
      ),
      false,
      (
        #|6
        #|
      ),
      false,
      None,
    ),
    (
      "closures/tail_large.lua",
      "@tail_large.lua",
      (
        #|local function f(n, s) if n==0 then return s, n end; return f(n-1,s+1) end; print(f(100000,0))
        #|
      ),
      false,
      (
        #|100000	0
        #|
      ),
      false,
      None,
    ),
    (
      "closures/three_levels.lua",
      "@three_levels.lua",
      (
        #|local n=2; local function a() return function() return function() n=n+1;return n end end end; local f=a()(); print(f(),f())
        #|
      ),
      false,
      (
        #|3	4
        #|
      ),
      false,
      None,
    ),
    (
      "closures/vararg_count.lua",
      "@vararg_count.lua",
      (
        #|local function f(...) return select('#',...), ... end; print(f(3,nil,5,nil))
        #|
      ),
      false,
      (
        #|4	3	nil	5	nil
        #|
      ),
      false,
      None,
    ),
    (
      "closures/vararg_middle.lua",
      "@vararg_middle.lua",
      (
        #|local function f(...) return ..., 'end' end; print(f(1,2,3)); print(f())
        #|
      ),
      false,
      (
        #|1	end
        #|nil	end
        #|
      ),
      false,
      None,
    ),
    (
      "closures/vararg_table.lua",
      "@vararg_table.lua",
      (
        #|local function f(...) return {...} end; local t=f(3,4,5); print(#t,t[3])
        #|
      ),
      false,
      (
        #|3	5
        #|
      ),
      false,
      None,
    ),
    (
      "control/fractional_limit.lua",
      "@fractional_limit.lua",
      (
        #|for i=3,0.4,-1 do print(i) end
        #|
      ),
      false,
      (
        #|3
        #|2
        #|1
        #|
      ),
      false,
      None,
    ),
    (
      "control/generic_iter.lua",
      "@generic_iter.lua",
      (
        #|local function iter(state,k) k=k+1; if k<=state then return k,k*k end end; for a,b in iter,3,0 do print(a,b) end
        #|
      ),
      false,
      (
        #|1	1
        #|2	4
        #|3	9
        #|
      ),
      false,
      None,
    ),
    (
      "control/goto_backward.lua",
      "@goto_backward.lua",
      (
        #|local n=0; ::again:: n=n+1; if n<3 then goto again end; print(n)
        #|
      ),
      false,
      (
        #|3
        #|
      ),
      false,
      None,
    ),
    (
      "control/goto_continue.lua",
      "@goto_continue.lua",
      (
        #|local sum=0; for i=1,5 do if i%2==0 then goto continue end; sum=sum+i; ::continue:: end; print(sum)
        #|
      ),
      false,
      (
        #|9
        #|
      ),
      false,
      None,
    ),
    (
      "control/goto_forward.lua",
      "@goto_forward.lua",
      (
        #|goto done; print('ignored'); ::done:: print('here')
        #|
      ),
      false,
      (
        #|here
        #|
      ),
      false,
      None,
    ),
    (
      "control/goto_nested.lua",
      "@goto_nested.lua",
      (
        #|for i=1,3 do for j=1,3 do if j==2 then goto done end; print(i,j) end end; ::done:: print('done')
        #|
      ),
      false,
      (
        #|1	1
        #|done
        #|
      ),
      false,
      None,
    ),
    (
      "control/numeric_down.lua",
      "@numeric_down.lua",
      (
        #|for i=8,1,-3 do print(i) end
        #|
      ),
      false,
      (
        #|8
        #|5
        #|2
        #|
      ),
      false,
      None,
    ),
    (
      "control/numeric_float.lua",
      "@numeric_float.lua",
      (
        #|for i=0.5,1.5,0.5 do print(i) end
        #|
      ),
      false,
      (
        #|0.5
        #|1.0
        #|1.5
        #|
      ),
      false,
      None,
    ),
    (
      "control/numeric_limit_text.lua",
      "@numeric_limit_text.lua",
      (
        #|for i=1,'2' do print(i) end
        #|
      ),
      false,
      (
        #|1
        #|2
        #|
      ),
      false,
      None,
    ),
    (
      "control/numeric_max.lua",
      "@numeric_max.lua",
      (
        #|for i=9223372036854775806,9223372036854775807 do print(i) end
        #|
      ),
      false,
      (
        #|9223372036854775806
        #|9223372036854775807
        #|
      ),
      false,
      None,
    ),
    (
      "control/numeric_min.lua",
      "@numeric_min.lua",
      (
        #|for i=-9223372036854775807,-9223372036854775807-1,-1 do print(i) end
        #|
      ),
      false,
      (
        #|-9223372036854775807
        #|-9223372036854775808
        #|
      ),
      false,
      None,
    ),
    (
      "control/numeric_step_text.lua",
      "@numeric_step_text.lua",
      (
        #|for i='1',3,'2' do print(i) end
        #|
      ),
      false,
      (
        #|1.0
        #|3.0
        #|
      ),
      false,
      None,
    ),
    (
      "control/repeat_break.lua",
      "@repeat_break.lua",
      (
        #|repeat print('one'); break until false
        #|
      ),
      false,
      (
        #|one
        #|
      ),
      false,
      None,
    ),
    (
      "control/repeat_scope.lua",
      "@repeat_scope.lua",
      (
        #|local n=0; repeat local done = n>=2; n=n+1 until done; print(n)
        #|
      ),
      false,
      (
        #|3
        #|
      ),
      false,
      None,
    ),
    (
      "control/while.lua",
      "@while.lua",
      (
        #|local n, total = 0, 0
        #|while n < 4 do
        #|  n = n + 1
        #|  total = total + n
        #|end
        #|print(total)
        #|
      ),
      false,
      (
        #|10
        #|
      ),
      false,
      None,
    ),
    (
      "control/while_break.lua",
      "@while_break.lua",
      (
        #|local n=0; while true do n=n+1; if n==3 then break end end; print(n)
        #|
      ),
      false,
      (
        #|3
        #|
      ),
      false,
      None,
    ),
    (
      "errors/argument_direct.lua",
      "@argument_direct.lua",
      (
        #|local function a() type() end
        #|local function b() tostring() end
        #|local function c() tonumber() end
        #|local function d() ipairs() end
        #|local function e() setmetatable(1,{}) end
        #|local function f() select(0) end
        #|print(pcall(a)); print(pcall(b)); print(pcall(c)); print(pcall(d)); print(pcall(e)); print(pcall(f))
        #|
      ),
      false,
      (
        #|false	argument_direct.lua:1: bad argument #1 to 'type' (value expected)
        #|false	argument_direct.lua:2: bad argument #1 to 'tostring' (value expected)
        #|false	argument_direct.lua:3: bad argument #1 to 'tonumber' (value expected)
        #|false	argument_direct.lua:4: bad argument #1 to 'ipairs' (value expected)
        #|false	argument_direct.lua:5: bad argument #1 to 'setmetatable' (table expected, got number)
        #|false	argument_direct.lua:6: bad argument #1 to 'select' (index out of range)
        #|
      ),
      false,
      None,
    ),
    (
      "errors/argument_indirect.lua",
      "@argument_indirect.lua",
      (
        #|print(pcall(type)); print(pcall(tostring)); print(pcall(tonumber)); print(pcall(ipairs)); print(pcall(setmetatable,1,{})); print(pcall(select,0))
        #|
      ),
      false,
      (
        #|false	bad argument #1 to 'type' (value expected)
        #|false	bad argument #1 to 'tostring' (value expected)
        #|false	bad argument #1 to 'tonumber' (value expected)
        #|false	bad argument #1 to 'ipairs' (value expected)
        #|false	bad argument #1 to 'setmetatable' (table expected, got number)
        #|false	bad argument #1 to 'select' (index out of range)
        #|
      ),
      false,
      None,
    ),
    (
      "errors/assert_values.lua",
      "@assert_values.lua",
      (
        #|local t={}; local a,b=pcall(assert,false); local c,d=pcall(assert,false,'m'); local e,f=pcall(assert,nil,t); print(a,b,c,d,e,f==t)
        #|
      ),
      false,
      (
        #|false	assertion failed!	false	m	false	true
        #|
      ),
      false,
      None,
    ),
    (
      "errors/concat_boolean.lua",
      "@concat_boolean.lua",
      (
        #|local x=true; return 'a' .. x
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|concat_boolean.lua:1: attempt to concatenate a boolean value (local 'x')
          #|
        ),
      ),
    ),
    (
      "errors/error_level_two.lua",
      "@error_level_two.lua",
      (
        #|local function f() error('x',2) end
        #|print(pcall(function() f() end))
        #|
      ),
      false,
      (
        #|false	error_level_two.lua:2: x
        #|
      ),
      false,
      None,
    ),
    (
      "errors/error_level_zero.lua",
      "@error_level_zero.lua",
      (
        #|print(pcall(function() error('x',0) end))
        #|
      ),
      false,
      (
        #|false	x
        #|
      ),
      false,
      None,
    ),
    (
      "errors/error_objects.lua",
      "@error_objects.lua",
      (
        #|local t={}; local a,b=pcall(error,t); local c,d=pcall(error); print(a,b==t,c,d)
        #|
      ),
      false,
      (
        #|false	true	false	nil
        #|
      ),
      false,
      None,
    ),
    (
      "errors/field_index.lua",
      "@field_index.lua",
      (
        #|local a={}; return a.b.c
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|field_index.lua:1: attempt to index a nil value (field 'b')
          #|
        ),
      ),
    ),
    (
      "errors/fractional_bit.lua",
      "@fractional_bit.lua",
      (
        #|local x=1.5; return x & 1
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|fractional_bit.lua:1: number (local 'x') has no integer representation
          #|
        ),
      ),
    ),
    (
      "errors/global_call.lua",
      "@global_call.lua",
      (
        #|return undefinedfn()
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|global_call.lua:1: attempt to call a nil value (global 'undefinedfn')
          #|
        ),
      ),
    ),
    (
      "errors/invalid_initial.lua",
      "@invalid_initial.lua",
      (
        #|for i='x',4 do end
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|invalid_initial.lua:1: bad 'for' initial value (number expected, got string)
          #|
        ),
      ),
    ),
    (
      "errors/invalid_limit.lua",
      "@invalid_limit.lua",
      (
        #|for i=1,'x' do end
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|invalid_limit.lua:1: bad 'for' limit (number expected, got string)
          #|
        ),
      ),
    ),
    (
      "errors/invalid_next.lua",
      "@invalid_next.lua",
      (
        #|print(pcall(next, {}, 'missing'))
        #|
      ),
      false,
      (
        #|false	invalid key to 'next'
        #|
      ),
      false,
      None,
    ),
    (
      "errors/invalid_step.lua",
      "@invalid_step.lua",
      (
        #|for i=1,4,'x' do end
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|invalid_step.lua:1: bad 'for' step (number expected, got string)
          #|
        ),
      ),
    ),
    (
      "errors/length_number.lua",
      "@length_number.lua",
      (
        #|return #5
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|length_number.lua:1: attempt to get length of a number value
          #|
        ),
      ),
    ),
    (
      "errors/local_index.lua",
      "@local_index.lua",
      (
        #|local t=nil; return t.x
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|local_index.lua:1: attempt to index a nil value (local 't')
          #|
        ),
      ),
    ),
    (
      "errors/method_call.lua",
      "@method_call.lua",
      (
        #|local s='x'; return s:nomethod()
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|method_call.lua:1: attempt to call a nil value (method 'nomethod')
          #|
        ),
      ),
    ),
    (
      "errors/nan_table_key.lua",
      "@nan_table_key.lua",
      (
        #|local t={}; t[0/0]=1
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|nan_table_key.lua:1: table index is NaN
          #|
        ),
      ),
    ),
    (
      "errors/nil_table_key.lua",
      "@nil_table_key.lua",
      (
        #|local t={}; t[nil]=1
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|nil_table_key.lua:1: table index is nil
          #|
        ),
      ),
    ),
    (
      "errors/order_mismatch.lua",
      "@order_mismatch.lua",
      (
        #|return 1 < '2'
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|order_mismatch.lua:1: attempt to compare number with string
          #|
        ),
      ),
    ),
    (
      "errors/order_table.lua",
      "@order_table.lua",
      (
        #|return {} < {}
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|order_table.lua:1: attempt to compare two table values
          #|
        ),
      ),
    ),
    (
      "errors/protected.lua",
      "@protected.lua",
      (
        #|local ok, message = pcall(function() error("stop") end)
        #|print(ok, message)
        #|
      ),
      false,
      (
        #|false	protected.lua:1: stop
        #|
      ),
      false,
      None,
    ),
    (
      "errors/recursion.lua",
      "@recursion.lua",
      (
        #|local function f() return 1+f() end
        #|print(pcall(f))
        #|
      ),
      false,
      (
        #|false	recursion.lua:1: stack overflow
        #|
      ),
      false,
      None,
    ),
    (
      "errors/string_bit.lua",
      "@string_bit.lua",
      (
        #|return '3' & 1
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|string_bit.lua:1: attempt to perform bitwise operation on a string value (constant '3')
          #|
        ),
      ),
    ),
    (
      "errors/upvalue_index.lua",
      "@upvalue_index.lua",
      (
        #|local t=nil; local function f() return t.x end; return f()
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|upvalue_index.lua:1: attempt to index a nil value (upvalue 't')
          #|
        ),
      ),
    ),
    (
      "errors/xpcall_failure.lua",
      "@xpcall_failure.lua",
      (
        #|print(xpcall(function() error('x',0) end,function() error('y',0) end))
        #|
      ),
      false,
      (
        #|false	error in error handling
        #|
      ),
      false,
      None,
    ),
    (
      "errors/xpcall_handler.lua",
      "@xpcall_handler.lua",
      (
        #|print(xpcall(function(a) error(a,0) end, function(e) return e..'!' end,'x'))
        #|
      ),
      false,
      (
        #|false	x!
        #|
      ),
      false,
      None,
    ),
    (
      "errors/zero_division.lua",
      "@zero_division.lua",
      (
        #|local z=0; return 1 // z
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|zero_division.lua:1: attempt to divide by zero
          #|
        ),
      ),
    ),
    (
      "errors/zero_for_step.lua",
      "@zero_for_step.lua",
      (
        #|for i=1,4,0 do print(i) end
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|zero_for_step.lua:1: 'for' step is zero
          #|
        ),
      ),
    ),
    (
      "errors/zero_remainder.lua",
      "@zero_remainder.lua",
      (
        #|local z=0; return 1 % z
        #|
      ),
      false,
      "",
      false,
      Some(
        (
          #|zero_remainder.lua:1: attempt to perform 'n%0'
          #|
        ),
      ),
    ),
    (
      "idioms/conditional.lua",
      "@conditional.lua",
      (
        #|local function label(x) return x and 'yes' or 'no' end; print(label(false),label(0),label(nil))
        #|
      ),
      false,
      (
        #|no	yes	no
        #|
      ),
      false,
      None,
    ),
    (
      "idioms/fallback.lua",
      "@fallback.lua",
      (
        #|local tags={surface='gravel'}; local speeds={gravel=20}; print(speeds[tags.surface] or 5,speeds[tags.other] or 5)
        #|
      ),
      false,
      (
        #|20	5
        #|
      ),
      false,
      None,
    ),
    (
      "idioms/global_factory.lua",
      "@global_factory.lua",
      (
        #|local function make() result={value=42} end; make(); print(_G.result.value)
        #|
      ),
      false,
      (
        #|42
        #|
      ),
      false,
      None,
    ),
    (
      "idioms/loaded_module.lua",
      "@loaded_module.lua",
      (
        #|local f=assert(load('local M={}; function M.f() return 6 end; return M')); print(f().f())
        #|
      ),
      false,
      (
        #|6
        #|
      ),
      false,
      None,
    ),
    (
      "idioms/module.lua",
      "@module.lua",
      (
        #|local M = {}
        #|function M.value() return 42 end
        #|print(M.value())
        #|
      ),
      false,
      (
        #|42
        #|
      ),
      false,
      None,
    ),
    (
      "idioms/nested_config.lua",
      "@nested_config.lua",
      (
        #|local config={access={yes=true,no=false}}; local a=config.access; print(a.yes,a.no,a.unknown)
        #|
      ),
      false,
      (
        #|true	false	nil
        #|
      ),
      false,
      None,
    ),
    (
      "idioms/object_method.lua",
      "@object_method.lua",
      (
        #|local p={x=3}; function p:add(y) self.x=self.x+y end; p:add(2); print(p.x)
        #|
      ),
      false,
      (
        #|5
        #|
      ),
      false,
      None,
    ),
    (
      "idioms/properties.lua",
      "@properties.lua",
      (
        #|local profile={properties={}}; profile.properties.weight_name='duration'; profile.properties.max_speed=90; print(profile.properties.weight_name,profile.properties.max_speed)
        #|
      ),
      false,
      (
        #|duration	90
        #|
      ),
      false,
      None,
    ),
    (
      "idioms/qualified_def.lua",
      "@qualified_def.lua",
      (
        #|local m={nested={}}; function m.nested.scale(x) return x*2 end; print(m.nested.scale(8))
        #|
      ),
      false,
      (
        #|16
        #|
      ),
      false,
      None,
    ),
    (
      "idioms/sequence_factory.lua",
      "@sequence_factory.lua",
      (
        #|local function Sequence(items) local result={}; for _,item in ipairs(items) do result[#result+1]=item end; return result end; print(#Sequence{2,4,6})
        #|
      ),
      false,
      (
        #|3
        #|
      ),
      false,
      None,
    ),
    (
      "idioms/set_factory.lua",
      "@set_factory.lua",
      (
        #|local function Set(list) local set={}; for _,v in ipairs(list) do set[v]=true end; return set end; local s=Set{'a','b'}; print(s.a,s.b,s.c)
        #|
      ),
      false,
      (
        #|true	true	nil
        #|
      ),
      false,
      None,
    ),
    (
      "idioms/skip_records.lua",
      "@skip_records.lua",
      (
        #|local values={1,0,-1,3}; local sum=0; for _,v in ipairs(values) do if v<=0 then goto skip end; do local weight=v*2; sum=sum+weight end; ::skip:: end; print(sum)
        #|
      ),
      false,
      (
        #|8
        #|
      ),
      false,
      None,
    ),
    (
      "idioms/tag_updates.lua",
      "@tag_updates.lua",
      (
        #|local way={tags={highway='primary'}}; local result={}; if way.tags.highway=='primary' then result.forward_speed=70; result.backward_speed=result.forward_speed end; print(result.forward_speed,result.backward_speed)
        #|
      ),
      false,
      (
        #|70	70
        #|
      ),
      false,
      None,
    ),
    (
      "meta/add_left.lua",
      "@add_left.lua",
      (
        #|local a=setmetatable({value=1},{__add=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a + b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/add_right.lua",
      "@add_right.lua",
      (
        #|local a={value=1}; local b=setmetatable({value=2},{__add=function(x,y) print(x.value,y.value); return true end}); print(a + b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/arithmetic.lua",
      "@arithmetic.lua",
      (
        #|local x = setmetatable({}, {__add = function(a, b) return 19 end, __len = function() return 4 end})
        #|print(x + 2, #x)
        #|
      ),
      false,
      (
        #|19	4
        #|
      ),
      false,
      None,
    ),
    (
      "meta/band_left.lua",
      "@band_left.lua",
      (
        #|local a=setmetatable({value=1},{__band=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a & b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/band_right.lua",
      "@band_right.lua",
      (
        #|local a={value=1}; local b=setmetatable({value=2},{__band=function(x,y) print(x.value,y.value); return true end}); print(a & b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/bor_left.lua",
      "@bor_left.lua",
      (
        #|local a=setmetatable({value=1},{__bor=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a | b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/bor_right.lua",
      "@bor_right.lua",
      (
        #|local a={value=1}; local b=setmetatable({value=2},{__bor=function(x,y) print(x.value,y.value); return true end}); print(a | b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/bxor_left.lua",
      "@bxor_left.lua",
      (
        #|local a=setmetatable({value=1},{__bxor=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a ~ b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/bxor_right.lua",
      "@bxor_right.lua",
      (
        #|local a={value=1}; local b=setmetatable({value=2},{__bxor=function(x,y) print(x.value,y.value); return true end}); print(a ~ b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/call_chain.lua",
      "@call_chain.lua",
      (
        #|local outer={x=7}; local inner=setmetatable({x=4},{__call=function(a,b,c) return a.x,b.x,c end}); setmetatable(outer,{__call=inner}); print(outer(3))
        #|
      ),
      false,
      (
        #|4	7	3
        #|
      ),
      false,
      None,
    ),
    (
      "meta/call_first.lua",
      "@call_first.lua",
      (
        #|local t=setmetatable({x=3}, {__call=function(self,x,y) return self.x + x, y end}); print(t(5,9))
        #|
      ),
      false,
      (
        #|8	9
        #|
      ),
      false,
      None,
    ),
    (
      "meta/concat_left.lua",
      "@concat_left.lua",
      (
        #|local a=setmetatable({value=1},{__concat=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a .. b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/concat_right.lua",
      "@concat_right.lua",
      (
        #|local a={value=1}; local b=setmetatable({value=2},{__concat=function(x,y) print(x.value,y.value); return true end}); print(a .. b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/div_left.lua",
      "@div_left.lua",
      (
        #|local a=setmetatable({value=1},{__div=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a / b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/div_right.lua",
      "@div_right.lua",
      (
        #|local a={value=1}; local b=setmetatable({value=2},{__div=function(x,y) print(x.value,y.value); return true end}); print(a / b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/eq_left.lua",
      "@eq_left.lua",
      (
        #|local a=setmetatable({}, {__eq=function(x,y) return true end}); print(a=={}, a==a, a==1, rawequal(a,{}))
        #|
      ),
      false,
      (
        #|true	true	false	false
        #|
      ),
      false,
      None,
    ),
    (
      "meta/eq_right.lua",
      "@eq_right.lua",
      (
        #|local a=setmetatable({}, {__eq=function(x,y) return x.tag==7 end}); print(({tag=7})==a, ({tag=3})==a)
        #|
      ),
      false,
      (
        #|true	false
        #|
      ),
      false,
      None,
    ),
    (
      "meta/idiv_left.lua",
      "@idiv_left.lua",
      (
        #|local a=setmetatable({value=1},{__idiv=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a // b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/idiv_right.lua",
      "@idiv_right.lua",
      (
        #|local a={value=1}; local b=setmetatable({value=2},{__idiv=function(x,y) print(x.value,y.value); return true end}); print(a // b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/index_chain.lua",
      "@index_chain.lua",
      (
        #|local a={x=8}; local b=setmetatable({}, {__index=a}); local c=setmetatable({}, {__index=b}); local d=setmetatable({}, {__index=c}); print(d.x,d.y)
        #|
      ),
      false,
      (
        #|8	nil
        #|
      ),
      false,
      None,
    ),
    (
      "meta/index_function.lua",
      "@index_function.lua",
      (
        #|local t=setmetatable({present=8},{__index=function(self,k) return k..self.present end}); print(t.present, t.absent)
        #|
      ),
      false,
      (
        #|8	absent8
        #|
      ),
      false,
      None,
    ),
    (
      "meta/inert_fields.lua",
      "@inert_fields.lua",
      (
        #|local t=setmetatable({3},{__mode='kv',__gc=function() error('unused') end}); print(getmetatable(t).__mode,t[1])
        #|
      ),
      false,
      (
        #|kv	3
        #|
      ),
      false,
      None,
    ),
    (
      "meta/le_left.lua",
      "@le_left.lua",
      (
        #|local a=setmetatable({value=1},{__le=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a <= b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/le_right.lua",
      "@le_right.lua",
      (
        #|local a={value=1}; local b=setmetatable({value=2},{__le=function(x,y) print(x.value,y.value); return true end}); print(a <= b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/len_arity.lua",
      "@len_arity.lua",
      (
        #|local t=setmetatable({11,22},{__len=function(...) return select('#',...) end}); print(#t,rawlen(t))
        #|
      ),
      false,
      (
        #|2	2
        #|
      ),
      false,
      None,
    ),
    (
      "meta/len_result.lua",
      "@len_result.lua",
      (
        #|local t=setmetatable({}, {__len=function(self) return 'size' end}); print(#t)
        #|
      ),
      false,
      (
        #|size
        #|
      ),
      false,
      None,
    ),
    (
      "meta/lt_left.lua",
      "@lt_left.lua",
      (
        #|local a=setmetatable({value=1},{__lt=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a < b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/lt_right.lua",
      "@lt_right.lua",
      (
        #|local a={value=1}; local b=setmetatable({value=2},{__lt=function(x,y) print(x.value,y.value); return true end}); print(a < b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/metamethod_error.lua",
      "@metamethod_error.lua",
      (
        #|local t=setmetatable({}, {__index=function() error('getter failed') end}); print(pcall(function() return t.x end))
        #|
      ),
      false,
      (
        #|false	metamethod_error.lua:1: getter failed
        #|
      ),
      false,
      None,
    ),
    (
      "meta/mod_left.lua",
      "@mod_left.lua",
      (
        #|local a=setmetatable({value=1},{__mod=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a % b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/mod_right.lua",
      "@mod_right.lua",
      (
        #|local a={value=1}; local b=setmetatable({value=2},{__mod=function(x,y) print(x.value,y.value); return true end}); print(a % b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/mul_left.lua",
      "@mul_left.lua",
      (
        #|local a=setmetatable({value=1},{__mul=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a * b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/mul_right.lua",
      "@mul_right.lua",
      (
        #|local a={value=1}; local b=setmetatable({value=2},{__mul=function(x,y) print(x.value,y.value); return true end}); print(a * b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/newindex_chain.lua",
      "@newindex_chain.lua",
      (
        #|local a={}; local b=setmetatable({}, {__newindex=a}); local c=setmetatable({}, {__newindex=b}); c.x=19; print(a.x,c.x)
        #|
      ),
      false,
      (
        #|19	nil
        #|
      ),
      false,
      None,
    ),
    (
      "meta/newindex_function.lua",
      "@newindex_function.lua",
      (
        #|local t=setmetatable({x=1},{__newindex=function(self,k,v) rawset(self,k,v*2) end}); t.x=3; t.y=5; print(t.x,t.y)
        #|
      ),
      false,
      (
        #|3	10
        #|
      ),
      false,
      None,
    ),
    (
      "meta/newindex_table.lua",
      "@newindex_table.lua",
      (
        #|local store={}; local t=setmetatable({}, {__newindex=store}); t.x=4; print(store.x, t.x)
        #|
      ),
      false,
      (
        #|4	nil
        #|
      ),
      false,
      None,
    ),
    (
      "meta/pairs_adjust.lua",
      "@pairs_adjust.lua",
      (
        #|local t=setmetatable({}, {__pairs=function() return next,{5},nil,99 end}); local i,s,k,x=pairs(t); print(type(i),s[1],k,x)
        #|
      ),
      false,
      (
        #|function	5	nil	nil
        #|
      ),
      false,
      None,
    ),
    (
      "meta/pairs_value.lua",
      "@pairs_value.lua",
      (
        #|local t=setmetatable({}, {__pairs=function() return next,{8,9},nil end}); for k,v in pairs(t) do print(k,v) end
        #|
      ),
      false,
      (
        #|1	8
        #|2	9
        #|
      ),
      false,
      None,
    ),
    (
      "meta/pow_left.lua",
      "@pow_left.lua",
      (
        #|local a=setmetatable({value=1},{__pow=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a ^ b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/pow_right.lua",
      "@pow_right.lua",
      (
        #|local a={value=1}; local b=setmetatable({value=2},{__pow=function(x,y) print(x.value,y.value); return true end}); print(a ^ b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/protected.lua",
      "@protected.lua",
      (
        #|local t=setmetatable({}, {__metatable=false}); print(getmetatable(t)); print(pcall(setmetatable,t,nil))
        #|
      ),
      false,
      (
        #|false
        #|false	cannot change a protected metatable
        #|
      ),
      false,
      None,
    ),
    (
      "meta/protection_string.lua",
      "@protection_string.lua",
      (
        #|local t=setmetatable({}, {__metatable='sealed'}); print(getmetatable(t)); print(pcall(setmetatable,t,{}))
        #|
      ),
      false,
      (
        #|sealed
        #|false	cannot change a protected metatable
        #|
      ),
      false,
      None,
    ),
    (
      "meta/raw_paths.lua",
      "@raw_paths.lua",
      (
        #|local t=setmetatable({}, {__index=function() return 1 end,__newindex=function() error('setter') end}); print(t.x, rawget(t,'x')); rawset(t,'x',2); print(t.x)
        #|
      ),
      false,
      (
        #|1	nil
        #|2
        #|
      ),
      false,
      None,
    ),
    (
      "meta/reverse_order.lua",
      "@reverse_order.lua",
      (
        #|local a=setmetatable({v=1},{__lt=function(x,y) print(x.v,y.v); return false end,__le=function(x,y) print(x.v,y.v); return true end}); local b={v=2}; print(a>b,a>=b)
        #|
      ),
      false,
      (
        #|2	1
        #|2	1
        #|false	true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/shl_left.lua",
      "@shl_left.lua",
      (
        #|local a=setmetatable({value=1},{__shl=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a << b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/shl_right.lua",
      "@shl_right.lua",
      (
        #|local a={value=1}; local b=setmetatable({value=2},{__shl=function(x,y) print(x.value,y.value); return true end}); print(a << b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/shr_left.lua",
      "@shr_left.lua",
      (
        #|local a=setmetatable({value=1},{__shr=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a >> b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/shr_right.lua",
      "@shr_right.lua",
      (
        #|local a={value=1}; local b=setmetatable({value=2},{__shr=function(x,y) print(x.value,y.value); return true end}); print(a >> b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/sub_left.lua",
      "@sub_left.lua",
      (
        #|local a=setmetatable({value=1},{__sub=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a - b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/sub_right.lua",
      "@sub_right.lua",
      (
        #|local a={value=1}; local b=setmetatable({value=2},{__sub=function(x,y) print(x.value,y.value); return true end}); print(a - b)
        #|
      ),
      false,
      (
        #|1	2
        #|true
        #|
      ),
      false,
      None,
    ),
    (
      "meta/tostring_number.lua",
      "@tostring_number.lua",
      (
        #|local t=setmetatable({}, {__tostring=function() return 2.0 end}); print(t,tostring(t))
        #|
      ),
      false,
      (
        #|2.0	2.0
        #|
      ),
      false,
      None,
    ),
    (
      "meta/tostring_value.lua",
      "@tostring_value.lua",
      (
        #|local t=setmetatable({n=4}, {__tostring=function(self) return 'value='..self.n end}); print(t,tostring(t))
        #|
      ),
      false,
      (
        #|value=4	value=4
        #|
      ),
      false,
      None,
    ),
    (
      "meta/unm_arity.lua",
      "@unm_arity.lua",
      (
        #|local t=setmetatable({}, {__unm=function(...) return select('#',...) end,__bnot=function(...) return select('#',...) end}); print(-t, ~t)
        #|
      ),
      false,
      (
        #|2	2
        #|
      ),
      false,
      None,
    ),
    (
      "meta/unm_value.lua",
      "@unm_value.lua",
      (
        #|local t=setmetatable({v=4}, {__unm=function(self) return -self.v end,__bnot=function(self) return ~self.v end}); print(-t, ~t)
        #|
      ),
      false,
      (
        #|-4	-5
        #|
      ),
      false,
      None,
    ),
    (
      "numfmt/base_digits.lua",
      "@base_digits.lua",
      (
        #|print(tonumber(' -ff ', 16), tonumber('110', 2), tonumber('Zz', 36), tonumber('2', 2))
        #|
      ),
      false,
      (
        #|-255	6	1295	nil
        #|
      ),
      false,
      None,
    ),
    (
      "numfmt/base_overflow.lua",
      "@base_overflow.lua",
      (
        #|print(tonumber('ffffffffffffffff', 16), tonumber('10000000000000000', 16))
        #|
      ),
      false,
      (
        #|-1	0
        #|
      ),
      false,
      None,
    ),
    (
      "numfmt/decimal.lua",
      "@decimal.lua",
      (
        #|print(tonumber('  +42 '), tonumber('1.5e+2'), tonumber('.125'), tonumber('12.'))
        #|
      ),
      false,
      (
        #|42	150.0	0.125	12.0
        #|
      ),
      false,
      None,
    ),
    (
      "numfmt/decimal_overflow.lua",
      "@decimal_overflow.lua",
      (
        #|print(tonumber('9223372036854775808'), tonumber('1e999'), tonumber('-1e999'))
        #|
      ),
      false,
      (
        #|9.2233720368548e+18	inf	-inf
        #|
      ),
      false,
      None,
    ),
    (
      "numfmt/float_concat.lua",
      "@float_concat.lua",
      (
        #|print('[' .. 3.0 .. ']', '[' .. -0.0 .. ']', 'x' .. 1e15)
        #|
      ),
      false,
      (
        #|[3.0]	[-0.0]	x1e+15
        #|
      ),
      false,
      None,
    ),
    (
      "numfmt/float_subtypes.lua",
      "@float_subtypes.lua",
      (
        #|print(3, 3.0, -0.0, 1e15, 1e-5, 1e-4)
        #|
      ),
      false,
      (
        #|3	3.0	-0.0	1e+15	1e-05	0.0001
        #|
      ),
      false,
      None,
    ),
    (
      "numfmt/fractions.lua",
      "@fractions.lua",
      (
        #|print(0.1, 1/3, 2/3, 0.40000000000000002)
        #|
      ),
      false,
      (
        #|0.1	0.33333333333333	0.66666666666667	0.4
        #|
      ),
      false,
      None,
    ),
    (
      "numfmt/hex_wrapping.lua",
      "@hex_wrapping.lua",
      (
        #|print(tonumber('0xffffffffffffffff'), tonumber('0x8000000000000000'))
        #|
      ),
      false,
      (
        #|-1	-9223372036854775808
        #|
      ),
      false,
      None,
    ),
    (
      "numfmt/hexadecimal.lua",
      "@hexadecimal.lua",
      (
        #|print(tonumber('0xff'), tonumber('-0Xf'), tonumber('0x1.8p1'), tonumber('0x1p-1074'))
        #|
      ),
      false,
      (
        #|255	-15	3.0	4.9406564584125e-324
        #|
      ),
      false,
      None,
    ),
    (
      "numfmt/large_float.lua",
      "@large_float.lua",
      (
        #|print(9007199254740992.0, 123456789012345678.0, 1.7976931348623157e308)
        #|
      ),
      false,
      (
        #|9.007199254741e+15	1.2345678901235e+17	1.7976931348623e+308
        #|
      ),
      false,
      None,
    ),
    (
      "numfmt/malformed.lua",
      "@malformed.lua",
      (
        #|print(tonumber('0x'), tonumber('1e'), tonumber('1 2'), tonumber('inf'), tonumber(''), tonumber('nan'))
        #|
      ),
      false,
      (
        #|nil	nil	nil	nil	nil	nil
        #|
      ),
      false,
      None,
    ),
    (
      "numfmt/subnormal.lua",
      "@subnormal.lua",
      (
        #|print(5e-324, 2.2250738585072014e-308, 1e-320)
        #|
      ),
      false,
      (
        #|4.9406564584125e-324	2.2250738585072e-308	9.9998886718268e-321
        #|
      ),
      false,
      None,
    ),
    (
      "perf/concat.lua",
      "@concat.lua",
      (
        #|local s=''; for i=1,10000 do s=s..'x' end; print(#s)
        #|
      ),
      false,
      (
        #|10000
        #|
      ),
      false,
      None,
    ),
    (
      "perf/fib.lua",
      "@fib.lua",
      (
        #|local function fib(n) if n<2 then return n end; return fib(n-1)+fib(n-2) end; print(fib(27))
        #|
      ),
      false,
      (
        #|196418
        #|
      ),
      false,
      None,
    ),
    (
      "perf/fill.lua",
      "@fill.lua",
      (
        #|local t={}; for i=1,100000 do t[i]=i*2 end; print(#t,t[100000])
        #|
      ),
      false,
      (
        #|100000	200000
        #|
      ),
      false,
      None,
    ),
    (
      "perf/loop.lua",
      "@loop.lua",
      (
        #|local s=0; for i=1,1000000 do s=s+i end; print(s)
        #|
      ),
      false,
      (
        #|500000500000
        #|
      ),
      false,
      None,
    ),
    (
      "strings/binary_stdout.lua",
      "@binary_stdout.lua",
      (
        #|print("\0\255x")
        #|
      ),
      false,
      (
        #|00ff780a
      ),
      true,
      None,
    ),
    (
      "strings/byte_order.lua",
      "@byte_order.lua",
      (
        #|print('é' > 'z', 'ß' < 'é', #'😀')
        #|
      ),
      false,
      (
        #|true	true	4
        #|
      ),
      false,
      None,
    ),
    (
      "strings/bytes.lua",
      "@bytes.lua",
      (
        #|print(#"é", "a" .. 3, tostring(false), tostring(nil))
        #|
      ),
      false,
      (
        #|2	a3	false	nil
        #|
      ),
      false,
      None,
    ),
    (
      "strings/escape_bytes.lua",
      "@escape_bytes.lua",
      (
        #|print(#"\000\255\127", "\255" > "\127", "\0a" < "\0b")
        #|
      ),
      false,
      (
        #|3	true	true
        #|
      ),
      false,
      None,
    ),
    (
      "strings/escape_spacing.lua",
      "@escape_spacing.lua",
      (
        #|print("a\z   
        #|     b", "a\tb", "a\nb")
        #|
      ),
      false,
      (
        #|ab	a	b	a
        #|b
        #|
      ),
      false,
      None,
    ),
    (
      "strings/long_delimiters.lua",
      "@long_delimiters.lua",
      (
        #|print([==[a ]=] b]==], [=[c ]] d]=])
        #|
      ),
      false,
      (
        #|a ]=] b	c ]] d
        #|
      ),
      false,
      None,
    ),
    (
      "strings/long_literal.lua",
      "@long_literal.lua",
      (
        #|local s = [=[
        #|abc
        #|second
        #|]=]
        #|print(#s, s)
        #|
      ),
      false,
      (
        #|11	abc
        #|second
        #|
        #|
      ),
      false,
      None,
    ),
    (
      "strings/numeric_concat.lua",
      "@numeric_concat.lua",
      (
        #|print(1 .. 2 .. 3, 1.0 .. ':' .. -2.0)
        #|
      ),
      false,
      (
        #|123	1.0:-2.0
        #|
      ),
      false,
      None,
    ),
    (
      "strings/prefix_order.lua",
      "@prefix_order.lua",
      (
        #|print('abc' < 'abca', 'abc' == 'ab' .. 'c', 'z' > 'A')
        #|
      ),
      false,
      (
        #|true	true	true
        #|
      ),
      false,
      None,
    ),
    (
      "strings/table_keys.lua",
      "@table_keys.lua",
      (
        #|local t = {["é"] = 8, ["\0x"] = 4}; print(t["\195\169"], t["\0x"], t["\0"])
        #|
      ),
      false,
      (
        #|8	4	nil
        #|
      ),
      false,
      None,
    ),
    (
      "strings/unicode_escape.lua",
      "@unicode_escape.lua",
      (
        #|print("\u{e9}" == "é", #"\u{1f600}")
        #|
      ),
      false,
      (
        #|true	4
        #|
      ),
      false,
      None,
    ),
    (
      "tables/array_expansion.lua",
      "@array_expansion.lua",
      (
        #|local function f() return 2,3,nil end; local t={1,f()}; print(t[1], t[2], t[3], t[4])
        #|
      ),
      false,
      (
        #|1	2	3	nil
        #|
      ),
      false,
      None,
    ),
    (
      "tables/delete_array.lua",
      "@delete_array.lua",
      (
        #|local t={3,4,5}; local sum=0; for k,v in pairs(t) do sum=sum+v; t[k]=nil end; print(sum, next(t))
        #|
      ),
      false,
      (
        #|12	nil
        #|
      ),
      false,
      None,
    ),
    (
      "tables/delete_hash.lua",
      "@delete_hash.lua",
      (
        #|local t={red=3,green=4,blue=5}; local sum=0; for k,v in pairs(t) do sum=sum+v; t[k]=nil end; print(sum, next(t))
        #|
      ),
      false,
      (
        #|12	nil
        #|
      ),
      false,
      None,
    ),
    (
      "tables/duplicate_array_key.lua",
      "@duplicate_array_key.lua",
      (
        #|print(({10, [1]=20})[1], ({[1]=20, 10})[1])
        #|
      ),
      false,
      (
        #|10	10
        #|
      ),
      false,
      None,
    ),
    (
      "tables/duplicate_named_key.lua",
      "@duplicate_named_key.lua",
      (
        #|local t={x=8,['x']=9,x=10}; print(t.x)
        #|
      ),
      false,
      (
        #|10
        #|
      ),
      false,
      None,
    ),
    (
      "tables/integer_keys.lua",
      "@integer_keys.lua",
      (
        #|local t={}; t[1.0]='a'; t[2^53]='b'; t[9007199254740993]='c'; print(t[1],t[9007199254740992],t[9007199254740993])
        #|
      ),
      false,
      (
        #|a	b	c
        #|
      ),
      false,
      None,
    ),
    (
      "tables/large_table.lua",
      "@large_table.lua",
      (
        #|local t={}; for i=1,100000 do t[i]=i end; print(#t, t[1], t[100000])
        #|
      ),
      false,
      (
        #|100000	1	100000
        #|
      ),
      false,
      None,
    ),
    (
      "tables/mixed_fields.lua",
      "@mixed_fields.lua",
      (
        #|local t={9; x=7; [false]=1; 10;}; print(#t,t[1],t[2],t.x,t[false])
        #|
      ),
      false,
      (
        #|2	9	10	7	1
        #|
      ),
      false,
      None,
    ),
    (
      "tables/nan_read.lua",
      "@nan_read.lua",
      (
        #|local t={}; print(t[nil],t[0/0])
        #|
      ),
      false,
      (
        #|nil	nil
        #|
      ),
      false,
      None,
    ),
    (
      "tables/nested.lua",
      "@nested.lua",
      (
        #|local t={a={b={x=5}}}; t.a.b.y=9; print(t.a.b.x,t.a.b.y)
        #|
      ),
      false,
      (
        #|5	9
        #|
      ),
      false,
      None,
    ),
    (
      "tables/next_array.lua",
      "@next_array.lua",
      (
        #|local t={14,15,16}; local k,v=next(t); print(k,v); print(next(t,k))
        #|
      ),
      false,
      (
        #|1	14
        #|2	15
        #|
      ),
      false,
      None,
    ),
    (
      "tables/nonfinal_call.lua",
      "@nonfinal_call.lua",
      (
        #|local function f() return 9,8 end; local t={f(), label=4}; print(t[1],t[2],t.label)
        #|
      ),
      false,
      (
        #|9	nil	4
        #|
      ),
      false,
      None,
    ),
    (
      "tables/object_keys.lua",
      "@object_keys.lua",
      (
        #|local a,b={},{}; local t={[a]=1,[b]=2,[false]=3}; print(t[a],t[b],t[false],t[{}])
        #|
      ),
      false,
      (
        #|1	2	3	nil
        #|
      ),
      false,
      None,
    ),
    (
      "tables/ordered_eval.lua",
      "@ordered_eval.lua",
      (
        #|local s=''; local function f(x) s=s..x; return x end; local t={f('a'), [f('b')]=f('c'), n=f('d'), f('e')}; print(s, t[1], t.b, t.n, t[2])
        #|
      ),
      false,
      (
        #|abcde	a	c	d	e
        #|
      ),
      false,
      None,
    ),
    (
      "tables/sequence.lua",
      "@sequence.lua",
      (
        #|local t = {3, 5, 8}
        #|print(#t, t[1], t[3])
        #|t[3] = nil
        #|print(#t)
        #|
      ),
      false,
      (
        #|3	3	8
        #|2
        #|
      ),
      false,
      None,
    ),
    (
      "tables/zero_key.lua",
      "@zero_key.lua",
      (
        #|local t={}; t[-0.0]='zero'; print(t[0],t[0.0])
        #|
      ),
      false,
      (
        #|zero	zero
        #|
      ),
      false,
      None,
    ),
  ]
}
