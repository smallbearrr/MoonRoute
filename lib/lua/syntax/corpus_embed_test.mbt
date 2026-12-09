// MoonRoute infrastructure, no OSRM source.

///|
fn syntax_corpus() -> Array[(String, String, String, Bool)] {
  [
    (
      "ok/arithmetic.lua",
      (
        #|return 1+2-3*4/5//6%7^8, 2^-3
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/assign.lua",
      (
        #|a,b = f()
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/assign_index.lua",
      (
        #|a.b.c, a[1] = 3,4
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/attributes.lua",
      (
        #|local a <const>, b <close> = 1, make()
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/bitwise.lua",
      (
        #|return a & b | c ~ d << e >> f, ~x
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/booleans.lua",
      (
        #|return nil,true,false
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/call_chain.lua",
      (
        #|return a.b[c]:m(x).y
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/call_parenthesized.lua",
      (
        #|return (lanes .. '|'):gmatch("([^|]*)|")
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/call_string.lua",
      (
        #|require 'module'; f"str"; f [[long]]
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/call_table.lua",
      (
        #|return Set { 'a' }, a:m{1}, f{1} + 2
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/comparison.lua",
      (
        #|return a == b, a ~= b, a < b, a <= b, a > b, a >= b
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/continued_string.lua",
      (
        #|return 'first\
        #|second'
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/decimal.lua",
      (
        #|return 1., 0.5, 180/3.6, .5, 1e-2
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/deep_parens.lua",
      (
        #|return (((((((((((((((((((((((((((((((((((((((((((((((((((((((((((((((((1)))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/do_scope.lua",
      (
        #|do local x = x; f(x) end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/empty.lua",
      (
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/environment.lua",
      (
        #|local _ENV = env; return function() return field end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/extended_escapes.lua",
      (
        #|return '\x41\065\z  Z\u{7fffffff}\0'
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/generic_for.lua",
      (
        #|for k,v in pairs(t) do f(k,v) end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/generic_for_multiple.lua",
      (
        #|for a,b in iterator, t, x, closer do end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/goto_backward.lua",
      (
        #|::again:: f() goto again
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/goto_forward.lua",
      (
        #|goto done; f(); ::done::
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/goto_loop_tail.lua",
      (
        #|for i=1,10 do if i < 5 then goto next end local x=i f(x) ::next::; end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/goto_multilevel.lua",
      (
        #|while a do while b do goto done end end ::done::
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/hex.lua",
      (
        #|return 0x1, 0x1.8p3, 0x.8, 0Xff, 0x7fffffffffffffff + 1, 0xe+1
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/if_branches.lua",
      (
        #|if a then f() elseif b then g() elseif c then h() else i() end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/label_parent_later.lua",
      (
        #|do goto a ::a:: end ::a::
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/label_siblings.lua",
      (
        #|do ::a:: end do ::a:: end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/line_comments.lua",
      (
        #|-- line comment
        #|x = 2 -- second comment
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/local.lua",
      (
        #|local x
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/local_initializer_scope.lua",
      (
        #|local f = function() return f() end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/local_recursion.lua",
      (
        #|local function f(n) if n > 0 then return f(n-1) end end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/local_values.lua",
      (
        #|local a,b,c = 1, 2, f()
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/logical.lua",
      (
        #|return not a == b, a or b and c, a..b..c
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/long_comments.lua",
      (
        #|--[[ comment ]]
        #|--[==[ still ]=] ignored ]==]
        #|return 1
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/long_string.lua",
      (
        #|return [[
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|a long string segment
        #|]]
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/long_strings.lua",
      (
        #|return [[plain]], [==[
        #|leveled ]=] string]==]
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/loop_break.lua",
      (
        #|while a do for i=1,3 do break end break end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/main_varargs.lua",
      (
        #|return ...
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/many_locals.lua",
      (
        #|local v0
        #|local v1
        #|local v2
        #|local v3
        #|local v4
        #|local v5
        #|local v6
        #|local v7
        #|local v8
        #|local v9
        #|local v10
        #|local v11
        #|local v12
        #|local v13
        #|local v14
        #|local v15
        #|local v16
        #|local v17
        #|local v18
        #|local v19
        #|local v20
        #|local v21
        #|local v22
        #|local v23
        #|local v24
        #|local v25
        #|local v26
        #|local v27
        #|local v28
        #|local v29
        #|local v30
        #|local v31
        #|local v32
        #|local v33
        #|local v34
        #|local v35
        #|local v36
        #|local v37
        #|local v38
        #|local v39
        #|local v40
        #|local v41
        #|local v42
        #|local v43
        #|local v44
        #|local v45
        #|local v46
        #|local v47
        #|local v48
        #|local v49
        #|local v50
        #|local v51
        #|local v52
        #|local v53
        #|local v54
        #|local v55
        #|local v56
        #|local v57
        #|local v58
        #|local v59
        #|local v60
        #|local v61
        #|local v62
        #|local v63
        #|local v64
        #|local v65
        #|local v66
        #|local v67
        #|local v68
        #|local v69
        #|local v70
        #|local v71
        #|local v72
        #|local v73
        #|local v74
        #|local v75
        #|local v76
        #|local v77
        #|local v78
        #|local v79
        #|local v80
        #|local v81
        #|local v82
        #|local v83
        #|local v84
        #|local v85
        #|local v86
        #|local v87
        #|local v88
        #|local v89
        #|local v90
        #|local v91
        #|local v92
        #|local v93
        #|local v94
        #|local v95
        #|local v96
        #|local v97
        #|local v98
        #|local v99
        #|local v100
        #|local v101
        #|local v102
        #|local v103
        #|local v104
        #|local v105
        #|local v106
        #|local v107
        #|local v108
        #|local v109
        #|local v110
        #|local v111
        #|local v112
        #|local v113
        #|local v114
        #|local v115
        #|local v116
        #|local v117
        #|local v118
        #|local v119
        #|local v120
        #|local v121
        #|local v122
        #|local v123
        #|local v124
        #|local v125
        #|local v126
        #|local v127
        #|local v128
        #|local v129
        #|local v130
        #|local v131
        #|local v132
        #|local v133
        #|local v134
        #|local v135
        #|local v136
        #|local v137
        #|local v138
        #|local v139
        #|local v140
        #|local v141
        #|local v142
        #|local v143
        #|local v144
        #|local v145
        #|local v146
        #|local v147
        #|local v148
        #|local v149
        #|local v150
        #|local v151
        #|local v152
        #|local v153
        #|local v154
        #|local v155
        #|local v156
        #|local v157
        #|local v158
        #|local v159
        #|local v160
        #|local v161
        #|local v162
        #|local v163
        #|local v164
        #|local v165
        #|local v166
        #|local v167
        #|local v168
        #|local v169
        #|local v170
        #|local v171
        #|local v172
        #|local v173
        #|local v174
        #|local v175
        #|local v176
        #|local v177
        #|local v178
        #|local v179
        #|local v180
        #|local v181
        #|local v182
        #|local v183
        #|local v184
        #|local v185
        #|local v186
        #|local v187
        #|local v188
        #|local v189
        #|local v190
        #|local v191
        #|local v192
        #|local v193
        #|local v194
        #|local v195
        #|local v196
        #|local v197
        #|local v198
        #|local v199
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/method_function.lua",
      (
        #|function a.b:c(x) return self.x, x end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/named_function.lua",
      (
        #|function a.b.c(x, y) return x,y end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/numeric_for.lua",
      (
        #|for i=0,10000,1 do f(i) end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/numeric_for_default.lua",
      (
        #|for i=1,n do f(i) end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/paren.lua",
      (
        #|return (f()), (x).a
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/repeat_scope.lua",
      (
        #|repeat local done = f() until done
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/return_call.lua",
      (
        #|return f(x)
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/return_empty.lua",
      (
        #|return;
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/return_semicolon.lua",
      (
        #|return Measure;
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/return_string.lua",
      (
        #|return require('foot')
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/semicolons.lua",
      (
        #|; may_be_ignored = false; ;
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/short_escapes.lua",
      (
        #|return '\n\\\"\a\b\f\r\t\v', "a\'b" 
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/table_empty.lua",
      (
        #|return {}
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/table_fields.lua",
      (
        #|return {1; name = 2, [f()] = {3,}, 4;}
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/unary.lua",
      (
        #|return -x^2, not x, #x
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/varargs.lua",
      (
        #|return function(first, ...) return first, ... end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "ok/while_loop.lua",
      (
        #|while check() do if stop then break end end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "err/assign_equals_expected.lua",
      (
        #|a,b end
      ),
      (
        #|input:1: '=' expected near 'end'
        #|
      ),
      false,
    ),
    (
      "err/assign_paren.lua",
      (
        #|(x) = 1
      ),
      (
        #|input:1: syntax error near '='
        #|
      ),
      false,
    ),
    (
      "err/attr_close_expected.lua",
      (
        #|local x <const = 1
      ),
      (
        #|input:1: '>' expected near '='
        #|
      ),
      false,
    ),
    (
      "err/attribute_unknown.lua",
      (
        #|local a <foo> = 1
      ),
      (
        #|input:1: unknown attribute 'foo'
        #|
      ),
      false,
    ),
    (
      "err/break_at_end.lua",
      (
        #|break
        #|
      ),
      (
        #|input:2: break outside loop at line 1
        #|
      ),
      false,
    ),
    (
      "err/break_outside.lua",
      (
        #|break
      ),
      (
        #|input:1: break outside loop at line 1
        #|
      ),
      false,
    ),
    (
      "err/call_close_expected.lua",
      (
        #|return f(
        #|1
      ),
      (
        #|input:2: ')' expected (to close '(' at line 1) near <eof>
        #|
      ),
      false,
    ),
    (
      "err/close_assign.lua",
      (
        #|local x <close> = f(); x = 2
      ),
      (
        #|input:1: attempt to assign to const variable 'x'
        #|
      ),
      false,
    ),
    (
      "err/const_assign.lua",
      (
        #|local x <const> = 1; x = 2
      ),
      (
        #|input:1: attempt to assign to const variable 'x'
        #|
      ),
      false,
    ),
    (
      "err/const_upvalue.lua",
      (
        #|local x <const> = 1; return function() x = 2 end
      ),
      (
        #|input:1: attempt to assign to const variable 'x'
        #|
      ),
      false,
    ),
    (
      "err/eof_expected.lua",
      (
        #|end
      ),
      (
        #|input:1: <eof> expected near 'end'
        #|
      ),
      false,
    ),
    (
      "err/escape_decimal.lua",
      (
        #|x = '\300'
      ),
      (
        #|input:1: decimal escape too large near ''\300''
        #|
      ),
      false,
    ),
    (
      "err/escape_hex.lua",
      (
        #|x = '\xZZ'
      ),
      (
        #|input:1: hexadecimal digit expected near ''\xZ'
        #|
      ),
      false,
    ),
    (
      "err/escape_unicode.lua",
      (
        #|x = '\u{110000000}'
      ),
      (
        #|input:1: UTF-8 value too large near ''\u{110000000'
        #|
      ),
      false,
    ),
    (
      "err/escape_unicode_close.lua",
      (
        #|return '\u{aX'
      ),
      (
        #|input:1: missing '}' near ''\u{aX'
        #|
      ),
      false,
    ),
    (
      "err/escape_unicode_open.lua",
      (
        #|return '\ux'
      ),
      (
        #|input:1: missing '{' near ''\ux'
        #|
      ),
      false,
    ),
    (
      "err/escape_unknown.lua",
      (
        #|x = '\q'
      ),
      (
        #|input:1: invalid escape sequence near ''\q'
        #|
      ),
      false,
    ),
    (
      "err/for_comma.lua",
      (
        #|for i=1 do end
      ),
      (
        #|input:1: ',' expected near 'do'
        #|
      ),
      false,
    ),
    (
      "err/for_do_expected.lua",
      (
        #|for i=1,2 end
      ),
      (
        #|input:1: 'do' expected near 'end'
        #|
      ),
      false,
    ),
    (
      "err/for_in_expected.lua",
      (
        #|for a,b do end
      ),
      (
        #|input:1: 'in' expected near 'do'
        #|
      ),
      false,
    ),
    (
      "err/for_in_or_equal_expected.lua",
      (
        #|for a do end
      ),
      (
        #|input:1: '=' or 'in' expected near 'do'
        #|
      ),
      false,
    ),
    (
      "err/function_end.lua",
      (
        #|function f()
        #| if x then
        #|end
      ),
      (
        #|input:3: 'end' expected (to close 'function' at line 1) near <eof>
        #|
      ),
      false,
    ),
    (
      "err/goto_at_end.lua",
      (
        #|goto absent
        #|
      ),
      (
        #|input:2: no visible label 'absent' for <goto> at line 1
        #|
      ),
      false,
    ),
    (
      "err/goto_invisible.lua",
      (
        #|do ::hidden:: end
        #|goto hidden
      ),
      (
        #|input:2: no visible label 'hidden' for <goto> at line 2
        #|
      ),
      false,
    ),
    (
      "err/goto_missing.lua",
      (
        #|goto nolabel
      ),
      (
        #|input:1: no visible label 'nolabel' for <goto> at line 1
        #|
      ),
      false,
    ),
    (
      "err/goto_scope.lua",
      (
        #|do local x goto l1; local y ::l1:: print(y) end
      ),
      (
        #|input:1: <goto l1> at line 1 jumps into the scope of local 'y'
        #|
      ),
      false,
    ),
    (
      "err/goto_scope_lines.lua",
      (
        #|goto L
        #|local x,y
        #|::L::
        #|;
        #|print(2)
      ),
      (
        #|input:5: <goto L> at line 1 jumps into the scope of local 'x'
        #|
      ),
      false,
    ),
    (
      "err/if_end.lua",
      (
        #|if x then
      ),
      (
        #|input:1: 'end' expected near <eof>
        #|
      ),
      false,
    ),
    (
      "err/index_close_expected.lua",
      (
        #|return a[
        #|1
      ),
      (
        #|input:2: ']' expected near <eof>
        #|
      ),
      false,
    ),
    (
      "err/invalid_byte.lua",
      (
        #|ff
      ),
      (
        #|input:1: unexpected symbol near '<\255>'
        #|
      ),
      true,
    ),
    (
      "err/label_close_expected.lua",
      (
        #|::a:
      ),
      (
        #|input:1: '::' expected near ':'
        #|
      ),
      false,
    ),
    (
      "err/label_duplicate.lua",
      (
        #|::a:: ::a::
      ),
      (
        #|input:1: label 'a' already defined on line 1
        #|
      ),
      false,
    ),
    (
      "err/label_lines.lua",
      (
        #|::a::
        #|::a::
        #|
      ),
      (
        #|input:3: label 'a' already defined on line 2
        #|
      ),
      false,
    ),
    (
      "err/local_function_line.lua",
      (
        #|local function f
        #|()
        #|
      ),
      (
        #|input:3: 'end' expected (to close 'function' at line 2) near <eof>
        #|
      ),
      false,
    ),
    (
      "err/local_limit.lua",
      (
        #|local v0
        #|local v1
        #|local v2
        #|local v3
        #|local v4
        #|local v5
        #|local v6
        #|local v7
        #|local v8
        #|local v9
        #|local v10
        #|local v11
        #|local v12
        #|local v13
        #|local v14
        #|local v15
        #|local v16
        #|local v17
        #|local v18
        #|local v19
        #|local v20
        #|local v21
        #|local v22
        #|local v23
        #|local v24
        #|local v25
        #|local v26
        #|local v27
        #|local v28
        #|local v29
        #|local v30
        #|local v31
        #|local v32
        #|local v33
        #|local v34
        #|local v35
        #|local v36
        #|local v37
        #|local v38
        #|local v39
        #|local v40
        #|local v41
        #|local v42
        #|local v43
        #|local v44
        #|local v45
        #|local v46
        #|local v47
        #|local v48
        #|local v49
        #|local v50
        #|local v51
        #|local v52
        #|local v53
        #|local v54
        #|local v55
        #|local v56
        #|local v57
        #|local v58
        #|local v59
        #|local v60
        #|local v61
        #|local v62
        #|local v63
        #|local v64
        #|local v65
        #|local v66
        #|local v67
        #|local v68
        #|local v69
        #|local v70
        #|local v71
        #|local v72
        #|local v73
        #|local v74
        #|local v75
        #|local v76
        #|local v77
        #|local v78
        #|local v79
        #|local v80
        #|local v81
        #|local v82
        #|local v83
        #|local v84
        #|local v85
        #|local v86
        #|local v87
        #|local v88
        #|local v89
        #|local v90
        #|local v91
        #|local v92
        #|local v93
        #|local v94
        #|local v95
        #|local v96
        #|local v97
        #|local v98
        #|local v99
        #|local v100
        #|local v101
        #|local v102
        #|local v103
        #|local v104
        #|local v105
        #|local v106
        #|local v107
        #|local v108
        #|local v109
        #|local v110
        #|local v111
        #|local v112
        #|local v113
        #|local v114
        #|local v115
        #|local v116
        #|local v117
        #|local v118
        #|local v119
        #|local v120
        #|local v121
        #|local v122
        #|local v123
        #|local v124
        #|local v125
        #|local v126
        #|local v127
        #|local v128
        #|local v129
        #|local v130
        #|local v131
        #|local v132
        #|local v133
        #|local v134
        #|local v135
        #|local v136
        #|local v137
        #|local v138
        #|local v139
        #|local v140
        #|local v141
        #|local v142
        #|local v143
        #|local v144
        #|local v145
        #|local v146
        #|local v147
        #|local v148
        #|local v149
        #|local v150
        #|local v151
        #|local v152
        #|local v153
        #|local v154
        #|local v155
        #|local v156
        #|local v157
        #|local v158
        #|local v159
        #|local v160
        #|local v161
        #|local v162
        #|local v163
        #|local v164
        #|local v165
        #|local v166
        #|local v167
        #|local v168
        #|local v169
        #|local v170
        #|local v171
        #|local v172
        #|local v173
        #|local v174
        #|local v175
        #|local v176
        #|local v177
        #|local v178
        #|local v179
        #|local v180
        #|local v181
        #|local v182
        #|local v183
        #|local v184
        #|local v185
        #|local v186
        #|local v187
        #|local v188
        #|local v189
        #|local v190
        #|local v191
        #|local v192
        #|local v193
        #|local v194
        #|local v195
        #|local v196
        #|local v197
        #|local v198
        #|local v199
        #|local v200
      ),
      (
        #|input:201: too many local variables (limit is 200) in main function near <eof>
        #|
      ),
      false,
    ),
    (
      "err/long_comment_eof.lua",
      (
        #|--[[ unfinished
      ),
      (
        #|input:1: unfinished long comment (starting at line 1) near <eof>
        #|
      ),
      false,
    ),
    (
      "err/long_delimiter.lua",
      (
        #|return [==x
      ),
      (
        #|input:1: invalid long string delimiter near '[=='
        #|
      ),
      false,
    ),
    (
      "err/long_eof.lua",
      (
        #|x = [[abc
      ),
      (
        #|input:1: unfinished long string (starting at line 1) near <eof>
        #|
      ),
      false,
    ),
    (
      "err/method_args.lua",
      (
        #|a.b:c = 1
      ),
      (
        #|input:1: function arguments expected near '='
        #|
      ),
      false,
    ),
    (
      "err/multiline_eof.lua",
      (
        #|x = 1 +
        #| 2 *
        #|
      ),
      (
        #|input:3: unexpected symbol near <eof>
        #|
      ),
      false,
    ),
    (
      "err/multiple_close.lua",
      (
        #|local x <close>, y <close>
      ),
      (
        #|input:1: multiple to-be-closed variables in local list
        #|
      ),
      false,
    ),
    (
      "err/name_expected.lua",
      (
        #|local = 1
      ),
      (
        #|input:1: <name> expected near '='
        #|
      ),
      false,
    ),
    (
      "err/non_vararg.lua",
      (
        #|return function() return ... end
      ),
      (
        #|input:1: cannot use '...' outside a vararg function near '...'
        #|
      ),
      false,
    ),
    (
      "err/number_concat.lua",
      (
        #|return 1..2
      ),
      (
        #|input:1: malformed number near '1..2'
        #|
      ),
      false,
    ),
    (
      "err/number_exponent.lua",
      (
        #|x = 1e
      ),
      (
        #|input:1: malformed number near '1e'
        #|
      ),
      false,
    ),
    (
      "err/number_hex.lua",
      (
        #|x = 0x
      ),
      (
        #|input:1: malformed number near '0x'
        #|
      ),
      false,
    ),
    (
      "err/number_letter.lua",
      (
        #|x = 3x
      ),
      (
        #|input:1: malformed number near '3x'
        #|
      ),
      false,
    ),
    (
      "err/number_underscore.lua",
      (
        #|return 1_0
      ),
      (
        #|input:1: malformed number near '1_'
        #|
      ),
      false,
    ),
    (
      "err/parameter_expected.lua",
      (
        #|function f(a, in) end
      ),
      (
        #|input:1: <name> or '...' expected near 'in'
        #|
      ),
      false,
    ),
    (
      "err/paren_close_expected.lua",
      (
        #|return (
        #|1
      ),
      (
        #|input:2: ')' expected (to close '(' at line 1) near <eof>
        #|
      ),
      false,
    ),
    (
      "err/repeat_label_scope.lua",
      (
        #|repeat goto l; local x; ::l:: until x
      ),
      (
        #|input:1: <goto l> at line 1 jumps into the scope of local 'x'
        #|
      ),
      false,
    ),
    (
      "err/repeat_until_expected.lua",
      (
        #|repeat
        #| f()
        #|end
      ),
      (
        #|input:3: 'until' expected (to close 'repeat' at line 1) near 'end'
        #|
      ),
      false,
    ),
    (
      "err/return_in_block.lua",
      (
        #|if x then
        #| return 1
        #| x=2
        #|end
      ),
      (
        #|input:3: 'end' expected (to close 'if' at line 1) near 'x'
        #|
      ),
      false,
    ),
    (
      "err/return_must_be_last.lua",
      (
        #|return 1; local x
      ),
      (
        #|input:1: <eof> expected near 'local'
        #|
      ),
      false,
    ),
    (
      "err/return_return.lua",
      (
        #|return return
      ),
      (
        #|input:1: unexpected symbol near 'return'
        #|
      ),
      false,
    ),
    (
      "err/statement_expression.lua",
      (
        #|x + 1
      ),
      (
        #|input:1: syntax error near '+'
        #|
      ),
      false,
    ),
    (
      "err/string_eof.lua",
      (
        #|x = 'abc
      ),
      (
        #|input:1: unfinished string near <eof>
        #|
      ),
      false,
    ),
    (
      "err/string_newline.lua",
      (
        #|x = "abc
        #|def"
      ),
      (
        #|input:1: unfinished string near '"abc'
        #|
      ),
      false,
    ),
    (
      "err/table_close_expected.lua",
      (
        #|return {
        #|a = 1
      ),
      (
        #|input:2: '}' expected (to close '{' at line 1) near <eof>
        #|
      ),
      false,
    ),
    (
      "err/table_equals_expected.lua",
      (
        #|return {[
        #|1] 42}
      ),
      (
        #|input:2: '=' expected near '42'
        #|
      ),
      false,
    ),
    (
      "err/then_expected.lua",
      (
        #|if x do end
      ),
      (
        #|input:1: 'then' expected near 'do'
        #|
      ),
      false,
    ),
    (
      "err/unexpected_eof.lua",
      (
        #|x = 1 + 
      ),
      (
        #|input:1: unexpected symbol near <eof>
        #|
      ),
      false,
    ),
    (
      "err/unexpected_equals.lua",
      (
        #|x = = 1
      ),
      (
        #|input:1: unexpected symbol near '='
        #|
      ),
      false,
    ),
    (
      "err/upvalue_limit.lua",
      (
        #|local a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,a10,a11,a12,a13,a14,a15,a16,a17,a18,a19,a20,a21,a22,a23,a24,a25,a26,a27,a28,a29,a30,a31,a32,a33,a34,a35,a36,a37,a38,a39,a40,a41,a42,a43,a44,a45,a46,a47,a48,a49,a50,a51,a52,a53,a54,a55
        #|local function outer()
        #|  local b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,b10,b11,b12,b13,b14,b15,b16,b17,b18,b19,b20,b21,b22,b23,b24,b25,b26,b27,b28,b29,b30,b31,b32,b33,b34,b35,b36,b37,b38,b39,b40,b41,b42,b43,b44,b45,b46,b47,b48,b49,b50,b51,b52,b53,b54,b55,b56,b57,b58,b59,b60,b61,b62,b63,b64,b65,b66,b67,b68,b69,b70,b71,b72,b73,b74,b75,b76,b77,b78,b79,b80,b81,b82,b83,b84,b85,b86,b87,b88,b89,b90,b91,b92,b93,b94,b95,b96,b97,b98,b99,b100,b101,b102,b103,b104,b105,b106,b107,b108,b109,b110,b111,b112,b113,b114,b115,b116,b117,b118,b119,b120,b121,b122,b123,b124,b125,b126,b127,b128,b129,b130,b131,b132,b133,b134,b135,b136,b137,b138,b139,b140,b141,b142,b143,b144,b145,b146,b147,b148,b149,b150,b151,b152,b153,b154,b155,b156,b157,b158,b159,b160,b161,b162,b163,b164,b165,b166,b167,b168,b169,b170,b171,b172,b173,b174,b175,b176,b177,b178,b179,b180,b181,b182,b183,b184,b185,b186,b187,b188,b189,b190,b191,b192,b193,b194,b195,b196,b197,b198,b199
        #|  return function() return function() a0=a0;a1=a1;a2=a2;a3=a3;a4=a4;a5=a5;a6=a6;a7=a7;a8=a8;a9=a9;a10=a10;a11=a11;a12=a12;a13=a13;a14=a14;a15=a15;a16=a16;a17=a17;a18=a18;a19=a19;a20=a20;a21=a21;a22=a22;a23=a23;a24=a24;a25=a25;a26=a26;a27=a27;a28=a28;a29=a29;a30=a30;a31=a31;a32=a32;a33=a33;a34=a34;a35=a35;a36=a36;a37=a37;a38=a38;a39=a39;a40=a40;a41=a41;a42=a42;a43=a43;a44=a44;a45=a45;a46=a46;a47=a47;a48=a48;a49=a49;a50=a50;a51=a51;a52=a52;a53=a53;a54=a54;a55=a55;b0=b0;b1=b1;b2=b2;b3=b3;b4=b4;b5=b5;b6=b6;b7=b7;b8=b8;b9=b9;b10=b10;b11=b11;b12=b12;b13=b13;b14=b14;b15=b15;b16=b16;b17=b17;b18=b18;b19=b19;b20=b20;b21=b21;b22=b22;b23=b23;b24=b24;b25=b25;b26=b26;b27=b27;b28=b28;b29=b29;b30=b30;b31=b31;b32=b32;b33=b33;b34=b34;b35=b35;b36=b36;b37=b37;b38=b38;b39=b39;b40=b40;b41=b41;b42=b42;b43=b43;b44=b44;b45=b45;b46=b46;b47=b47;b48=b48;b49=b49;b50=b50;b51=b51;b52=b52;b53=b53;b54=b54;b55=b55;b56=b56;b57=b57;b58=b58;b59=b59;b60=b60;b61=b61;b62=b62;b63=b63;b64=b64;b65=b65;b66=b66;b67=b67;b68=b68;b69=b69;b70=b70;b71=b71;b72=b72;b73=b73;b74=b74;b75=b75;b76=b76;b77=b77;b78=b78;b79=b79;b80=b80;b81=b81;b82=b82;b83=b83;b84=b84;b85=b85;b86=b86;b87=b87;b88=b88;b89=b89;b90=b90;b91=b91;b92=b92;b93=b93;b94=b94;b95=b95;b96=b96;b97=b97;b98=b98;b99=b99;b100=b100;b101=b101;b102=b102;b103=b103;b104=b104;b105=b105;b106=b106;b107=b107;b108=b108;b109=b109;b110=b110;b111=b111;b112=b112;b113=b113;b114=b114;b115=b115;b116=b116;b117=b117;b118=b118;b119=b119;b120=b120;b121=b121;b122=b122;b123=b123;b124=b124;b125=b125;b126=b126;b127=b127;b128=b128;b129=b129;b130=b130;b131=b131;b132=b132;b133=b133;b134=b134;b135=b135;b136=b136;b137=b137;b138=b138;b139=b139;b140=b140;b141=b141;b142=b142;b143=b143;b144=b144;b145=b145;b146=b146;b147=b147;b148=b148;b149=b149;b150=b150;b151=b151;b152=b152;b153=b153;b154=b154;b155=b155;b156=b156;b157=b157;b158=b158;b159=b159;b160=b160;b161=b161;b162=b162;b163=b163;b164=b164;b165=b165;b166=b166;b167=b167;b168=b168;b169=b169;b170=b170;b171=b171;b172=b172;b173=b173;b174=b174;b175=b175;b176=b176;b177=b177;b178=b178;b179=b179;b180=b180;b181=b181;b182=b182;b183=b183;b184=b184;b185=b185;b186=b186;b187=b187;b188=b188;b189=b189;b190=b190;b191=b191;b192=b192;b193=b193;b194=b194;b195=b195;b196=b196;b197=b197;b198=b198;b199=b199 end end
        #|end
        #|
      ),
      (
        #|input:4: too many upvalues (limit is 255) in function at line 4 near '='
        #|
      ),
      false,
    ),
    (
      "err/while_do_expected.lua",
      (
        #|while x end
      ),
      (
        #|input:1: 'do' expected near 'end'
        #|
      ),
      false,
    ),
    (
      "profiles/bicycle.lua",
      (
        #|-- Bicycle profile
        #|
        #|api_version = 4
        #|
        #|Set = require('lib/set')
        #|Sequence = require('lib/sequence')
        #|Handlers = require("lib/way_handlers")
        #|TrafficSignal = require("lib/traffic_signal")
        #|find_access_tag = require("lib/access").find_access_tag
        #|resolve_access = require("lib/access").resolve_access
        #|Tags = require('lib/tags')
        #|limit = require("lib/maxspeed").limit
        #|Measure = require("lib/measure")
        #|
        #|function setup()
        #|  local default_speed = 15
        #|  local walking_speed = 4
        #|
        #|  return {
        #|    properties = {
        #|      u_turn_penalty                = 20,
        #|      traffic_signal_penalty        = 2,
        #|      --weight_name                   = 'cyclability',
        #|      weight_name                   = 'duration',
        #|      process_call_tagless_node     = false,
        #|      max_speed_for_map_matching    = 40/3.6, -- kmph -> m/s (reduced from 110 to realistic bicycle speed)
        #|      use_turn_restrictions         = true,
        #|      continue_straight_at_waypoint = false,
        #|      mode_change_penalty           = 30,
        #|    },
        #|
        #|    default_mode              = mode.cycling,
        #|    default_speed             = default_speed,
        #|    walking_speed             = walking_speed,
        #|    oneway_handling           = true,
        #|    turn_penalty              = 6,
        #|    turn_bias                 = 1.4,
        #|    use_public_transport      = true,
        #|
        #|    -- Exclude narrow ways, in particular to route with cargo bike
        #|    width                     = nil, -- Cargo bike could 0.5 width, in meters
        #|    exclude_cargo_bike        = false,
        #|
        #|    -- Maximum speed for recreational cycling
        #|    vehicle_max_speed         = 21, -- in km/h, realistic for recreational bikers
        #|
        #|    allowed_start_modes = Set {
        #|      mode.cycling,
        #|      mode.pushing_bike
        #|    },
        #|
        #|    barrier_blacklist = Set {
        #|      'yes',
        #|      'wall',
        #|      'fence'
        #|    },
        #|
        #|    access_tag_whitelist = Set {
        #|      'yes',
        #|      'permissive',
        #|      'designated'
        #|    },
        #|
        #|    access_tag_blacklist = Set {
        #|      'no',
        #|      'private',
        #|      'agricultural',
        #|      'forestry',
        #|      'delivery',
        #|      -- When a way is tagged with `use_sidepath` a parallel way suitable for
        #|      -- cyclists is mapped and must be used instead (by law). This tag is
        #|      -- used on ways that normally may be used by cyclists, but not when
        #|      -- a signposted parallel cycleway is available. For purposes of routing
        #|      -- cyclists, this value should be treated as 'no access for bicycles'.
        #|      'use_sidepath'
        #|    },
        #|
        #|    restricted_access_tag_list = Set { },
        #|
        #|    restricted_highway_whitelist = Set { },
        #|
        #|    -- tags disallow access to in combination with highway=service
        #|    service_access_tag_blacklist = Set { },
        #|
        #|    construction_whitelist = Set {
        #|      'no',
        #|      'widening',
        #|      'minor',
        #|    },
        #|
        #|    access_tags_hierarchy = Sequence {
        #|      'bicycle',
        #|      'vehicle',
        #|      'access'
        #|    },
        #|
        #|    restrictions = Set {
        #|      'bicycle'
        #|    },
        #|
        #|    cycleway_tags = Set {
        #|      'track',
        #|      'lane',
        #|      'share_busway',
        #|      'sharrow',
        #|      'shared',
        #|      'shared_lane'
        #|    },
        #|
        #|    opposite_cycleway_tags = Set {
        #|      'opposite',
        #|      'opposite_lane',
        #|      'opposite_track',
        #|    },
        #|
        #|    -- reduce the driving speed by 30% for unsafe roads
        #|    -- only used for cyclability metric
        #|    unsafe_highway_list = {
        #|      primary = 0.5,
        #|      secondary = 0.65,
        #|      tertiary = 0.8,
        #|      primary_link = 0.5,
        #|      secondary_link = 0.65,
        #|      tertiary_link = 0.8,
        #|    },
        #|
        #|    service_penalties = {
        #|      alley             = 0.5,
        #|    },
        #|
        #|    bicycle_speeds = {
        #|      cycleway = default_speed,
        #|      primary = default_speed,
        #|      primary_link = default_speed,
        #|      secondary = default_speed,
        #|      secondary_link = default_speed,
        #|      tertiary = default_speed,
        #|      tertiary_link = default_speed,
        #|      residential = default_speed,
        #|      unclassified = default_speed,
        #|      living_street = default_speed,
        #|      service = default_speed,
        #|      track = 12,
        #|      path = 13
        #|    },
        #|
        #|    pedestrian_speeds = {
        #|      footway = walking_speed,
        #|      pedestrian = walking_speed,
        #|      steps = 2
        #|    },
        #|
        #|    railway_speeds = {
        #|      train = 10,
        #|      railway = 10,
        #|      subway = 10,
        #|      light_rail = 10,
        #|      monorail = 10,
        #|      tram = 10
        #|    },
        #|
        #|    platform_speeds = {
        #|      platform = walking_speed
        #|    },
        #|
        #|    amenity_speeds = {
        #|      parking = 10,
        #|      parking_entrance = 10
        #|    },
        #|
        #|    man_made_speeds = {
        #|      pier = walking_speed
        #|    },
        #|
        #|    route_speeds = {
        #|      ferry = 5
        #|    },
        #|
        #|    bridge_speeds = {
        #|      movable = 5
        #|    },
        #|
        #|    surface_speeds = {
        #|      asphalt = default_speed,
        #|      chipseal = default_speed,
        #|      concrete = default_speed,
        #|      concrete_lanes = default_speed,
        #|      wood = 10,
        #|      metal = 10,
        #|      ["cobblestone:flattened"] = 10,
        #|      paving_stones = 10,
        #|      compacted = 10,
        #|      cobblestone = 7,
        #|      unpaved = 6,
        #|      fine_gravel = 10,
        #|      gravel = 6,
        #|      pebblestone = 6,
        #|      grass_paver = 6,
        #|      ground = 10,
        #|      dirt = 8,
        #|      earth = 6,
        #|      laterite = 5,
        #|      grass = 6,
        #|      mud = 3,
        #|      sand = 3,
        #|      woodchips = 3,
        #|      sett = 9
        #|    },
        #|
        #|    classes = Sequence {
        #|        'ferry', 'tunnel'
        #|    },
        #|
        #|    -- Which classes should be excludable
        #|    -- This increases memory usage so its disabled by default.
        #|    excludable = Sequence {
        #|--        Set {'ferry'}
        #|    },
        #|
        #|    tracktype_speeds = {
        #|    },
        #|
        #|    smoothness_speeds = {
        #|    },
        #|
        #|    avoid = Set {
        #|      'impassable',
        #|      'construction',
        #|      'proposed',
        #|      'motorroad'
        #|    }
        #|  }
        #|end
        #|
        #|function process_node(profile, node, result)
        #|  -- parse access and barrier tags
        #|  local highway = node:get_value_by_key("highway")
        #|  local is_crossing = highway and highway == "crossing"
        #|
        #|  local access = find_access_tag(node, profile.access_tags_hierarchy)
        #|  if access and access ~= "" then
        #|    -- access restrictions on crossing nodes are not relevant for
        #|    -- the traffic on the road
        #|    if profile.access_tag_blacklist[access] and not is_crossing then
        #|      result.barrier = true
        #|    end
        #|  else
        #|    local barrier = node:get_value_by_key("barrier")
        #|    if barrier and "" ~= barrier then
        #|      -- make an exception for fence with sensory=audible/audio (virtual livestock fences)
        #|      local sensory = node:get_value_by_key("sensory")
        #|      local audible_fence = barrier == "fence" and sensory and (sensory == "audible" or sensory == "audio")
        #|
        #|      if profile.barrier_blacklist[barrier] and not audible_fence then
        #|        result.barrier = true
        #|      end
        #|    end
        #|  end
        #|
        #|  if profile.exclude_cargo_bike then
        #|    local cargo_bike = node:get_value_by_key("cargo_bike")
        #|    if cargo_bike and cargo_bike == "no" then
        #|      result.barrier = true
        #|    end
        #|  end
        #|
        #|  -- width
        #|  if profile.width then
        #|    -- From barrier=cycle_barrier or other barriers
        #|    local maxwidth_physical = node:get_value_by_key("maxwidth:physical")
        #|    local maxwidth_physical_meter = maxwidth_physical and Measure.parse_value_meters(maxwidth_physical) or 99
        #|    local opening = node:get_value_by_key("opening")
        #|    local opening_meter = opening and Measure.parse_value_meters(opening) or 99
        #|    local width_meter = math.min(maxwidth_physical_meter, opening_meter)
        #|
        #|    if width_meter and width_meter < profile.width then
        #|      result.barrier = true
        #|    end
        #|  end
        #|
        #|  -- check if node is a traffic light
        #|  result.traffic_lights = TrafficSignal.get_value(node)
        #|end
        #|
        #|function handle_bicycle_tags(profile,way,result,data)
        #|    -- initial routability check, filters out buildings, boundaries, etc
        #|  data.route = way:get_value_by_key("route")
        #|  data.man_made = way:get_value_by_key("man_made")
        #|  data.railway = way:get_value_by_key("railway")
        #|  data.amenity = way:get_value_by_key("amenity")
        #|  data.public_transport = way:get_value_by_key("public_transport")
        #|  data.bridge = way:get_value_by_key("bridge")
        #|
        #|  if (not data.highway or data.highway == '') and
        #|  (not data.route or data.route == '') and
        #|  (not profile.use_public_transport or not data.railway or data.railway=='') and
        #|  (not data.amenity or data.amenity=='') and
        #|  (not data.man_made or data.man_made=='') and
        #|  (not data.public_transport or data.public_transport=='') and
        #|  (not data.bridge or data.bridge=='')
        #|  then
        #|    return false
        #|  end
        #|
        #|  -- access (supports directional tags like vehicle:forward=agricultural)
        #|  data.access = find_access_tag(way, profile.access_tags_hierarchy)
        #|  data.forward_access, data.backward_access =
        #|      Tags.get_forward_backward_by_set(way, data, profile.access_tags_hierarchy)
        #|  data.forward_access = resolve_access(data.forward_access, profile)
        #|  data.backward_access = resolve_access(data.backward_access, profile)
        #|  if (data.access and profile.access_tag_blacklist[data.access])
        #|      or (data.forward_access and data.backward_access
        #|          and profile.access_tag_blacklist[data.forward_access]
        #|          and profile.access_tag_blacklist[data.backward_access]) then
        #|    return false
        #|  end
        #|
        #|  -- other tags
        #|  data.junction = way:get_value_by_key("junction")
        #|  data.maxspeed = Measure.get_max_speed(way:get_value_by_key ("maxspeed")) or 0
        #|  data.maxspeed_forward = Measure.get_max_speed(way:get_value_by_key("maxspeed:forward")) or 0
        #|  data.maxspeed_backward = Measure.get_max_speed(way:get_value_by_key("maxspeed:backward")) or 0
        #|  data.barrier = way:get_value_by_key("barrier")
        #|  data.oneway = way:get_value_by_key("oneway")
        #|  data.oneway_bicycle = way:get_value_by_key("oneway:bicycle")
        #|  local cycleway = way:get_value_by_key("cycleway")
        #|  data.cycleway = cycleway and cycleway or way:get_value_by_key("cycleway:both")
        #|  data.cycleway_left = way:get_value_by_key("cycleway:left")
        #|  data.cycleway_right = way:get_value_by_key("cycleway:right")
        #|  data.duration = way:get_value_by_key("duration")
        #|  data.service = way:get_value_by_key("service")
        #|  data.foot = way:get_value_by_key("foot")
        #|  data.foot_forward = way:get_value_by_key("foot:forward")
        #|  data.foot_backward = way:get_value_by_key("foot:backward")
        #|  data.bicycle = way:get_value_by_key("bicycle")
        #|
        #|  speed_handler(profile,way,result,data)
        #|
        #|  oneway_handler(profile,way,result,data)
        #|
        #|  cycleway_handler(profile,way,result,data)
        #|
        #|  bike_push_handler(profile,way,result,data)
        #|
        #|  -- width should be after bike_push
        #|  width_handler(profile,way,result,data)
        #|
        #|  -- Apply maxspeed to respect legal speed limits when lower than bicycle speed
        #|  -- This ensures bicycles adhere to speed restrictions (e.g., maxspeed=10 in residential areas)
        #|  limit( result, data.maxspeed, data.maxspeed_forward, data.maxspeed_backward )
        #|
        #|  -- not routable if no speed assigned
        #|  -- this avoid assertions in debug builds
        #|  if result.forward_speed <= 0 and result.duration <= 0 then
        #|    result.forward_mode = mode.inaccessible
        #|  end
        #|  if result.backward_speed <= 0 and result.duration <= 0 then
        #|    result.backward_mode = mode.inaccessible
        #|  end
        #|
        #|  safety_handler(profile,way,result,data)
        #|
        #|  -- Apply per-direction access blacklisting for directional tags
        #|  -- (e.g. vehicle:forward=agricultural blocks only the forward direction)
        #|  if data.forward_access and profile.access_tag_blacklist[data.forward_access] then
        #|    result.forward_mode = mode.inaccessible
        #|    result.forward_speed = 0
        #|  end
        #|  if data.backward_access and profile.access_tag_blacklist[data.backward_access] then
        #|    result.backward_mode = mode.inaccessible
        #|    result.backward_speed = 0
        #|  end
        #|end
        #|
        #|-- Block ways where the cycleway is mapped as a separate parallel way.
        #|-- Tags like `cycleway=separate`, `cycleway:both=separate`, or
        #|-- `cycleway:left/right=separate` indicate that the bicycle path is
        #|-- already captured by a distinct OSM way, so routing along this
        #|-- carriageway would duplicate it. Explicit bicycle access tags
        #|-- (e.g. bicycle=yes/permissive/designated/destination) can still override this inference.
        #|local function handle_cycleway_separate(profile, way, result, data)
        #|  local cycleway = data.cycleway or way:get_value_by_key('cycleway')
        #|  local cycleway_both = way:get_value_by_key('cycleway:both')
        #|  local cycleway_left = data.cycleway_left or way:get_value_by_key('cycleway:left')
        #|  local cycleway_right = data.cycleway_right or way:get_value_by_key('cycleway:right')
        #|
        #|  if cycleway ~= 'separate' and cycleway_both ~= 'separate'
        #|      and cycleway_left ~= 'separate' and cycleway_right ~= 'separate' then
        #|    return
        #|  end
        #|
        #|  -- Only an explicit bicycle=yes/permissive/designated/destination tag overrides
        #|  -- the cycleway inference; values resolved through the vehicle or access hierarchy
        #|  -- (e.g. vehicle=yes) are intentionally not sufficient.
        #|  local bicycle_tag = way:get_value_by_key('bicycle')
        #|  local bicycle_override = Set { 'yes', 'permissive', 'designated', 'destination' }
        #|  if bicycle_tag and bicycle_override[bicycle_tag] then
        #|    return
        #|  end
        #|
        #|  result.forward_mode = mode.inaccessible
        #|  result.backward_mode = mode.inaccessible
        #|  return false
        #|end
        #|
        #|function speed_handler(profile,way,result,data)
        #|
        #|  data.way_type_allows_pushing = false
        #|
        #|  -- speed
        #|  local bridge_speed = profile.bridge_speeds[data.bridge]
        #|  if (bridge_speed and bridge_speed > 0) then
        #|    data.highway = data.bridge
        #|    if data.duration and durationIsValid(data.duration) then
        #|      result.duration = math.max( parseDuration(data.duration), 1 )
        #|    end
        #|    result.forward_speed = bridge_speed
        #|    result.backward_speed = bridge_speed
        #|    data.way_type_allows_pushing = true
        #|  elseif profile.route_speeds[data.route] then
        #|    -- ferries (doesn't cover routes tagged using relations)
        #|    result.forward_mode = mode.ferry
        #|    result.backward_mode = mode.ferry
        #|    if data.duration and durationIsValid(data.duration) then
        #|      result.duration = math.max( 1, parseDuration(data.duration) )
        #|    else
        #|       result.forward_speed = profile.route_speeds[data.route]
        #|       result.backward_speed = profile.route_speeds[data.route]
        #|    end
        #|  -- railway platforms (old tagging scheme)
        #|  elseif data.railway and profile.platform_speeds[data.railway] then
        #|    result.forward_speed = profile.platform_speeds[data.railway]
        #|    result.backward_speed = profile.platform_speeds[data.railway]
        #|    data.way_type_allows_pushing = true
        #|  -- public_transport platforms (new tagging platform)
        #|  elseif data.public_transport and profile.platform_speeds[data.public_transport] then
        #|    result.forward_speed = profile.platform_speeds[data.public_transport]
        #|    result.backward_speed = profile.platform_speeds[data.public_transport]
        #|    data.way_type_allows_pushing = true
        #|  -- railways
        #|  elseif profile.use_public_transport and data.railway and profile.railway_speeds[data.railway] and profile.access_tag_whitelist[data.access] then
        #|    result.forward_mode = mode.train
        #|    result.backward_mode = mode.train
        #|    result.forward_speed = profile.railway_speeds[data.railway]
        #|    result.backward_speed = profile.railway_speeds[data.railway]
        #|  elseif data.amenity and profile.amenity_speeds[data.amenity] then
        #|    -- parking areas
        #|    result.forward_speed = profile.amenity_speeds[data.amenity]
        #|    result.backward_speed = profile.amenity_speeds[data.amenity]
        #|    data.way_type_allows_pushing = true
        #|  elseif profile.bicycle_speeds[data.highway] then
        #|    -- regular ways
        #|    result.forward_speed = profile.bicycle_speeds[data.highway]
        #|    result.backward_speed = profile.bicycle_speeds[data.highway]
        #|    data.way_type_allows_pushing = true
        #|  elseif data.access and profile.access_tag_whitelist[data.access]  then
        #|    -- unknown way, but valid access tag
        #|    result.forward_speed = profile.default_speed
        #|    result.backward_speed = profile.default_speed
        #|    data.way_type_allows_pushing = true
        #|  end
        #|end
        #|
        #|function oneway_handler(profile,way,result,data)
        #|  -- oneway
        #|  data.implied_oneway = data.junction == "roundabout" or data.junction == "circular" or data.highway == "motorway"
        #|  data.reverse = false
        #|
        #|  if data.oneway_bicycle == "yes" or data.oneway_bicycle == "1" or data.oneway_bicycle == "true" then
        #|    result.backward_mode = mode.inaccessible
        #|  elseif data.oneway_bicycle == "no" or data.oneway_bicycle == "0" or data.oneway_bicycle == "false" then
        #|   -- prevent other cases
        #|  elseif data.oneway_bicycle == "-1" then
        #|    result.forward_mode = mode.inaccessible
        #|    data.reverse = true
        #|  elseif data.oneway == "yes" or data.oneway == "1" or data.oneway == "true" then
        #|    result.backward_mode = mode.inaccessible
        #|  elseif data.oneway == "no" or data.oneway == "0" or data.oneway == "false" then
        #|    -- prevent other cases
        #|  elseif data.oneway == "-1" then
        #|    result.forward_mode = mode.inaccessible
        #|    data.reverse = true
        #|  elseif data.implied_oneway then
        #|    result.backward_mode = mode.inaccessible
        #|  end
        #|end
        #|
        #|function cycleway_handler(profile,way,result,data)
        #|  -- cycleway
        #|  data.has_cycleway_forward = false
        #|  data.has_cycleway_backward = false
        #|  data.is_twoway = result.forward_mode ~= mode.inaccessible and result.backward_mode ~= mode.inaccessible and not data.implied_oneway
        #|
        #|  -- cycleways on normal roads
        #|  if data.is_twoway then
        #|    if data.cycleway and profile.cycleway_tags[data.cycleway] then
        #|      data.has_cycleway_backward = true
        #|      data.has_cycleway_forward = true
        #|    end
        #|    if (data.cycleway_right and profile.cycleway_tags[data.cycleway_right]) or (data.cycleway_left and profile.opposite_cycleway_tags[data.cycleway_left]) then
        #|      data.has_cycleway_forward = true
        #|    end
        #|    if (data.cycleway_left and profile.cycleway_tags[data.cycleway_left]) or (data.cycleway_right and profile.opposite_cycleway_tags[data.cycleway_right]) then
        #|      data.has_cycleway_backward = true
        #|    end
        #|  else
        #|    local has_twoway_cycleway = (data.cycleway and profile.opposite_cycleway_tags[data.cycleway]) or (data.cycleway_right and profile.opposite_cycleway_tags[data.cycleway_right]) or (data.cycleway_left and profile.opposite_cycleway_tags[data.cycleway_left])
        #|    local has_opposite_cycleway = (data.cycleway_left and profile.opposite_cycleway_tags[data.cycleway_left]) or (data.cycleway_right and profile.opposite_cycleway_tags[data.cycleway_right])
        #|    local has_oneway_cycleway = (data.cycleway and profile.cycleway_tags[data.cycleway]) or (data.cycleway_right and profile.cycleway_tags[data.cycleway_right]) or (data.cycleway_left and profile.cycleway_tags[data.cycleway_left])
        #|
        #|    -- set cycleway even though it is an one-way if opposite is tagged
        #|    if has_twoway_cycleway then
        #|      data.has_cycleway_backward = true
        #|      data.has_cycleway_forward = true
        #|    elseif has_opposite_cycleway then
        #|      if not data.reverse then
        #|        data.has_cycleway_backward = true
        #|      else
        #|        data.has_cycleway_forward = true
        #|      end
        #|    elseif has_oneway_cycleway then
        #|      if not data.reverse then
        #|        data.has_cycleway_forward = true
        #|      else
        #|        data.has_cycleway_backward = true
        #|      end
        #|
        #|    end
        #|  end
        #|
        #|  if data.has_cycleway_backward then
        #|    result.backward_mode = mode.cycling
        #|    result.backward_speed = profile.bicycle_speeds["cycleway"]
        #|  end
        #|
        #|  if data.has_cycleway_forward then
        #|    result.forward_mode = mode.cycling
        #|    result.forward_speed = profile.bicycle_speeds["cycleway"]
        #|  end
        #|end
        #|
        #|function width_handler(profile,way,result,data)
        #|  if profile.exclude_cargo_bike then
        #|    local cargo_bike = way:get_value_by_key("cargo_bike")
        #|    if cargo_bike and cargo_bike == "no" then
        #|      result.forward_mode = mode.inaccessible
        #|      result.backward_mode = mode.inaccessible
        #|    end
        #|  end
        #|
        #|  if profile.width then
        #|    local width = way:get_value_by_key("width")
        #|    if width then
        #|      local width_meter = Measure.parse_value_meters(width)
        #|      if width_meter and width_meter < profile.width then
        #|        result.forward_mode = mode.inaccessible
        #|        result.backward_mode = mode.inaccessible
        #|      end
        #|    end
        #|  end
        #|end
        #|
        #|function bike_push_handler(profile,way,result,data)
        #|  -- pushing bikes - if no other mode found
        #|  if result.forward_mode == mode.inaccessible or result.backward_mode == mode.inaccessible or
        #|    result.forward_speed == -1 or result.backward_speed == -1 then
        #|    if data.foot ~= 'no' then
        #|      local push_forward_speed = nil
        #|      local push_backward_speed = nil
        #|
        #|      if profile.pedestrian_speeds[data.highway] then
        #|        push_forward_speed = profile.pedestrian_speeds[data.highway]
        #|        push_backward_speed = profile.pedestrian_speeds[data.highway]
        #|      elseif data.man_made and profile.man_made_speeds[data.man_made] then
        #|        push_forward_speed = profile.man_made_speeds[data.man_made]
        #|        push_backward_speed = profile.man_made_speeds[data.man_made]
        #|      else
        #|        if data.foot == 'yes' then
        #|          push_forward_speed = profile.walking_speed
        #|          if not data.implied_oneway then
        #|            push_backward_speed = profile.walking_speed
        #|          end
        #|        elseif data.foot_forward == 'yes' then
        #|          push_forward_speed = profile.walking_speed
        #|        elseif data.foot_backward == 'yes' then
        #|          push_backward_speed = profile.walking_speed
        #|        elseif data.way_type_allows_pushing then
        #|          push_forward_speed = profile.walking_speed
        #|          if not data.implied_oneway then
        #|            push_backward_speed = profile.walking_speed
        #|          end
        #|        end
        #|      end
        #|
        #|      if push_forward_speed and (result.forward_mode == mode.inaccessible or result.forward_speed == -1) then
        #|        result.forward_mode = mode.pushing_bike
        #|        result.forward_speed = push_forward_speed
        #|      end
        #|      if push_backward_speed and (result.backward_mode == mode.inaccessible or result.backward_speed == -1)then
        #|        result.backward_mode = mode.pushing_bike
        #|        result.backward_speed = push_backward_speed
        #|      end
        #|
        #|    end
        #|
        #|  end
        #|
        #|  -- dismount
        #|  if data.bicycle == "dismount" then
        #|    result.forward_mode = mode.pushing_bike
        #|    result.backward_mode = mode.pushing_bike
        #|    result.forward_speed = profile.walking_speed
        #|    result.backward_speed = profile.walking_speed
        #|  end
        #|end
        #|
        #|function safety_handler(profile,way,result,data)
        #|  -- convert duration into cyclability
        #|  if profile.properties.weight_name == 'cyclability' then
        #|    local safety_penalty = profile.unsafe_highway_list[data.highway] or 1.
        #|    local is_unsafe = safety_penalty < 1
        #|
        #|    -- primaries that are one ways are probably huge primaries where the lanes need to be separated
        #|    if is_unsafe and data.highway == 'primary' and not data.is_twoway then
        #|      safety_penalty = safety_penalty * 0.5
        #|    end
        #|    if is_unsafe and data.highway == 'secondary' and not data.is_twoway then
        #|      safety_penalty = safety_penalty * 0.6
        #|    end
        #|
        #|    local forward_is_unsafe = is_unsafe and not data.has_cycleway_forward
        #|    local backward_is_unsafe = is_unsafe and not data.has_cycleway_backward
        #|    local is_undesireable = data.highway == "service" and profile.service_penalties[data.service]
        #|    local forward_penalty = 1.
        #|    local backward_penalty = 1.
        #|    if forward_is_unsafe then
        #|      forward_penalty = math.min(forward_penalty, safety_penalty)
        #|    end
        #|    if backward_is_unsafe then
        #|       backward_penalty = math.min(backward_penalty, safety_penalty)
        #|    end
        #|
        #|    if is_undesireable then
        #|       forward_penalty = math.min(forward_penalty, profile.service_penalties[data.service])
        #|       backward_penalty = math.min(backward_penalty, profile.service_penalties[data.service])
        #|    end
        #|
        #|    if result.forward_speed > 0 then
        #|      -- convert from km/h to m/s
        #|      result.forward_rate = result.forward_speed / 3.6 * forward_penalty
        #|    end
        #|    if result.backward_speed > 0 then
        #|      -- convert from km/h to m/s
        #|      result.backward_rate = result.backward_speed / 3.6 * backward_penalty
        #|    end
        #|    if result.duration > 0 then
        #|      result.weight = result.duration / forward_penalty
        #|    end
        #|  end
        #|end
        #|
        #|
        #|
        #|function process_way(profile, way, result)
        #|  -- the initial filtering of ways based on presence of tags
        #|  -- affects processing times significantly, because all ways
        #|  -- have to be checked.
        #|  -- to increase performance, prefetching and initial tag check
        #|  -- is done directly instead of via a handler.
        #|
        #|  -- in general we should try to abort as soon as
        #|  -- possible if the way is not routable, to avoid doing
        #|  -- unnecessary work. this implies we should check things that
        #|  -- commonly forbids access early, and handle edge cases later.
        #|
        #|  -- data table for storing intermediate values during processing
        #|
        #|  local data = {
        #|    -- prefetch tags
        #|    highway = way:get_value_by_key('highway'),
        #|
        #|    route = nil,
        #|    man_made = nil,
        #|    railway = nil,
        #|    amenity = nil,
        #|    public_transport = nil,
        #|    bridge = nil,
        #|
        #|    access = nil,
        #|
        #|    junction = nil,
        #|    maxspeed = nil,
        #|    maxspeed_forward = nil,
        #|    maxspeed_backward = nil,
        #|    barrier = nil,
        #|    oneway = nil,
        #|    oneway_bicycle = nil,
        #|    cycleway = nil,
        #|    cycleway_left = nil,
        #|    cycleway_right = nil,
        #|    duration = nil,
        #|    service = nil,
        #|    foot = nil,
        #|    foot_forward = nil,
        #|    foot_backward = nil,
        #|    bicycle = nil,
        #|
        #|    way_type_allows_pushing = false,
        #|    has_cycleway_forward = false,
        #|    has_cycleway_backward = false,
        #|    is_twoway = true,
        #|    reverse = false,
        #|    implied_oneway = false
        #|  }
        #|
        #|  local handlers = Sequence {
        #|    -- set the default mode for this profile. if can be changed later
        #|    -- in case it turns we're e.g. on a ferry
        #|    WayHandlers.default_mode,
        #|
        #|    -- check various tags that could indicate that the way is not
        #|    -- routable. this includes things like status=impassable,
        #|    -- toll=yes and oneway=reversible
        #|    WayHandlers.blocked_ways,
        #|
        #|    -- our main handler
        #|    handle_bicycle_tags,
        #|
        #|    -- block ways whose cycleway is separately mapped (cycleway:*=separate),
        #|    -- unless bicycle access is explicitly whitelisted
        #|    handle_cycleway_separate,
        #|
        #|    -- compute speed taking into account way type, maxspeed tags, etc.
        #|    WayHandlers.surface,
        #|
        #|    -- apply vehicle-specific maximum speed cap (e.g., 21 km/h for recreational bikers)
        #|    WayHandlers.vehicle_speed_cap,
        #|
        #|    -- handle turn lanes and road classification, used for guidance
        #|    WayHandlers.classification,
        #|
        #|    -- handle allowed start/end modes
        #|    WayHandlers.startpoint,
        #|
        #|    -- handle roundabouts
        #|    WayHandlers.roundabouts,
        #|
        #|    -- set name, ref and pronunciation
        #|    WayHandlers.names,
        #|
        #|    -- set classes
        #|    WayHandlers.classes,
        #|
        #|    -- set weight properties of the way
        #|    WayHandlers.weights
        #|  }
        #|
        #|  WayHandlers.run(profile, way, result, data, handlers)
        #|end
        #|
        #|function process_turn(profile, turn)
        #|  -- compute turn penalty as angle^2, with a left/right bias
        #|  local normalized_angle = turn.angle / 90.0
        #|  if normalized_angle >= 0.0 then
        #|    turn.duration = normalized_angle * normalized_angle * profile.turn_penalty / profile.turn_bias
        #|  else
        #|    turn.duration = normalized_angle * normalized_angle * profile.turn_penalty * profile.turn_bias
        #|  end
        #|
        #|  if turn.is_u_turn then
        #|    turn.duration = turn.duration + profile.properties.u_turn_penalty
        #|  end
        #|
        #|  if turn.has_traffic_light then
        #|     turn.duration = turn.duration + profile.properties.traffic_signal_penalty
        #|  end
        #|  if profile.properties.weight_name == 'cyclability' then
        #|    turn.weight = turn.duration
        #|  end
        #|  if turn.source_mode == mode.cycling and turn.target_mode ~= mode.cycling then
        #|    turn.weight = turn.weight + profile.properties.mode_change_penalty
        #|  end
        #|end
        #|
        #|return {
        #|  setup = setup,
        #|  process_way = process_way,
        #|  process_node = process_node,
        #|  process_turn = process_turn
        #|}
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/car.lua",
      (
        #|-- Car profile
        #|
        #|api_version = 4
        #|
        #|Set = require('lib/set')
        #|Sequence = require('lib/sequence')
        #|Handlers = require("lib/way_handlers")
        #|Relations = require("lib/relations")
        #|Obstacles = require("lib/obstacles")
        #|find_access_tag = require("lib/access").find_access_tag
        #|resolve_access = require("lib/access").resolve_access
        #|limit = require("lib/maxspeed").limit
        #|Utils = require("lib/utils")
        #|Measure = require("lib/measure")
        #|
        #|function setup()
        #|  return {
        #|    properties = {
        #|      max_speed_for_map_matching      = 180/3.6, -- 180kmph -> m/s
        #|      -- For routing based on duration, but weighted for preferring certain roads
        #|      weight_name                     = 'routability',
        #|      -- For shortest duration without penalties for accessibility
        #|      -- weight_name                     = 'duration',
        #|      -- For shortest distance without penalties for accessibility
        #|      -- weight_name                     = 'distance',
        #|      process_call_tagless_node      = false,
        #|      u_turn_penalty                 = 20,
        #|      continue_straight_at_waypoint  = true,
        #|      use_turn_restrictions          = true,
        #|      -- left_hand_driving is deliberately unset. Setting it either way forces
        #|      -- that side on every way the OSM tags and location data leave open;
        #|      -- leaving it unset lets the driving side index answer per way.
        #|    },
        #|
        #|    default_mode              = mode.driving,
        #|    default_speed             = 10,
        #|    oneway_handling           = true,
        #|    side_road_multiplier      = 0.8,
        #|    turn_penalty              = 7.5,
        #|    speed_reduction           = 0.8,
        #|    turn_bias                 = 1.075,
        #|    -- Seconds added to a turn that crosses oncoming traffic: a left turn where
        #|    -- traffic drives on the right, a right turn where it drives on the left.
        #|    -- Set to 0 to cost turns purely by turn_bias.
        #|    oncoming_turn_penalty     = 2.0,
        #|    cardinal_directions       = false,
        #|
        #|    -- Penalty multiplier for roads with no lane markings (lane_markings=no)
        #|    -- Applied to bidirectional roads to prefer roads with clear lane markings
        #|    lane_markings_penalty     = 0.75,
        #|
        #|    -- Penalty multiplier for the disadvantaged direction on ways tagged 'priority=forward'/'priority=backward'.
        #|    -- Applies to the per-direction rate (speed). A value < 1 reduces the disadvantaged
        #|    -- direction's rate which increases its routing weight (weight ≈ duration / rate).
        #|    -- This is applied to any way with a 'priority' tag; add an explicit width/lanes
        #|    -- guard if the penalty should only target narrow or single-lane roads.
        #|    priority_penalty          = 0.7,
        #|
        #|    -- Size of the vehicle, to be limited by physical restriction of the way
        #|    vehicle_height = 2.0, -- in meters, 2.0m is the height slightly above biggest SUVs
        #|    vehicle_width = 1.9, -- in meters, ways with narrow tag are considered narrower than 2.2m
        #|
        #|    -- Size of the vehicle, to be limited mostly by legal restriction of the way
        #|    vehicle_length = 4.8, -- in meters, 4.8m is the length of large or family car
        #|    vehicle_weight = 2000, -- in kilograms
        #|
        #|    -- Optional: upper limit for all speeds (e.g., 87 for trucks)
        #|    -- When set, no derived speed will exceed this value
        #|    -- When nil (default), no additional capping is applied
        #|    vehicle_max_speed = nil, -- in km/h
        #|
        #|    -- a list of suffixes to suppress in name change instructions. The suffixes also include common substrings of each other
        #|    suffix_list = {
        #|      'N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW', 'North', 'South', 'West', 'East', 'Nor', 'Sou', 'We', 'Ea'
        #|    },
        #|
        #|    barrier_whitelist = Set {
        #|      'cattle_grid',
        #|      'border_control',
        #|      'toll_booth',
        #|      'sally_port',
        #|      'no',
        #|      'entrance',
        #|      'height_restrictor',
        #|      'arch'
        #|    },
        #|
        #|    access_tag_whitelist = Set {
        #|      'yes',
        #|      'motorcar',
        #|      'motor_vehicle',
        #|      'vehicle',
        #|      'permissive',
        #|      'designated',
        #|      'hov'
        #|    },
        #|
        #|    access_tag_blacklist = Set {
        #|      'no',
        #|      'agricultural',
        #|      'forestry',
        #|      'emergency',
        #|      'psv',
        #|      'taxi', -- sub class of psv
        #|      'share_taxi', -- sub class of psv
        #|      'minibus', -- sub class of psv
        #|      'bus', -- sub class of psv
        #|      'foot',
        #|      'emergency_vehicle',
        #|      'restricted',
        #|      'military',
        #|      'official',
        #|      'customers',
        #|      'private',
        #|      'delivery',
        #|      'destination',
        #|      'permit',
        #|      'residents'
        #|    },
        #|
        #|    -- tags disallow access to in combination with highway=service
        #|    service_access_tag_blacklist = Set {
        #|        'private'
        #|    },
        #|
        #|    restricted_access_tag_list = Set {
        #|      'private',
        #|      'delivery',
        #|      'destination',
        #|      'customers',
        #|      'permit',
        #|      'residents',
        #|      'unknown',
        #|    },
        #|
        #|    access_tags_hierarchy = Sequence {
        #|      'motorcar',
        #|      'motor_vehicle',
        #|      'vehicle',
        #|      'access'
        #|    },
        #|
        #|    service_tag_forbidden = Set {
        #|      'emergency_access'
        #|    },
        #|
        #|    restrictions = Sequence {
        #|      'motorcar',
        #|      'motor_vehicle',
        #|      'vehicle'
        #|    },
        #|
        #|    classes = Sequence {
        #|        'toll', 'motorway', 'ferry', 'restricted', 'tunnel'
        #|    },
        #|
        #|    -- classes to support for exclude flags
        #|    excludable = Sequence {
        #|        Set {'toll'},
        #|        Set {'motorway'},
        #|        Set {'ferry'}
        #|    },
        #|
        #|    avoid = Set {
        #|      'area',
        #|      -- 'toll',    -- uncomment this to avoid tolls
        #|      'reversible',
        #|      'impassable',
        #|      'hov_lanes',
        #|      'steps',
        #|      'construction',
        #|      'proposed'
        #|    },
        #|
        #|    speeds = Sequence {
        #|      highway = {
        #|        motorway        = 90,
        #|        motorway_link   = 45,
        #|        trunk           = 85,
        #|        trunk_link      = 40,
        #|        primary         = 65,
        #|        primary_link    = 30,
        #|        secondary       = 55,
        #|        secondary_link  = 25,
        #|        tertiary        = 40,
        #|        tertiary_link   = 20,
        #|        unclassified    = 25,
        #|        residential     = 25,
        #|        living_street   = 10,
        #|        service         = 15,
        #|        -- winter highway types (OSM highway=winter_road / highway=ice_road)
        #|        winter_road     = 20,
        #|        ice_road        = 15
        #|      }
        #|    },
        #|
        #|    service_penalties = {
        #|      alley             = 0.5,
        #|      parking           = 0.5,
        #|      parking_aisle     = 0.5,
        #|      driveway          = 0.5,
        #|      ["drive-through"] = 0.5,
        #|      ["drive-thru"] = 0.5
        #|    },
        #|
        #|    barrier_penalties = {
        #|      gate      = 60,
        #|      lift_gate = 60,
        #|    },
        #|
        #|    restricted_highway_whitelist = Set {
        #|      'motorway',
        #|      'motorway_link',
        #|      'trunk',
        #|      'trunk_link',
        #|      'primary',
        #|      'primary_link',
        #|      'secondary',
        #|      'secondary_link',
        #|      'tertiary',
        #|      'tertiary_link',
        #|      'residential',
        #|      'living_street',
        #|      'unclassified',
        #|      'service',
        #|      'winter_road',
        #|      'ice_road'
        #|    },
        #|
        #|    construction_whitelist = Set {
        #|      'no',
        #|      'widening',
        #|      'minor',
        #|    },
        #|
        #|    route_speeds = {
        #|      ferry = 5,
        #|      shuttle_train = 10
        #|    },
        #|
        #|    bridge_speeds = {
        #|      movable = 5
        #|    },
        #|
        #|    -- surface/trackype/smoothness
        #|    -- values were estimated from looking at the photos at the relevant wiki pages
        #|
        #|    -- max speed for surfaces
        #|    surface_speeds = {
        #|      asphalt = nil,    -- nil mean no limit. removing the line has the same effect
        #|      concrete = nil,
        #|      ["concrete:plates"] = nil,
        #|      ["concrete:lanes"] = nil,
        #|      paved = nil,
        #|
        #|      cement = 80,
        #|      compacted = 80,
        #|      fine_gravel = 80,
        #|
        #|      paving_stones = 60,
        #|      metal = 60,
        #|      bricks = 60,
        #|
        #|      grass = 40,
        #|      wood = 40,
        #|      sett = 40,
        #|      grass_paver = 40,
        #|      gravel = 40,
        #|      unpaved = 40,
        #|      ground = 40,
        #|      dirt = 40,
        #|      pebblestone = 40,
        #|      tartan = 40,
        #|
        #|      cobblestone = 30,
        #|      clay = 30,
        #|
        #|      earth = 20,
        #|      stone = 20,
        #|      rocky = 20,
        #|      sand = 20,
        #|
        #|      laterite = 15,
        #|
        #|      mud = 10,
        #|
        #|      -- winter surfaces (OSM surface=ice / surface=snow)
        #|      ice  = 20,
        #|      snow = 30
        #|    },
        #|
        #|    -- max speed for tracktypes
        #|    tracktype_speeds = {
        #|      grade1 =  60,
        #|      grade2 =  40,
        #|      grade3 =  30,
        #|      grade4 =  25,
        #|      grade5 =  20
        #|    },
        #|
        #|    -- max speed for smoothnesses
        #|    smoothness_speeds = {
        #|      intermediate    =  80,
        #|      bad             =  40,
        #|      very_bad        =  20,
        #|      horrible        =  10,
        #|      very_horrible   =  5,
        #|      impassable      =  0
        #|    },
        #|
        #|    -- http://wiki.openstreetmap.org/wiki/Speed_limits
        #|    maxspeed_table_default = {
        #|      urban = 50,
        #|      rural = 90,
        #|      trunk = 110,
        #|      motorway = 130
        #|    },
        #|
        #|    -- List only exceptions
        #|    maxspeed_table = {
        #|      ["at:rural"] = 100,
        #|      ["at:trunk"] = 100,
        #|      ["ar:urban"] = 40,
        #|      ["ar:rural"] = 110,      
        #|      ["be:motorway"] = 120,
        #|      ["be-bru:rural"] = 70,
        #|      ["be-bru:urban"] = 30,
        #|      ["be-vlg:rural"] = 70,
        #|      ["bg:motorway"] = 140,
        #|      ["by:urban"] = 60,
        #|      ["by:motorway"] = 110,
        #|      ["ca-on:rural"] = 80,
        #|      ["ch:rural"] = 80,
        #|      ["ch:trunk"] = 100,
        #|      ["ch:motorway"] = 120,
        #|      ["de:living_street"] = 7,
        #|      ["de:rural"] = 100,
        #|      ["de:motorway"] = 0,
        #|      ["dk:rural"] = 80,
        #|      ["es:trunk"] = 90,
        #|      ["fr:rural"] = 80,
        #|      ["gb:nsl_single"] = (60*1609)/1000,
        #|      ["gb:nsl_dual"] = (70*1609)/1000,
        #|      ["gb:motorway"] = (70*1609)/1000,
        #|      ["lv:living_street"] = 20,
        #|      ["nl:rural"] = 80,
        #|      ["nl:trunk"] = 100,
        #|      ['no:rural'] = 80,
        #|      ['no:motorway'] = 110,
        #|      ['ph:urban'] = 40,
        #|      ['ph:rural'] = 80,
        #|      ['ph:motorway'] = 100,
        #|      ['pl:rural'] = 100,
        #|      ['pl:expressway'] = 120,
        #|      ['pl:motorway'] = 140,
        #|      ["ro:trunk"] = 100,
        #|      ["ru:living_street"] = 20,
        #|      ["ru:urban"] = 60,
        #|      ["ru:motorway"] = 110,
        #|      ["uk:nsl_single"] = (60*1609)/1000,
        #|      ["uk:nsl_dual"] = (70*1609)/1000,
        #|      ["uk:motorway"] = (70*1609)/1000,
        #|      ['za:urban'] = 60,
        #|      ['za:rural'] = 100,
        #|      ["none"] = 140
        #|    },
        #|
        #|    relation_types = Sequence {
        #|      "route"
        #|    },
        #|
        #|    -- classify highway tags when necessary for turn weights
        #|    highway_turn_classification = {
        #|    },
        #|
        #|    -- classify access tags when necessary for turn weights
        #|    access_turn_classification = {
        #|    }
        #|  }
        #|end
        #|
        #|function process_node(profile, node, result, relations)
        #|  -- parse access and barrier tags
        #|  local access = resolve_access(find_access_tag(node, profile.access_tags_hierarchy), profile)
        #|  if access then
        #|    if profile.access_tag_blacklist[access] and not profile.restricted_access_tag_list[access] then
        #|      obstacle_map:add(node, Obstacle.new(obstacle_type.barrier))
        #|    end
        #|  else
        #|    local barrier = node:get_value_by_key("barrier")
        #|    if barrier then
        #|      --  check height restriction barriers
        #|      local restricted_by_height = false
        #|      if barrier == 'height_restrictor' then
        #|         local maxheight = Measure.get_max_height(node:get_value_by_key("maxheight"), node)
        #|         restricted_by_height = maxheight and maxheight < profile.vehicle_height
        #|      end
        #|
        #|      --  make an exception for rising bollard barriers
        #|      local bollard = node:get_value_by_key("bollard")
        #|      local rising_bollard = bollard and "rising" == bollard
        #|
        #|      -- make an exception for lowered/flat barrier=kerb
        #|      -- and incorrect tagging of highway crossing kerb as highway barrier
        #|      local kerb = node:get_value_by_key("kerb")
        #|      local highway = node:get_value_by_key("highway")
        #|      local flat_kerb = kerb and ("lowered" == kerb or "flush" == kerb)
        #|      local highway_crossing_kerb = barrier == "kerb" and highway and highway == "crossing"
        #|
        #|      -- make an exception for fence with sensory=audible/audio (virtual livestock fences)
        #|      local sensory = node:get_value_by_key("sensory")
        #|      local audible_fence = barrier == "fence" and sensory and (sensory == "audible" or sensory == "audio")
        #|
        #|      -- check if barrier has a configurable penalty (e.g., gates)
        #|      local barrier_penalty = profile.barrier_penalties[barrier]
        #|
        #|      if not profile.barrier_whitelist[barrier]
        #|                and not rising_bollard
        #|                and not flat_kerb
        #|                and not highway_crossing_kerb
        #|                and not audible_fence
        #|                and not barrier_penalty
        #|                or restricted_by_height then
        #|        obstacle_map:add(node, Obstacle.new(obstacle_type.barrier))
        #|      end
        #|
        #|      -- apply configurable penalty to gates/lift_gates
        #|      if barrier_penalty then
        #|        obstacle_map:add(node, Obstacle.new(obstacle_type.gate,
        #|                                            obstacle_direction.both, barrier_penalty, 0))
        #|      end
        #|    end
        #|  end
        #|
        #|  Obstacles.process_node(profile, node)
        #|end
        #|
        #|function process_way(profile, way, result, relations)
        #|  -- the intial filtering of ways based on presence of tags
        #|  -- affects processing times significantly, because all ways
        #|  -- have to be checked.
        #|  -- to increase performance, prefetching and intial tag check
        #|  -- is done in directly instead of via a handler.
        #|
        #|  -- in general we should  try to abort as soon as
        #|  -- possible if the way is not routable, to avoid doing
        #|  -- unnecessary work. this implies we should check things that
        #|  -- commonly forbids access early, and handle edge cases later.
        #|
        #|  -- data table for storing intermediate values during processing
        #|  local data = {
        #|    -- prefetch tags
        #|    highway = way:get_value_by_key('highway'),
        #|    bridge = way:get_value_by_key('bridge'),
        #|    route = way:get_value_by_key('route')
        #|  }
        #|
        #|  -- perform an quick initial check and abort if the way is
        #|  -- obviously not routable.
        #|  -- highway or route tags must be in data table, bridge is optional
        #|  if (not data.highway or data.highway == '') and
        #|  (not data.route or data.route == '')
        #|  then
        #|    return
        #|  end
        #|
        #|  handlers = Sequence {
        #|    -- set the default mode for this profile. if can be changed later
        #|    -- in case it turns we're e.g. on a ferry
        #|    WayHandlers.default_mode,
        #|
        #|    -- check various tags that could indicate that the way is not
        #|    -- routable. this includes things like status=impassable,
        #|    -- toll=yes and oneway=reversible
        #|    WayHandlers.blocked_ways,
        #|    WayHandlers.avoid_ways,
        #|    WayHandlers.handle_height,
        #|    WayHandlers.handle_width,
        #|    WayHandlers.handle_length,
        #|    WayHandlers.handle_weight,
        #|
        #|    -- determine access status by checking our hierarchy of
        #|    -- access tags, e.g: motorcar, motor_vehicle, vehicle
        #|    WayHandlers.access,
        #|
        #|    -- check whether forward/backward directions are routable
        #|    WayHandlers.oneway,
        #|
        #|    -- check a road's destination
        #|    WayHandlers.destinations,
        #|
        #|    -- check whether we're using a special transport mode
        #|    WayHandlers.ferries,
        #|    WayHandlers.movables,
        #|
        #|    -- handle service road restrictions
        #|    WayHandlers.service,
        #|
        #|    -- handle hov
        #|    WayHandlers.hov,
        #|
        #|    -- compute speed taking into account way type, maxspeed tags, etc.
        #|    WayHandlers.speed,
        #|    WayHandlers.maxspeed,
        #|    WayHandlers.surface,
        #|
        #|    -- apply vehicle-specific maximum speed cap before calculating rates
        #|    WayHandlers.vehicle_speed_cap,
        #|
        #|    WayHandlers.penalties,
        #|
        #|    -- compute class labels
        #|    WayHandlers.classes,
        #|
        #|    -- handle turn lanes and road classification, used for guidance
        #|    WayHandlers.turn_lanes,
        #|    WayHandlers.classification,
        #|
        #|    -- handle various other flags
        #|    WayHandlers.roundabouts,
        #|    WayHandlers.startpoint,
        #|    WayHandlers.driving_side,
        #|
        #|    -- set name, ref and pronunciation
        #|    WayHandlers.names,
        #|
        #|    -- set weight properties of the way
        #|    WayHandlers.weights,
        #|
        #|    -- set classification of ways relevant for turns
        #|    WayHandlers.way_classification_for_turn
        #|  }
        #|
        #|  WayHandlers.run(profile, way, result, data, handlers, relations)
        #|
        #|  if profile.cardinal_directions then
        #|      Relations.process_way_refs(way, relations, result)
        #|  end
        #|end
        #|
        #|function process_turn(profile, turn)
        #|  -- Use a sigmoid function to return a penalty that maxes out at turn_penalty
        #|  -- over the space of 0-180 degrees.  Values here were chosen by fitting
        #|  -- the function to some turn penalty samples from real driving.
        #|  local turn_penalty = profile.turn_penalty
        #|  local turn_bias = turn.is_left_hand_driving and 1. / profile.turn_bias or profile.turn_bias
        #|
        #|  for _, obs in pairs(obstacle_map:get(turn.from, turn.via)) do
        #|    -- disregard a minor stop if entering by the major road
        #|    -- rationale: if a stop sign is tagged at the center of the intersection with stop=minor
        #|    -- it should only penalize the minor roads entering the intersection
        #|    if obs.type == obstacle_type.stop_minor and not Obstacles.entering_by_minor_road(turn) then
        #|        goto skip
        #|    end
        #|    -- heuristic to infer the direction of a stop without an explicit direction tag
        #|    -- rationale: a stop sign should not be placed farther than 20m from the intersection
        #|    if turn.number_of_roads == 2
        #|        and obs.type == obstacle_type.stop
        #|        and obs.direction == obstacle_direction.none
        #|        and turn.source_road.distance < 20
        #|        and turn.target_road.distance > 20 then
        #|            goto skip
        #|    end
        #|    turn.duration = turn.duration + obs.duration
        #|    ::skip::
        #|  end
        #|
        #|  if turn.number_of_roads > 2 or turn.source_mode ~= turn.target_mode or turn.is_u_turn then
        #|    if turn.angle >= 0 then
        #|      turn.duration = turn.duration + turn_penalty / (1 + math.exp( -((13 / turn_bias) *  turn.angle/180 - 6.5*turn_bias)))
        #|    else
        #|      turn.duration = turn.duration + turn_penalty / (1 + math.exp( -((13 * turn_bias) * -turn.angle/180 - 6.5/turn_bias)))
        #|    end
        #|
        #|    -- A turn across oncoming traffic waits for a gap, a turn away from it does
        #|    -- not. turn_bias already leans that way, but it spends itself on the shape
        #|    -- of the sigmoid, so its effect peaks near 90 degrees and fades to almost
        #|    -- nothing at the sharp end, where both branches saturate at turn_penalty.
        #|    -- This term does not fade there.
        #|    --
        #|    -- It only applies where there is oncoming traffic to cross. That means a
        #|    -- real junction, since number_of_roads is also 2 for a mode change or a
        #|    -- compressed obstacle node and charging those would tax every ferry
        #|    -- boarding, and it means neither leg is a roundabout, where traffic runs
        #|    -- one way and going around is a series of turns against nothing. Within a
        #|    -- junction it tapers with the same sigmoid shape as the turn penalty, so a
        #|    -- near-straight manoeuvre pays almost nothing and there is no cliff at the
        #|    -- point where a bend becomes a turn. U-turns are excluded because
        #|    -- u_turn_penalty already pays for crossing traffic through 180 degrees.
        #|    local crosses_oncoming
        #|    if turn.is_left_hand_driving then
        #|      crosses_oncoming = turn.angle > 0
        #|    else
        #|      crosses_oncoming = turn.angle < 0
        #|    end
        #|
        #|    if crosses_oncoming and not turn.is_u_turn and turn.number_of_roads > 2
        #|       and not turn.source_is_roundabout and not turn.target_is_roundabout then
        #|      local sharpness = 1 / (1 + math.exp( -(13 * math.abs(turn.angle)/180 - 3.25)))
        #|      turn.duration = turn.duration + profile.oncoming_turn_penalty * sharpness
        #|    end
        #|
        #|    if turn.is_u_turn then
        #|      turn.duration = turn.duration + profile.properties.u_turn_penalty
        #|    end
        #|  end
        #|
        #|  -- for distance based routing we don't want to have penalties based on turn angle
        #|  if profile.properties.weight_name == 'distance' then
        #|     turn.weight = 0
        #|  else
        #|     turn.weight = turn.duration
        #|  end
        #|
        #|  if profile.properties.weight_name == 'routability' then
        #|      -- penalize turns from non-local access only segments onto local access only tags
        #|      if not turn.source_restricted and turn.target_restricted then
        #|          turn.weight = constants.max_turn_weight
        #|      end
        #|  end
        #|end
        #|
        #|return {
        #|  setup = setup,
        #|  process_way = process_way,
        #|  process_node = process_node,
        #|  process_turn = process_turn
        #|}
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/debug_example.lua",
      (
        #|--
        #|-- Example of how to use debug.lua to debug profiles in a pure lua environment.
        #|-- It makes it easy to manually set tags, run the way processing and check the result.
        #|--
        #|-- To use, make a copy of this file and gitignore your copy. (If you use the name ndebug.lua,
        #|-- it's already gitignored.)
        #|-- 
        #|-- You run your copy via the lua command line:
        #|--    > cd profiles
        #|--    > lua5.1 debug.lua
        #|--
        #|-- You can then modify the input tags and rerun the file to check the output.
        #|--
        #|-- TODO: there are a few helper methods that are implemented in C++, which are currently
        #|-- just mocked as empty methods in LUA. Tag processing that uses these helpers will
        #|-- not yet work correctly in this pure LUA debugging environment.
        #|
        #|
        #|-- for better printing
        #|local pprint = require('lib/pprint')
        #|
        #|-- require the debug tool
        #|local Debug = require('lib/profile_debugger')
        #|
        #|-- load the profile we want to debug
        #|Debug.load_profile('foot') 
        #|
        #|-- define some input tags. they would normally by extracted from OSM data,
        #|-- but here we can set them manually which makes debugging the profile eaiser
        #|
        #|local way = {
        #|  highway = 'primary',
        #|  name = 'Magnolia Boulevard',
        #|  ["access:forward"] = 'no'
        #|}
        #|
        #|-- output will go here
        #|local result = {}
        #|
        #|-- call the way function
        #|Debug.process_way(way,result)
        #|
        #|-- print input and output
        #|pprint(way)
        #|print("=>")
        #|pprint(result)
        #|print("\n")
        #|
        #|-- report what tags where fetched, and how many times 
        #|Debug.report_tag_fetches()
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/debug_way.lua",
      (
        #|--
        #|-- Fetch a way from the OpenStreetMap API and run the given profile over it.
        #|--
        #|-- You'll need to install xml2lua first (may require admin privileges):
        #|--    > luarocks install xml2lua
        #|--
        #|-- You may also need to install luasec and luasocket if you don't have them already.
        #|--
        #|-- Then to test way 2606296 using the foot profile:
        #|--    > lua debug_way.lua foot 2606296
        #|--
        #|
        #|-- initialise libraries
        #|local pprint = require('lib/pprint')
        #|local Debug = require('lib/profile_debugger')
        #|local xml2lua = require('xml2lua')
        #|local handler = require('xmlhandler.tree')
        #|local https = require('ssl.https')
        #|
        #|-- load the profile
        #|Debug.load_profile(arg[1])
        #|
        #|-- load way from the OSM API
        #|local url = 'https://api.openstreetmap.org/api/0.6/way/'..arg[2]
        #|local body, statusCode, headers, statusText = https.request(url)
        #|
        #|-- parse way tags
        #|local parser = xml2lua.parser(handler)
        #|parser:parse(body)
        #|
        #|-- convert XML-flavoured table to a simple k/v table
        #|local way = {}
        #|for i, p in pairs(handler.root.osm.way.tag) do
        #|  way[p._attr.k] = p._attr.v
        #|end
        #|
        #|-- call the way function
        #|local result = {}
        #|Debug.process_way(way,result)
        #|
        #|-- print input and output
        #|pprint(way)
        #|print("=>")
        #|pprint(result)
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/examples/postgis.lua",
      (
        #|
        #|-- This example shows how to query external data stored in PostGIS when processing ways.
        #|
        #|-- This profile assumes that OSM data has been imported to PostGIS using imposm to a db
        #|-- with the name 'imposm', the default user and no password. It assumes  areas with
        #|-- landusage=* was imported to the table osm_landusages, containting the columns type and area.
        #|-- Seee http://imposm.org/ for more info on imposm.
        #|-- Other tools for importing OSM data to PostGIS include osm2pgsql and osmosis.
        #|
        #|-- It uses the PostGIS function ST_DWithin() to find areas tagged with landuse=industrial
        #|-- that are within 100 meters of the way.
        #|-- It then slows down the routing depending on the number and size of the industrial area.
        #|
        #|-- The end result is that routes will tend to avoid industrial area. Passing through
        #|-- industrial areas is still possible, it's just slower, and thus avoided if a reasonable
        #|-- alternative is found.
        #|
        #|-- We use the osm id as the key when querying PostGIS. Be sure to add an index to the colunn
        #|-- containing the osm id (osm_id in this case), otherwise you will suffer form very
        #|-- bad performance. You should also have spatial indexes on the relevant gemoetry columns.
        #|
        #|-- More info about using SQL form LUA can be found at http://www.keplerproject.org/luasql/
        #|
        #|-- Happy routing!
        #|
        #|
        #|-- Open PostGIS connection
        #|lua_sql = require "luasql.postgres"           -- we will connect to a postgresql database
        #|sql_env = assert( lua_sql.postgres() )
        #|sql_con = assert( sql_env:connect("imposm") ) -- you can add db user/password here if needed
        #|print("PostGIS connection opened")
        #|
        #|-- these settings are read directly by osrm
        #|take_minimum_of_speeds   = true
        #|obey_oneway             = true
        #|use_restrictions         = true
        #|ignore_areas             = true  -- future feature
        #|traffic_signal_penalty   = 7      -- seconds
        #|
        #|-- nodes processing, called from OSRM
        #|function node_function(node)
        #|  return 1
        #|end
        #|
        #|-- ways processing, called from OSRM
        #|function way_function (way, result)
        #|  -- only route on ways with highway=*
        #|  local highway = way.tags:Find("highway")
        #|  if (not highway or highway=='') then
        #|    return 0
        #|  end
        #|
        #|  -- Query PostGIS for industrial areas close to the way, then group by way and sum the areas.
        #|  -- We take the square root of the area to get a estimate of the length of the side of the area, 
        #|  -- and thus a rough guess of how far we might be travelling along the area. 
        #|
        #|  local sql_query = " " ..
        #|    "SELECT SUM(SQRT(area.area)) AS val " ..
        #|    "FROM osm_ways way " ..
        #|    "LEFT JOIN osm_landusages area ON ST_DWithin(way.geometry, area.geometry, 100) " ..
        #|    "WHERE area.type IN ('industrial') AND way.osm_id=" .. way:id() .. " " ..
        #|    "GROUP BY way.id"
        #|
        #|  local cursor = assert( sql_con:execute(sql_query) )   -- execute querty
        #|  local row = cursor:fetch( {}, "a" )                   -- fetch first (and only) row
        #|  result.forward_speed = 20.0                           -- default speed
        #|  result.forward_mode = 1
        #|  if row then
        #|    local val = tonumber(row.val)                       -- read 'val' from row
        #|    if val > 10 then
        #|      -- reduce speed by amount of industry close by
        #|      result.forward_speed = way.forward_speed / math.log10( val )
        #|    end
        #|  end
        #|  cursor:close()                                        -- done with this query
        #|
        #|  -- set other required info for this way
        #|  result.name = way.get_value_by_key("name")
        #|  return 1
        #|end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/foot.lua",
      (
        #|-- Foot profile
        #|
        #|api_version = 4
        #|
        #|Set = require('lib/set')
        #|Sequence = require('lib/sequence')
        #|Handlers = require("lib/way_handlers")
        #|find_access_tag = require("lib/access").find_access_tag
        #|
        #|-- Walking paths across the interior of open areas such as plazas and squares.
        #|-- Off by default: it makes extraction slower and the generated ways are
        #|-- synthetic, so it is opted into rather than assumed. Set this to true, or set
        #|-- the global before requiring this profile the way profiles/foot_area.lua does.
        #|-- See docs/areas.md.
        #|local enable_area_meshing = enable_area_meshing or false
        #|
        #|-- How much of a plaza's outline is shape and how much is drawing. A vertex whose
        #|-- triangle with its two neighbours covers less than this many square metres is
        #|-- dropped at extraction, by Visvalingam-Whyatt. An OSM plaza is drawn to be looked
        #|-- at -- Ile-de-France has one with a node every 30 cm -- and every vertex is paid
        #|-- for again on each query that snaps into the area. Entry points are never dropped.
        #|-- Set to 0 to keep the outline exactly as drawn. See docs/areas.md.
        #|local area_simplify_threshold = area_simplify_threshold or 1.0
        #|
        #|function setup()
        #|  local walking_speed = 5
        #|
        #|  if enable_area_meshing then
        #|    area_manager:init('visgraph+dijkstra')
        #|  end
        #|
        #|  return {
        #|    properties = {
        #|      weight_name                   = 'duration',
        #|      max_speed_for_map_matching    = 40/3.6, -- kmph -> m/s
        #|      call_tagless_node_function    = false,
        #|      traffic_signal_penalty        = 2,
        #|      u_turn_penalty                = 2,
        #|      continue_straight_at_waypoint = false,
        #|      use_turn_restrictions         = false,
        #|      -- preserve short road crossings for pedestrian safety analysis
        #|      max_collapse_distance         = 10,
        #|      area_simplify_threshold       = enable_area_meshing and area_simplify_threshold or 0,
        #|    },
        #|
        #|    default_mode            = mode.walking,
        #|    default_speed           = walking_speed,
        #|    oneway_handling         = 'specific',     -- respect 'oneway:foot' but not 'oneway'
        #|
        #|    barrier_blacklist = Set {
        #|      'yes',
        #|      'wall',
        #|      'fence'
        #|    },
        #|
        #|    access_tag_whitelist = Set {
        #|      'yes',
        #|      'foot',
        #|      'permissive',
        #|      'designated'
        #|    },
        #|
        #|    access_tag_blacklist = Set {
        #|      'no',
        #|      'agricultural',
        #|      'forestry',
        #|      'private',
        #|      'delivery',
        #|      -- When a way is tagged with `foot=use_sidepath` a parallel way suitable
        #|      -- for pedestrians is mapped and must be used instead (by law in some
        #|      -- countries). For purposes of routing pedestrians, this value should be
        #|      -- treated as 'no access for pedestrians'.
        #|      'use_sidepath',
        #|    },
        #|
        #|    restricted_access_tag_list = Set { },
        #|
        #|    restricted_highway_whitelist = Set { },
        #|
        #|    construction_whitelist = Set {},
        #|
        #|    access_tags_hierarchy = Sequence {
        #|      'foot',
        #|      'access'
        #|    },
        #|
        #|    -- tags disallow access to in combination with highway=service
        #|    service_access_tag_blacklist = Set { },
        #|
        #|    restrictions = Sequence {
        #|      'foot'
        #|    },
        #|
        #|    -- list of suffixes to suppress in name change instructions
        #|    suffix_list = Set {
        #|      'N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW', 'North', 'South', 'West', 'East'
        #|    },
        #|
        #|    avoid = Set {
        #|      'impassable',
        #|      'proposed',
        #|      'motorroad'
        #|    },
        #|
        #|    speeds = Sequence {
        #|      highway = {
        #|        primary         = walking_speed,
        #|        primary_link    = walking_speed,
        #|        secondary       = walking_speed,
        #|        secondary_link  = walking_speed,
        #|        tertiary        = walking_speed,
        #|        tertiary_link   = walking_speed,
        #|        unclassified    = walking_speed,
        #|        residential     = walking_speed,
        #|        living_street   = walking_speed,
        #|        service         = walking_speed,
        #|        track           = walking_speed,
        #|        path            = walking_speed,
        #|        steps           = walking_speed,
        #|        pedestrian      = walking_speed,
        #|        platform        = walking_speed,
        #|        footway         = walking_speed,
        #|        pier            = walking_speed,
        #|      },
        #|
        #|      railway = {
        #|        platform        = walking_speed
        #|      },
        #|
        #|      amenity = {
        #|        parking         = walking_speed,
        #|        parking_entrance= walking_speed
        #|      },
        #|
        #|      man_made = {
        #|        pier            = walking_speed
        #|      }
        #|    },
        #|
        #|    route_speeds = {
        #|      ferry = 5
        #|    },
        #|
        #|    bridge_speeds = {
        #|    },
        #|
        #|    surface_speeds = {
        #|      fine_gravel =   walking_speed*0.75,
        #|      gravel =        walking_speed*0.75,
        #|      pebblestone =   walking_speed*0.75,
        #|      mud =           walking_speed*0.5,
        #|      sand =          walking_speed*0.5
        #|    },
        #|
        #|    tracktype_speeds = {
        #|    },
        #|
        #|    smoothness_speeds = {
        #|    }
        #|  }
        #|end
        #|
        #|function process_node(profile, node, result, relations)
        #|  -- parse access and barrier tags
        #|  local access = find_access_tag(node, profile.access_tags_hierarchy)
        #|  if access then
        #|    if profile.access_tag_blacklist[access] then
        #|      result.barrier = true
        #|    end
        #|  else
        #|    local barrier = node:get_value_by_key("barrier")
        #|    if barrier then
        #|      --  make an exception for rising bollard barriers
        #|      local bollard = node:get_value_by_key("bollard")
        #|      local rising_bollard = bollard and "rising" == bollard
        #|
        #|      -- make an exception for fence with sensory=audible/audio (virtual livestock fences)
        #|      local sensory = node:get_value_by_key("sensory")
        #|      local audible_fence = barrier == "fence" and sensory and (sensory == "audible" or sensory == "audio")
        #|
        #|      if profile.barrier_blacklist[barrier] and not rising_bollard and not audible_fence then
        #|        result.barrier = true
        #|      end
        #|    end
        #|  end
        #|
        #|  -- check if node is a traffic light
        #|  local tag = node:get_value_by_key("highway")
        #|  if "traffic_signals" == tag then
        #|    -- Direction should only apply to vehicles
        #|    result.traffic_lights = true
        #|  end
        #|end
        #|
        #|-- Block ways where the sidewalk is mapped as a separate parallel way.
        #|-- Tags like `sidewalk=separate`, `sidewalk:both=separate`, or
        #|-- `sidewalk:left/right=separate` indicate that the pedestrian path is
        #|-- already captured by a distinct OSM way, so routing along this
        #|-- carriageway would duplicate it. Explicit `foot=yes/permissive/designated`
        #|-- can still override this inference.
        #|local function handle_sidewalk_separate(profile, way, result, data)
        #|  local sidewalk = way:get_value_by_key('sidewalk')
        #|  local sidewalk_both = way:get_value_by_key('sidewalk:both')
        #|  local sidewalk_left = way:get_value_by_key('sidewalk:left')
        #|  local sidewalk_right = way:get_value_by_key('sidewalk:right')
        #|
        #|  if sidewalk ~= 'separate' and sidewalk_both ~= 'separate'
        #|      and sidewalk_left ~= 'separate' and sidewalk_right ~= 'separate' then
        #|    return
        #|  end
        #|
        #|  -- An explicit non-blacklisted foot access tag (e.g. foot=yes/permissive/destination)
        #|  -- overrides the sidewalk inference for each direction independently.
        #|  if not (data.forward_access and not profile.access_tag_blacklist[data.forward_access]) then
        #|    result.forward_mode = mode.inaccessible
        #|  end
        #|  if not (data.backward_access and not profile.access_tag_blacklist[data.backward_access]) then
        #|    result.backward_mode = mode.inaccessible
        #|  end
        #|
        #|  if result.forward_mode == mode.inaccessible and result.backward_mode == mode.inaccessible then
        #|    return false
        #|  end
        #|end
        #|
        #|-- main entry point for processsing a way
        #|function process_way(profile, way, result, relations)
        #|  -- the intial filtering of ways based on presence of tags
        #|  -- affects processing times significantly, because all ways
        #|  -- have to be checked.
        #|  -- to increase performance, prefetching and intial tag check
        #|  -- is done in directly instead of via a handler.
        #|
        #|  -- in general we should  try to abort as soon as
        #|  -- possible if the way is not routable, to avoid doing
        #|  -- unnecessary work. this implies we should check things that
        #|  -- commonly forbids access early, and handle edge cases later.
        #|
        #|  -- data table for storing intermediate values during processing
        #|  local data = {
        #|    -- prefetch tags
        #|    highway = way:get_value_by_key('highway'),
        #|    bridge = way:get_value_by_key('bridge'),
        #|    route = way:get_value_by_key('route'),
        #|    man_made = way:get_value_by_key('man_made'),
        #|    railway = way:get_value_by_key('railway'),
        #|    platform = way:get_value_by_key('platform'),
        #|    amenity = way:get_value_by_key('amenity'),
        #|    public_transport = way:get_value_by_key('public_transport')
        #|  }
        #|
        #|  -- perform an quick initial check and abort if the way is
        #|  -- obviously not routable. here we require at least one
        #|  -- of the prefetched tags to be present, ie. the data table
        #|  -- cannot be empty
        #|  if next(data) == nil then     -- is the data table empty?
        #|    return
        #|  end
        #|
        #|  -- Hand the area to the mesher instead of routing along its outline.
        #|  if enable_area_meshing and data.highway == 'pedestrian' and way:has_true_tag('area') then
        #|    area_manager:way(way)
        #|    return
        #|  end
        #|
        #|  local handlers = Sequence {
        #|    -- set the default mode for this profile. if can be changed later
        #|    -- in case it turns we're e.g. on a ferry
        #|    WayHandlers.default_mode,
        #|
        #|    -- check various tags that could indicate that the way is not
        #|    -- routable. this includes things like status=impassable,
        #|    -- toll=yes and oneway=reversible
        #|    WayHandlers.blocked_ways,
        #|
        #|    -- determine access status by checking our hierarchy of
        #|    -- access tags, e.g: motorcar, motor_vehicle, vehicle
        #|    WayHandlers.access,
        #|
        #|    -- block ways whose sidewalk is separately mapped (sidewalk:*=separate),
        #|    -- unless foot access is explicitly whitelisted
        #|    handle_sidewalk_separate,
        #|
        #|    -- check whether forward/backward directons are routable
        #|    WayHandlers.oneway,
        #|
        #|    -- check whether forward/backward directons are routable
        #|    WayHandlers.destinations,
        #|
        #|    -- check whether we're using a special transport mode
        #|    WayHandlers.ferries,
        #|    WayHandlers.movables,
        #|
        #|    -- compute speed taking into account way type, maxspeed tags, etc.
        #|    WayHandlers.speed,
        #|    WayHandlers.surface,
        #|
        #|    -- handle conveying tag on escalators and moving walkways
        #|    WayHandlers.conveying,
        #|
        #|    -- handle turn lanes and road classification, used for guidance
        #|    WayHandlers.classification,
        #|
        #|    -- handle various other flags
        #|    WayHandlers.roundabouts,
        #|    WayHandlers.startpoint,
        #|
        #|    -- set name, ref and pronunciation
        #|    WayHandlers.names,
        #|
        #|    -- set weight properties of the way
        #|    WayHandlers.weights
        #|  }
        #|
        #|  WayHandlers.run(profile, way, result, data, handlers)
        #|end
        #|
        #|-- Plazas mapped as multipolygon relations rather than closed ways.
        #|function process_relation(profile, relation)
        #|  if enable_area_meshing and relation:has_tag('type', 'multipolygon')
        #|     and relation:has_tag('highway', 'pedestrian') then
        #|    area_manager:relation(relation)
        #|  end
        #|end
        #|
        #|function process_turn (profile, turn)
        #|  turn.duration = 0.
        #|
        #|  if turn.is_u_turn then
        #|     turn.duration = turn.duration + profile.properties.u_turn_penalty
        #|  end
        #|
        #|  if turn.has_traffic_light then
        #|     turn.duration = profile.properties.traffic_signal_penalty
        #|  end
        #|  if profile.properties.weight_name == 'routability' then
        #|      -- penalize turns from non-local access only segments onto local access only tags
        #|      if not turn.source_restricted and turn.target_restricted then
        #|          turn.weight = turn.weight + 3000
        #|      end
        #|  end
        #|end
        #|
        #|return {
        #|  setup = setup,
        #|  process_way =  process_way,
        #|  process_node = process_node,
        #|  process_turn = process_turn,
        #|  process_relation = process_relation
        #|}
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/foot_area.lua",
      (
        #|-- Foot profile with walking paths across open areas enabled.
        #|--
        #|-- Everything else comes from foot.lua. This file only flips the opt-in switch,
        #|-- so the two profiles cannot drift apart the way they did while this was a
        #|-- separate copy. See docs/areas.md.
        #|
        #|enable_area_meshing = true
        #|
        #|return require('foot')
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/lib/access.lua",
      (
        #|local ipairs = ipairs
        #|
        #|local Access = {}
        #|
        #|function Access.find_access_tag(source,access_tags_hierarchy)
        #|    for i,v in ipairs(access_tags_hierarchy) do
        #|        local tag = source:get_value_by_key(v)
        #|        if tag then
        #|            return tag
        #|        end
        #|    end
        #|    return nil
        #|end
        #|
        #|function Access.classify_access(value, profile)
        #|    if profile.access_tag_whitelist[value] then return 3 end
        #|    if profile.restricted_access_tag_list[value] then return 2 end
        #|    if profile.access_tag_blacklist[value] then return 1 end
        #|    return 0
        #|end
        #|
        #|function Access.resolve_access(value, profile)
        #|    if not value then return nil end
        #|    if not value:find(';') then return value end
        #|
        #|    local best = nil
        #|    local best_priority = -1
        #|
        #|    for part in value:gmatch('[^;]+') do
        #|        local trimmed = part:match('^%s*(.-)%s*$')
        #|        local priority = Access.classify_access(trimmed, profile)
        #|        if priority > best_priority then
        #|            best = trimmed
        #|            best_priority = priority
        #|        end
        #|    end
        #|
        #|    return best or value
        #|end
        #|
        #|return Access
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/lib/destination.lua",
      (
        #|local Destination = {}
        #|
        #|function Destination.get_directional_tag(way, is_forward, tag)
        #|  local v
        #|  if is_forward then
        #|    v = way:get_value_by_key(tag .. ':forward') or way:get_value_by_key(tag)
        #|  else
        #|    v = way:get_value_by_key(tag .. ':backward') or way:get_value_by_key(tag)
        #|  end
        #|  if v then
        #|    return v.gsub(v, ';', ', ')
        #|  end
        #|end
        #|
        #|-- Assemble destination as: "A59: Düsseldorf, Köln"
        #|--          destination:ref  ^    ^  destination
        #|
        #|function Destination.get_destination(way, is_forward)
        #|  ref  = Destination.get_directional_tag(way, is_forward, 'destination:ref')
        #|  dest = Destination.get_directional_tag(way, is_forward, 'destination')
        #|  street = Destination.get_directional_tag(way, is_forward, 'destination:street')
        #|  if ref and dest then
        #|    return ref .. ': ' .. dest
        #|  else
        #|    return ref or dest or street or ''
        #|  end
        #|end
        #|
        #|return Destination
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/lib/guidance.lua",
      (
        #|local Tags = require('lib/tags')
        #|local Set = require('lib/set')
        #|
        #|local Guidance = {}
        #|
        #|-- Guidance: Default Mapping from roads to types/priorities
        #|highway_classes = {
        #|  motorway = road_priority_class.motorway,
        #|  motorway_link = road_priority_class.motorway_link,
        #|  trunk = road_priority_class.trunk,
        #|  trunk_link = road_priority_class.trunk_link,
        #|  primary = road_priority_class.primary,
        #|  primary_link = road_priority_class.primary_link,
        #|  secondary = road_priority_class.secondary,
        #|  secondary_link = road_priority_class.secondary_link,
        #|  tertiary = road_priority_class.tertiary,
        #|  tertiary_link = road_priority_class.tertiary_link,
        #|  unclassified = road_priority_class.unclassified,
        #|  residential = road_priority_class.main_residential,
        #|  service = road_priority_class.alley,
        #|  living_street = road_priority_class.side_residential,
        #|  track = road_priority_class.bike_path,
        #|  path = road_priority_class.bike_path,
        #|  footway = road_priority_class.foot_path,
        #|  pedestrian = road_priority_class.foot_path,
        #|  steps = road_priority_class.foot_path
        #|}
        #|
        #|default_highway_class = road_priority_class.connectivity;
        #|
        #|motorway_types = Set {
        #|  'motorway',
        #|  'motorway_link',
        #|  'trunk',
        #|  'trunk_link'
        #|}
        #|
        #|-- these road types are set with a car in mind. For bicycle/walk we probably need different ones
        #|road_types = Set {
        #|  'motorway',
        #|  'motorway_link',
        #|  'trunk',
        #|  'trunk_link',
        #|  'primary',
        #|  'primary_link',
        #|  'secondary',
        #|  'secondary_link',
        #|  'tertiary',
        #|  'tertiary_link',
        #|  'unclassified',
        #|  'residential',
        #|  'living_street'
        #|}
        #|
        #|link_types = Set {
        #|  'motorway_link',
        #|  'trunk_link',
        #|  'primary_link',
        #|  'secondary_link',
        #|  'tertiary_link'
        #|}
        #|
        #|-- roads like parking lots are very unimportant for normal driving
        #|parking_class = Set{
        #|    'parking_aisle',
        #|    'driveway',
        #|    'drive-through',
        #|    'emergency_access'
        #|}
        #|
        #|local function to_number_uint(s)
        #|  local n = tonumber(s)
        #|  if n ~= nil and n > 0 and n % 1 == 0 then
        #|    -- Convert to integer (math.floor) to ensure Sol2 binding accepts it
        #|    return math.floor(n)
        #|  end
        #|  return nil
        #|end
        #|
        #|function Guidance.set_classification (highway, result, input_way)
        #|  if motorway_types[highway] then
        #|    result.road_classification.motorway_class = true
        #|  end
        #|  if link_types[highway] then
        #|    result.road_classification.link_class = true
        #|  end
        #|
        #|  -- All service roads are recognised as alley
        #|  if highway ~= nil and highway == 'service' then
        #|    local service_type = input_way:get_value_by_key('service');
        #|    if service_type ~= nil and parking_class[service_type] then
        #|      result.road_classification.road_priority_class = road_priority_class.alley
        #|    else
        #|      if service_type ~= nil and service_type == 'alley' then
        #|        result.road_classification.road_priority_class = road_priority_class.alley
        #|      else
        #|        if service_type == nil then
        #|          result.road_classification.road_priority_class = road_priority_class.alley
        #|        else
        #|          result.road_classification.road_priority_class = highway_classes[highway]
        #|        end
        #|      end
        #|    end
        #|  else
        #|    if highway_classes[highway] ~= nil then
        #|      result.road_classification.road_priority_class = highway_classes[highway]
        #|    else
        #|      result.road_classification.road_priority_class = default_highway_class
        #|    end
        #|  end
        #|  if road_types[highway] then
        #|    result.road_classification.may_be_ignored = false;
        #|  else
        #|    result.road_classification.may_be_ignored = true;
        #|  end
        #|
        #|  local lane_count = input_way:get_value_by_key("lanes")
        #|  if lane_count then
        #|    local lc = to_number_uint(lane_count)
        #|    if lc ~= nil then
        #|      result.road_classification.num_lanes = lc
        #|    end
        #|  else
        #|    local total_count = 0
        #|    local forward_count = input_way:get_value_by_key("lanes:forward")
        #|    if forward_count then
        #|      local fc = to_number_uint(forward_count)
        #|      if fc ~= nil then
        #|        total_count = fc
        #|      end
        #|    end
        #|    local backward_count = input_way:get_value_by_key("lanes:backward")
        #|    if backward_count then
        #|      local bc = to_number_uint(backward_count)
        #|      if bc ~= nil then
        #|        total_count = total_count + bc
        #|      end
        #|    end
        #|    if total_count ~= 0 then
        #|      result.road_classification.num_lanes = total_count
        #|    end
        #|  end
        #|end
        #|
        #|-- returns forward,backward psv lane count
        #|local function get_psv_counts(way,data)
        #|  local psv_forward, psv_backward = Tags.get_forward_backward_by_key(way,data,'lanes:psv')
        #|  local taxi_forward, taxi_backward = Tags.get_forward_backward_by_key(way,data,'lanes:taxi')
        #|  local share_taxi_forward, share_taxi_backward = Tags.get_forward_backward_by_key(way,data,'lanes:share_taxi')
        #|  local minibus_forward, minibus_backward = Tags.get_forward_backward_by_key(way,data,'lanes:minibus')
        #|  local bus_forward, bus_backward = Tags.get_forward_backward_by_key(way,data,'lanes:bus')
        #|  psv_forward = psv_forward or taxi_forward or share_taxi_forward or minibus_forward or bus_forward
        #|  psv_backward = psv_backward or taxi_backward or share_taxi_backward or minibus_backward or bus_backward
        #|
        #|  if psv_forward then
        #|    psv_forward = to_number_uint(psv_forward)
        #|  end
        #|  if psv_backward then
        #|    psv_backward = to_number_uint(psv_backward)
        #|  end
        #|  return psv_forward or 0,
        #|         psv_backward or 0
        #|end
        #|
        #|-- trims lane string with regard to supported lanes
        #|local function process_lanes(turn_lanes,vehicle_lanes,first_count,second_count)
        #|  if turn_lanes then
        #|    if vehicle_lanes then
        #|      return applyAccessTokens(turn_lanes,vehicle_lanes)
        #|    elseif first_count ~= 0 or second_count ~= 0 then
        #|      return trimLaneString(turn_lanes, first_count, second_count)
        #|    else
        #|      return turn_lanes
        #|    end
        #|  end
        #|end
        #|
        #|-- this is broken for left-sided driving. It needs to switch left and right in case of left-sided driving
        #|function Guidance.get_turn_lanes(way,data)
        #|  local psv_fw, psv_bw = get_psv_counts(way,data)
        #|  local turn_lanes_fw, turn_lanes_bw = Tags.get_forward_backward_by_key(way,data,'turn:lanes')
        #|  local vehicle_lanes_fw, vehicle_lanes_bw = Tags.get_forward_backward_by_key(way,data,'vehicle:lanes')
        #|
        #|  --note: backward lanes swap psv_bw and psv_fw
        #|  return process_lanes(turn_lanes_fw,vehicle_lanes_fw,psv_bw,psv_fw) or turn_lanes,
        #|         process_lanes(turn_lanes_bw,vehicle_lanes_bw,psv_fw,psv_bw) or turn_lanes
        #|end
        #|
        #|return Guidance
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/lib/maxspeed.lua",
      (
        #|local math = math
        #|
        #|local MaxSpeed = {}
        #|
        #|function MaxSpeed.limit(way,max,maxf,maxb)
        #|  if maxf and maxf>0 then
        #|    way.forward_speed = math.min(way.forward_speed, maxf)
        #|  elseif max and max>0 then
        #|    way.forward_speed = math.min(way.forward_speed, max)
        #|  end
        #|
        #|  if maxb and maxb>0 then
        #|    way.backward_speed = math.min(way.backward_speed, maxb)
        #|  elseif max and max>0 then
        #|    way.backward_speed = math.min(way.backward_speed, max)
        #|  end
        #|end
        #|
        #|return MaxSpeed
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/lib/measure.lua",
      (
        #|local Sequence = require('lib/sequence')
        #|
        #|Measure = {}
        #|
        #|-- measurements conversion constants
        #|local inch_to_meters = 0.0254
        #|local feet_to_inches = 12
        #|local pound_to_kilograms = 0.45359237
        #|local miles_to_kilometers = 1.609
        #|
        #|-- Parse speed value as kilometers by hours.
        #|function Measure.parse_value_speed(source)
        #|  local n = tonumber(source:match("%d*"))
        #|  if n then
        #|    if string.match(source, "mph") or string.match(source, "mp/h") then
        #|      n = n * miles_to_kilometers
        #|    end
        #|    return n
        #|  end
        #|end
        #|
        #|--- Parse string as a height in meters.
        #|--- according to http://wiki.openstreetmap.org/wiki/Key:maxheight
        #|function Measure.parse_value_meters(value)
        #|  local n = tonumber(value:gsub(",", "."):match("%d+%.?%d*"))
        #|  if n then
        #|    inches = value:match("'.*")
        #|    if inches then -- Imperial unit to metric
        #|      -- try to parse feets/inch
        #|      n = n * feet_to_inches
        #|      local m = tonumber(inches:match("%d+"))
        #|      if m then
        #|        n = n + m
        #|      end
        #|      n = n * inch_to_meters
        #|    end
        #|    return n
        #|  end
        #|end
        #|
        #|--- Parse weight value in kilograms.
        #|--- according to https://wiki.openstreetmap.org/wiki/Key:maxweight
        #|function Measure.parse_value_kilograms(value)
        #|  local n = tonumber(value:gsub(",", "."):match("%d+%.?%d*"))
        #|  if n then
        #|    if string.match(value, "lbs") then
        #|      n = n * pound_to_kilograms
        #|    elseif string.match(value, "kg") then
        #|      -- n = n
        #|    else -- Default, metric tons
        #|      n = n * 1000
        #|    end
        #|    return n
        #|  end
        #|end
        #|
        #|--- Get maxspeed of specified way in kilometers by hours.
        #|function Measure.get_max_speed(raw_value)
        #|  if raw_value then
        #|    return Measure.parse_value_speed(raw_value)
        #|  end
        #|end
        #|
        #|-- default maxheight value defined in https://wiki.openstreetmap.org/wiki/Key:maxheight#Non-numerical_values
        #|local default_maxheight = 4.5
        #|-- Available Non numerical values equal to 4.5; below_default and no_indications are not considered
        #|local height_non_numerical_values = Set { "default", "none", "no-sign", "unsigned" }
        #|
        #|--- Get maxheight of specified way in meters. If there are no
        #|--- max height, then return nil
        #|function Measure.get_max_height(raw_value, element)
        #|  if raw_value then
        #|    if height_non_numerical_values[raw_value] then
        #|      if element then
        #|        return tonumber(element:get_location_tag('maxheight')) or default_maxheight
        #|      else
        #|        return default_maxheight
        #|      end
        #|    else
        #|      return Measure.parse_value_meters(raw_value)
        #|    end
        #|  end
        #|end
        #|
        #|--- Get maxwidth of specified way in meters.
        #|function Measure.get_max_width(raw_value)
        #|  if raw_value then
        #|    return Measure.parse_value_meters(raw_value)
        #|  end
        #|end
        #|
        #|--- Get maxlength of specified way in meters.
        #|function Measure.get_max_length(raw_value)
        #|  if raw_value then
        #|    return Measure.parse_value_meters(raw_value)
        #|  end
        #|end
        #|
        #|--- Get maxweight/maxweightrating of specified way in kilogramms.
        #|function Measure.get_max_weight(raw_value)
        #|  if raw_value then
        #|    return Measure.parse_value_kilograms(raw_value)
        #|  end
        #|end
        #|
        #|
        #|return Measure;
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/lib/obstacles.lua",
      (
        #|-- Assigns obstacle value to nodes as defined by
        #|-- include/extractor/obstacles.hpp
        #|
        #|local Obstacles = {}
        #|
        #|-- process the obstacles at the given node
        #|-- note: does not process barriers
        #|function Obstacles.process_node(profile, node)
        #|    local highway = node:get_value_by_key("highway")
        #|    if highway then
        #|        local type = obstacle_type[highway]
        #|        -- barriers already handled in car.lua
        #|        if type and type ~= obstacle_type.barrier then
        #|            local direction = node:get_value_by_key("direction")
        #|            local weight = 0
        #|            local duration = 0
        #|            local minor = false
        #|
        #|            if type == obstacle_type.traffic_signals then
        #|                -- traffic_signals:direction trumps direction
        #|                direction = node:get_value_by_key("traffic_signals:direction") or direction
        #|                -- traffic_signal_penalty is deprecated
        #|                -- but there's still unit_tests using it
        #|                duration = profile.properties.traffic_signal_penalty or 2
        #|            end
        #|            if type == obstacle_type.stop then
        #|                if node:get_value_by_key("stop") == "minor" then
        #|                    type = obstacle_type.stop_minor
        #|                end
        #|                duration = 2
        #|            end
        #|            if type == obstacle_type.give_way then
        #|                duration = 1
        #|            end
        #|            obstacle_map:add(node, Obstacle.new(type, obstacle_direction[direction] or obstacle_direction.none, duration, weight))
        #|        end
        #|    end
        #|end
        #|
        #|-- return true if the source road of this turn is a minor road at the intersection
        #|function Obstacles.entering_by_minor_road(turn)
        #|    -- implementation: comparing road speeds (anybody has a better idea?)
        #|    local max_speed = turn.target_speed
        #|    for _, turn_leg in pairs(turn.roads_on_the_right) do
        #|        max_speed = math.max(max_speed, turn_leg.speed)
        #|    end
        #|    for _, turn_leg in pairs(turn.roads_on_the_left) do
        #|        max_speed = math.max(max_speed, turn_leg.speed)
        #|    end
        #|    return max_speed > turn.source_speed
        #|end
        #|
        #|return Obstacles
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/lib/pprint.lua",
      (
        #|-- Easy way to print data structes
        #|-- From https://github.com/jagt/pprint.lua, file is license as pubic domain
        #|
        #|local pprint = { VERSION = '0.1' }
        #|
        #|pprint.defaults = {
        #|    -- type display trigger, hide not useful datatypes by default
        #|    -- custom types are treated as table
        #|    show_nil = true,
        #|    show_boolean = true,
        #|    show_number = true,
        #|    show_string = true,
        #|    show_table = true,
        #|    show_function = false,
        #|    show_thread = false,
        #|    show_userdata = false,
        #|    -- additional display trigger
        #|    show_metatable = false,     -- show metatable
        #|    show_all = false,           -- override other show settings and show everything
        #|    use_tostring = false,       -- use __tostring to print table if available
        #|    filter_function = nil,      -- called like callback(value[,key, parent]), return truty value to hide
        #|    object_cache = 'local',     -- cache blob and table to give it a id, 'local' cache per print, 'global' cache
        #|                                -- per process, falsy value to disable (might cause infinite loop)
        #|    -- format settings
        #|    indent_size = 2,            -- indent for each nested table level
        #|    level_width = 80,           -- max width per indent level
        #|    wrap_string = true,         -- wrap string when it's longer than level_width
        #|    wrap_array = false,         -- wrap every array elements
        #|    sort_keys = true,           -- sort table keys
        #|}
        #|
        #|local TYPES = {
        #|    ['nil'] = 1, ['boolean'] = 2, ['number'] = 3, ['string'] = 4, 
        #|    ['table'] = 5, ['function'] = 6, ['thread'] = 7, ['userdata'] = 8
        #|}
        #|
        #|-- seems this is the only way to escape these, as lua don't know how to map char '\a' to 'a'
        #|local ESCAPE_MAP = {
        #|    ['\a'] = '\\a', ['\b'] = '\\b', ['\f'] = '\\f', ['\n'] = '\\n', ['\r'] = '\\r',
        #|    ['\t'] = '\\t', ['\v'] = '\\v', ['\\'] = '\\\\',
        #|}
        #|
        #|-- generic utilities
        #|local function escape(s)
        #|    s = s:gsub('([%c\\])', ESCAPE_MAP)
        #|    local dq = s:find('"') 
        #|    local sq = s:find("'")
        #|    if dq and sq then
        #|        return s:gsub('"', '\\"'), '"'
        #|    elseif sq then
        #|        return s, '"'
        #|    else
        #|        return s, "'"
        #|    end
        #|end
        #|
        #|local function is_plain_key(key)
        #|    return type(key) == 'string' and key:match('^[%a_][%a%d_]*$')
        #|end
        #|
        #|local CACHE_TYPES = {
        #|    ['table'] = true, ['function'] = true, ['thread'] = true, ['userdata'] = true
        #|}
        #|
        #|-- cache would be populated to be like:
        #|-- {
        #|--     function = { `fun1` = 1, _cnt = 1 }, -- object id
        #|--     table = { `table1` = 1, `table2` = 2, _cnt = 2 },
        #|--     visited_tables = { `table1` = 7, `table2` = 8  }, -- visit count
        #|-- }
        #|-- use weakrefs to avoid accidentall adding refcount
        #|local function cache_apperance(obj, cache, option)
        #|    if not cache.visited_tables then
        #|        cache.visited_tables = setmetatable({}, {__mode = 'k'})
        #|    end
        #|    local t = type(obj)
        #|
        #|    -- TODO can't test filter_function here as we don't have the ix and key,
        #|    -- might cause different results?
        #|    -- respect show_xxx and filter_function to be consistent with print results
        #|    if (not TYPES[t] and not option.show_table)
        #|        or (TYPES[t] and not option['show_'..t]) then
        #|        return
        #|    end
        #|
        #|    if CACHE_TYPES[t] or TYPES[t] == nil then
        #|        if not cache[t] then
        #|            cache[t] = setmetatable({}, {__mode = 'k'})
        #|            cache[t]._cnt = 0
        #|        end
        #|        if not cache[t][obj] then
        #|            cache[t]._cnt = cache[t]._cnt + 1
        #|            cache[t][obj] = cache[t]._cnt
        #|        end
        #|    end
        #|    if t == 'table' or TYPES[t] == nil then
        #|        if cache.visited_tables[obj] == false then
        #|            -- already printed, no need to mark this and its children anymore
        #|            return
        #|        elseif cache.visited_tables[obj] == nil then
        #|            cache.visited_tables[obj] = 1
        #|        else
        #|            -- visited already, increment and continue
        #|            cache.visited_tables[obj] = cache.visited_tables[obj] + 1
        #|            return
        #|        end
        #|        for k, v in pairs(obj) do
        #|            cache_apperance(k, cache, option)
        #|            cache_apperance(v, cache, option)
        #|        end
        #|        local mt = getmetatable(obj)
        #|        if mt and option.show_metatable then
        #|            cache_apperance(mt, cache, option)
        #|        end
        #|    end
        #|end
        #|
        #|-- makes 'foo2' < 'foo100000'. string.sub makes substring anyway, no need to use index based method
        #|local function str_natural_cmp(lhs, rhs)
        #|    while #lhs > 0 and #rhs > 0 do
        #|        local lmid, lend = lhs:find('%d+')
        #|        local rmid, rend = rhs:find('%d+')
        #|        if not (lmid and rmid) then return lhs < rhs end
        #|
        #|        local lsub = lhs:sub(1, lmid-1)
        #|        local rsub = rhs:sub(1, rmid-1)
        #|        if lsub ~= rsub then
        #|            return lsub < rsub
        #|        end
        #|        
        #|        local lnum = tonumber(lhs:sub(lmid, lend))
        #|        local rnum = tonumber(rhs:sub(rmid, rend))
        #|        if lnum ~= rnum then
        #|            return lnum < rnum
        #|        end
        #|
        #|        lhs = lhs:sub(lend+1)
        #|        rhs = rhs:sub(rend+1)
        #|    end
        #|    return lhs < rhs
        #|end
        #|
        #|local function cmp(lhs, rhs)
        #|    local tleft = type(lhs)
        #|    local tright = type(rhs)
        #|    if tleft == 'number' and tright == 'number' then return lhs < rhs end
        #|    if tleft == 'string' and tright == 'string' then return str_natural_cmp(lhs, rhs) end
        #|    if tleft == tright then return str_natural_cmp(tostring(lhs), tostring(rhs)) end
        #|
        #|    -- allow custom types
        #|    local oleft = TYPES[tleft] or 9
        #|    local oright = TYPES[tright] or 9
        #|    return oleft < oright
        #|end
        #|
        #|-- setup option with default
        #|local function make_option(option)
        #|    if option == nil then
        #|        option = {}
        #|    end
        #|    for k, v in pairs(pprint.defaults) do
        #|        if option[k] == nil then
        #|            option[k] = v
        #|        end
        #|        if option.show_all then
        #|            for t, _ in pairs(TYPES) do
        #|                option['show_'..t] = true
        #|            end
        #|            option.show_metatable = true
        #|        end
        #|    end
        #|    return option
        #|end
        #|
        #|-- override defaults and take effects for all following calls
        #|function pprint.setup(option)
        #|    pprint.defaults = make_option(option)
        #|end
        #|
        #|-- format lua object into a string
        #|function pprint.pformat(obj, option, printer)
        #|    option = make_option(option)
        #|    local buf = {}
        #|    local function default_printer(s)
        #|        table.insert(buf, s)
        #|    end
        #|    printer = printer or default_printer
        #|
        #|    local cache
        #|    if option.object_cache == 'global' then
        #|        -- steal the cache into a local var so it's not visible from _G or anywhere
        #|        -- still can't avoid user explicitly referentce pprint._cache but it shouldn't happen anyway
        #|        cache = pprint._cache or {}
        #|        pprint._cache = nil
        #|    elseif option.object_cache == 'local' then
        #|        cache = {}
        #|    end
        #|
        #|    local last = '' -- used for look back and remove trailing comma
        #|    local status = {
        #|        indent = '', -- current indent
        #|        len = 0,     -- current line length
        #|    }
        #|
        #|    local wrapped_printer = function(s)
        #|        printer(last)
        #|        last = s
        #|    end
        #|
        #|    local function _indent(d)
        #|        status.indent = string.rep(' ', d + #(status.indent))
        #|    end
        #|
        #|    local function _n(d)
        #|        wrapped_printer('\n')
        #|        wrapped_printer(status.indent)
        #|        if d then
        #|            _indent(d)
        #|        end
        #|        status.len = 0
        #|        return true -- used to close bracket correctly
        #|    end
        #|
        #|    local function _p(s, nowrap)
        #|        status.len = status.len + #s
        #|        if not nowrap and status.len > option.level_width then
        #|            _n()
        #|            wrapped_printer(s)
        #|            status.len = #s
        #|        else
        #|            wrapped_printer(s)
        #|        end
        #|    end
        #|
        #|    local formatter = {}
        #|    local function format(v)
        #|        local f = formatter[type(v)]
        #|        f = f or formatter.table -- allow patched type()
        #|        if option.filter_function and option.filter_function(v, nil, nil) then
        #|            return ''
        #|        else
        #|            return f(v)
        #|        end
        #|    end
        #|
        #|    local function tostring_formatter(v)
        #|        return tostring(v)
        #|    end
        #|
        #|    local function number_formatter(n)
        #|        return n == math.huge and '[[math.huge]]' or tostring(n)
        #|    end
        #|
        #|    local function nop_formatter(v)
        #|        return ''
        #|    end
        #|
        #|    local function make_fixed_formatter(t, has_cache)
        #|        if has_cache then
        #|            return function (v)
        #|                return string.format('[[%s %d]]', t, cache[t][v])
        #|            end
        #|        else
        #|            return function (v)
        #|                return '[['..t..']]'
        #|            end
        #|        end
        #|    end
        #|
        #|    local function string_formatter(s, force_long_quote)
        #|        local s, quote = escape(s)
        #|        local quote_len = force_long_quote and 4 or 2
        #|        if quote_len + #s + status.len > option.level_width then
        #|            _n()
        #|            -- only wrap string when is longer than level_width
        #|            if option.wrap_string and #s + quote_len > option.level_width then
        #|                -- keep the quotes together
        #|                _p('[[')
        #|                while #s + status.len >= option.level_width do
        #|                    local seg = option.level_width - status.len
        #|                    _p(string.sub(s, 1, seg), true)
        #|                    _n()
        #|                    s = string.sub(s, seg+1)
        #|                end
        #|                _p(s) -- print the remaining parts
        #|                return ']]' 
        #|            end
        #|        end
        #|
        #|        return force_long_quote and '[['..s..']]' or quote..s..quote
        #|    end
        #|
        #|    local function table_formatter(t)
        #|        if option.use_tostring then
        #|            local mt = getmetatable(t)
        #|            if mt and mt.__tostring then
        #|                return string_formatter(tostring(t), true)
        #|            end
        #|        end
        #|
        #|        local print_header_ix = nil
        #|        local ttype = type(t)
        #|        if option.object_cache then
        #|            local cache_state = cache.visited_tables[t]
        #|            local tix = cache[ttype][t]
        #|            -- FIXME should really handle `cache_state == nil`
        #|            -- as user might add things through filter_function
        #|            if cache_state == false then
        #|                -- already printed, just print the the number
        #|                return string_formatter(string.format('%s %d', ttype, tix), true)
        #|            elseif cache_state > 1 then
        #|                -- appeared more than once, print table header with number
        #|                print_header_ix = tix
        #|                cache.visited_tables[t] = false
        #|            else
        #|                -- appeared exactly once, print like a normal table
        #|            end
        #|        end
        #|
        #|        local tlen = #t
        #|        local wrapped = false
        #|        _p('{')
        #|        _indent(option.indent_size)
        #|        _p(string.rep(' ', option.indent_size - 1))
        #|        if print_header_ix then
        #|            _p(string.format('--[[%s %d]] ', ttype, print_header_ix))
        #|        end
        #|        for ix = 1,tlen do
        #|            local v = t[ix]
        #|            if formatter[type(v)] == nop_formatter or 
        #|               (option.filter_function and option.filter_function(v, ix, t)) then
        #|               -- pass
        #|            else
        #|                if option.wrap_array then
        #|                    wrapped = _n()
        #|                end
        #|                _p(format(v)..', ')
        #|            end
        #|        end
        #|
        #|        -- hashmap part of the table, in contrast to array part
        #|        local function is_hash_key(k)
        #|            local numkey = tonumber(k)
        #|            if numkey ~= k or numkey > tlen then
        #|                return true
        #|            end
        #|        end
        #|
        #|        local function print_kv(k, v, t)
        #|            -- can't use option.show_x as obj may contain custom type
        #|            if formatter[type(v)] == nop_formatter or
        #|               formatter[type(k)] == nop_formatter or 
        #|               (option.filter_function and option.filter_function(v, k, t)) then
        #|                return
        #|            end
        #|            wrapped = _n()
        #|            if is_plain_key(k) then
        #|                _p(k, true)
        #|            else
        #|                _p('[')
        #|                -- [[]] type string in key is illegal, needs to add spaces inbetween
        #|                local k = format(k)
        #|                if string.match(k, '%[%[') then
        #|                    _p(' '..k..' ', true)
        #|                else
        #|                    _p(k, true)
        #|                end
        #|                _p(']')
        #|            end
        #|            _p(' = ', true)
        #|            _p(format(v), true)
        #|            _p(',', true)
        #|        end
        #|
        #|        if option.sort_keys then
        #|            local keys = {}
        #|            for k, _ in pairs(t) do
        #|                if is_hash_key(k) then
        #|                    table.insert(keys, k)
        #|                end
        #|            end
        #|            table.sort(keys, cmp)
        #|            for _, k in ipairs(keys) do
        #|                print_kv(k, t[k], t)
        #|            end
        #|        else
        #|            for k, v in pairs(t) do
        #|                if is_hash_key(k) then
        #|                    print_kv(k, v, t)
        #|                end
        #|            end
        #|        end
        #|
        #|        if option.show_metatable then
        #|            local mt = getmetatable(t)
        #|            if mt then
        #|                print_kv('__metatable', mt, t)
        #|            end
        #|        end
        #|
        #|        _indent(-option.indent_size)
        #|        -- make { } into {}
        #|        last = string.gsub(last, '^ +$', '')
        #|        -- peek last to remove trailing comma
        #|        last = string.gsub(last, ',%s*$', ' ')
        #|        if wrapped then
        #|            _n()
        #|        end
        #|        _p('}')
        #|
        #|        return ''
        #|    end
        #|
        #|    -- set formatters
        #|    formatter['nil'] = option.show_nil and tostring_formatter or nop_formatter
        #|    formatter['boolean'] = option.show_boolean and tostring_formatter or nop_formatter
        #|    formatter['number'] = option.show_number and number_formatter or nop_formatter -- need to handle math.huge
        #|    formatter['function'] = option.show_function and make_fixed_formatter('function', option.object_cache) or nop_formatter
        #|    formatter['thread'] = option.show_thread and make_fixed_formatter('thread', option.object_cache) or nop_formatter
        #|    formatter['userdata'] = option.show_userdata and make_fixed_formatter('userdata', option.object_cache) or nop_formatter
        #|    formatter['string'] = option.show_string and string_formatter or nop_formatter
        #|    formatter['table'] = option.show_table and table_formatter or nop_formatter
        #|
        #|    if option.object_cache then
        #|        -- needs to visit the table before start printing
        #|        cache_apperance(obj, cache, option)
        #|    end
        #|
        #|    _p(format(obj))
        #|    printer(last) -- close the buffered one
        #|
        #|    -- put cache back if global
        #|    if option.object_cache == 'global' then
        #|        pprint._cache = cache
        #|    end
        #|
        #|    return table.concat(buf)
        #|end
        #|
        #|-- pprint all the arguments
        #|function pprint.pprint( ... )
        #|    local args = {...}
        #|    -- select will get an accurate count of array len, counting trailing nils
        #|    local len = select('#', ...)
        #|    for ix = 1,len do
        #|        pprint.pformat(args[ix], nil, io.write)
        #|        io.write('\n')
        #|    end
        #|end
        #|
        #|setmetatable(pprint, {
        #|    __call = function (_, ...)
        #|        pprint.pprint(...)
        #|    end
        #|})
        #|
        #|return pprint
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/lib/profile_debugger.lua",
      (
        #|-- Enable calling our lua profile code directly from the lua command line,
        #|-- which makes it easier to debug.
        #|-- We simulate the normal C++ environment by defining the required globals and functions.
        #|
        #|-- See debug_example.lua for an example of how to require and use this file.
        #|
        #|-- for more convenient printing of tables
        #|local pprint = require('lib/pprint')
        #|
        #|
        #|-- globals that are normally set from C++
        #|
        #|-- should match values defined in include/extractor/road_classification.hpp
        #|road_priority_class = {
        #|  motorway = 0,
        #|  trunk = 2,
        #|  primary = 4,
        #|  secondary = 6,
        #|  tertiary = 8,
        #|  main_residential = 10,
        #|  side_residential = 11,
        #|  link_road = 14,
        #|  bike_path = 16,
        #|  foot_path = 18,
        #|  connectivity = 31,
        #|}
        #|
        #|-- should match values defined in include/extractor/travel_mode.hpp
        #|mode = {
        #|  inaccessible = 0,
        #|  driving = 1,
        #|  cycling = 2,
        #|  walking = 3,
        #|  ferry = 4,
        #|  train = 5,
        #|  pushing_bike = 6,
        #|}
        #|
        #|-- Mock C++ helper functions which are called from LUA.
        #|-- TODO
        #|-- Debugging LUA code that uses these will not work correctly
        #|-- unless we reimplement the methods in LUA.
        #|
        #|function durationIsValid(str)
        #|  return true
        #|end
        #|
        #|function parseDuration(str)
        #|  return 1
        #|end
        #|
        #|function canonicalizeStringList(str)
        #|  return str
        #|end
        #|
        #| 
        #| 
        #|-- debug helper
        #|local Debug = {}
        #| 
        #|-- helpers for sorting associative array
        #|function Debug.get_keys_sorted_by_value(tbl, sortFunction)
        #|  local keys = {}
        #|  for key in pairs(tbl) do
        #|    table.insert(keys, key)
        #|  end
        #|
        #|  table.sort(keys, function(a, b)
        #|    return sortFunction(tbl[a], tbl[b])
        #|  end)
        #|
        #|  return keys
        #|end
        #|
        #|-- helper for printing sorted array
        #|function Debug.print_sorted(sorted,associative)
        #|  for _, key in ipairs(sorted) do
        #|    print(associative[key], key)
        #|  end
        #|end
        #|
        #|function Debug.report_tag_fetches()
        #|  print("Tag fetches:")
        #|  sorted_counts = Debug.get_keys_sorted_by_value(Debug.tags.counts, function(a, b) return a > b end)
        #|  Debug.print_sorted(sorted_counts, Debug.tags.counts)
        #|  print(Debug.tags.total, 'total')
        #|end
        #|
        #|function Debug.load_profile(profile)
        #|  Debug.functions = require(profile)
        #|  Debug.profile = Debug.functions.setup()
        #|end
        #|
        #|function Debug.reset_tag_fetch_counts()
        #|  Debug.tags = {
        #|    total = 0,
        #|    counts = {}
        #|  }
        #|end
        #|
        #|function Debug.register_tag_fetch(k)
        #|  if Debug.tags.total then
        #|    Debug.tags.total = Debug.tags.total + 1
        #|  else
        #|    Debug['tags']['total'] = 1
        #|  end
        #|
        #|  if Debug['tags']['counts'][k] then
        #|    Debug['tags']['counts'][k] = Debug['tags']['counts'][k] + 1
        #|  else
        #|    Debug['tags']['counts'][k] = 1
        #|  end
        #|
        #|end
        #|
        #|function Debug.process_way(way,result)
        #|  
        #|  -- setup result table
        #|  result.road_classification = {}
        #|  result.forward_speed = -1
        #|  result.backward_speed = -1
        #|  result.duration = 0
        #|  result.forward_classes = {}
        #|  result.backward_classes = {}
        #|  
        #|  -- intercept tag functions normally provided via C++
        #|  function way:get_value_by_key(k)
        #|    Debug.register_tag_fetch(k)
        #|    return self[k]
        #|  end
        #|  function way:get_location_tag(k)
        #|    return nil
        #|  end
        #|  
        #|  -- reset tag counts
        #|  Debug:reset_tag_fetch_counts()
        #|  
        #|   -- call the way processsing function
        #|  Debug.functions.process_way(Debug.profile,way,result)
        #|end
        #|
        #|return Debug
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/lib/relations.lua",
      (
        #|-- Profile functions dealing with various aspects of relation parsing
        #|--
        #|-- You can run a selection you find useful in your profile,
        #|-- or do you own processing if/when required.
        #|
        #|Utils = require('lib/utils')
        #|
        #|Relations = {}
        #|
        #|function is_direction(role)
        #|  return (role == 'north' or role == 'south' or role == 'west' or role == 'east')
        #|end
        #|
        #|-- match ref values to relations data
        #|function Relations.match_to_ref(relations, ref)
        #|
        #|  function calculate_scores(refs, tag_value)
        #|    local tag_tokens = Set(Utils.tokenize_common(tag_value))
        #|    local result = {}
        #|    for i, r in ipairs(refs) do
        #|      local ref_tokens = Utils.tokenize_common(r)
        #|      local score = 0
        #|
        #|      for _, t in ipairs(ref_tokens) do
        #|        if tag_tokens[t] then
        #|          if Utils.is_number(t) then
        #|            score = score + 2
        #|          else
        #|            score = score + 1
        #|          end
        #|        end
        #|      end
        #|
        #|      result[r] = score
        #|    end
        #|
        #|    return result
        #|  end
        #|
        #|  local references = Utils.string_list_tokens(ref)
        #|  local result_match = {}
        #|  local order = {}
        #|  for i, r in ipairs(references) do
        #|    result_match[r] = { forward = nil, backward = nil }
        #|    order[i] = r
        #|  end
        #|
        #|  for i, rel in ipairs(relations) do
        #|    local name_scores = nil
        #|    local name_tokens = {}
        #|    local route_name = rel["route_name"]
        #|    if route_name then
        #|      name_scores = calculate_scores(references, route_name)
        #|    end
        #|
        #|    local ref_scores = nil
        #|    local ref_tokens = {}
        #|    local route_ref = rel["route_ref"]
        #|    if route_ref then
        #|      ref_scores = calculate_scores(references, route_ref)
        #|    end
        #|
        #|    -- merge scores
        #|    local direction = rel["route_direction"]
        #|    if direction then
        #|      local best_score = -1
        #|      local best_ref = nil
        #|
        #|      function find_best(scores)
        #|        if scores then
        #|          for k ,v in pairs(scores) do
        #|            if v > best_score then
        #|              best_ref = k
        #|              best_score = v
        #|            end
        #|          end
        #|        end
        #|      end
        #|
        #|      find_best(name_scores)
        #|      find_best(ref_scores)
        #|
        #|      if best_ref then
        #|        local result_direction = result_match[best_ref]
        #|
        #|        local is_forward = rel["route_forward"]
        #|        if is_forward == nil then
        #|          result_direction.forward = direction
        #|          result_direction.backward = direction
        #|        elseif is_forward == true then
        #|          result_direction.forward = direction
        #|        else
        #|          result_direction.backward = direction
        #|        end
        #|
        #|        result_match[best_ref] = result_direction
        #|      end
        #|    end
        #|
        #|  end
        #|
        #|  local result = {}
        #|  for i, r in ipairs(order) do
        #|    result[i] = { ref = r, dir = result_match[r] };
        #|  end
        #|
        #|  return result
        #|end
        #|
        #|function get_direction_from_superrel(rel, relations)
        #|  local result = nil
        #|  local result_id = nil
        #|  local rel_id_list = relations:get_relations(rel)
        #|
        #|  function set_result(direction, current_rel)
        #|    if (result ~= nil) and (direction ~= nil) then
        #|      print('WARNING: relation ' .. rel:id() .. ' is a part of more then one supperrelations ' .. result_id .. ' and ' .. current_rel:id())
        #|      result = nil
        #|    else
        #|      result = direction
        #|      result_id = current_rel:id()
        #|    end
        #|  end
        #|
        #|  for i, rel_id in ipairs(rel_id_list) do
        #|    local parent_rel = relations:relation(rel_id)
        #|    if parent_rel:get_value_by_key('type') == 'route' then
        #|      local role = parent_rel:get_role(rel)
        #|
        #|      if is_direction(role) then
        #|        set_result(role, parent_rel)
        #|      else
        #|        local dir = parent_rel:get_value_by_key('direction')
        #|        if is_direction(dir) then
        #|          set_result(dir, parent_rel)
        #|        end
        #|      end
        #|    end
        #|    -- TODO: support forward/backward
        #|  end
        #|
        #|  return result
        #|end
        #|
        #|function Relations.parse_route_relation(rel, way, relations)
        #|  local t = rel:get_value_by_key("type")
        #|  local role = rel:get_role(way)
        #|  local result = {}
        #|
        #|  function add_extra_data(m)
        #|    local name = rel:get_value_by_key("name")
        #|    if name then
        #|      result['route_name'] = name
        #|    end
        #|
        #|    local ref = rel:get_value_by_key("ref")
        #|    if ref then
        #|      result['route_ref'] = ref
        #|    end
        #|  end
        #|
        #|  if t == 'route' then
        #|    local role_direction = nil
        #|    local route = rel:get_value_by_key("route")
        #|    if route == 'road' then
        #|      -- process case, where directions set as role
        #|      if is_direction(role) then
        #|        role_direction = role
        #|      end
        #|    end
        #|
        #|    local tag_direction = nil
        #|    local direction = rel:get_value_by_key('direction')
        #|    if direction then
        #|      direction = string.lower(direction)
        #|      if is_direction(direction) then
        #|        tag_direction = direction
        #|      end
        #|    end
        #|
        #|    -- determine direction
        #|    local result_direction = role_direction
        #|    if result_direction == nil and tag_direction ~= '' then
        #|      result_direction = tag_direction
        #|    end
        #|
        #|    if role_direction ~= nil and tag_direction ~= nil and role_direction ~= tag_direction then
        #|      result_direction = nil
        #|      print('WARNING: conflict direction in role of way ' .. way:id() .. ' and direction tag in relation ' .. rel:id())
        #|    end
        #|
        #|
        #|    -- process superrelations
        #|    local super_dir = get_direction_from_superrel(rel, relations)
        #|
        #|    -- check if there are data error
        #|    if (result_direction ~= nil) and (super_dir ~= nil) and (result_direction ~= super_dir) then
        #|      print('ERROR: conflicting relation directions found for way ' .. way:id() .. 
        #|            ' relation direction is ' .. result_direction .. ' superrelation direction is ' .. super_dir)
        #|      result_direction = nil
        #|    elseif result_direction == nil then
        #|      result_direction = super_dir
        #|    end
        #|
        #|    result['route_direction'] = result_direction
        #|
        #|    if role == 'forward' then
        #|      result['route_forward'] = true
        #|    elseif role == 'backward' then
        #|      result['route_forward'] = false
        #|    else
        #|      result['route_forward'] = nil
        #|    end
        #|
        #|    add_extra_data(m)
        #|  end
        #|
        #|  return result
        #|end
        #|
        #|function Relations.process_way_refs(way, relations, result)
        #|  local parsed_rel_list = {}
        #|  local rel_id_list = relations:get_relations(way)
        #|  for i, rel_id in ipairs(rel_id_list) do
        #|    local rel = relations:relation(rel_id)
        #|    parsed_rel_list[i] = Relations.parse_route_relation(rel, way, relations)
        #|  end
        #|
        #|  -- now process relations data
        #|  local matched_refs = nil;
        #|  if result.ref then
        #|    local match_res = Relations.match_to_ref(parsed_rel_list, result.ref)
        #|
        #|    function gen_ref(is_forward)
        #|      local ref = ''
        #|      for _, m in pairs(match_res) do
        #|        if ref ~= '' then
        #|          ref = ref .. '; '
        #|        end
        #|
        #|        local dir = m.dir.forward
        #|        if is_forward == false then
        #|          dir = m.dir.backward
        #|        end
        #|
        #|        if dir then
        #|          ref = ref .. m.ref .. ' $' .. dir
        #|        else
        #|          ref = ref .. m.ref
        #|        end
        #|      end
        #|
        #|      return ref
        #|    end
        #|
        #|    result.forward_ref = gen_ref(true)
        #|    result.backward_ref = gen_ref(false)
        #|  end
        #|end
        #|
        #|return Relations
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/lib/sequence.lua",
      (
        #|-- Sequence of items
        #|-- Ordered, but have to loop through items to check for inclusion.
        #|-- Currently the same as a table.
        #|-- Adds the convenience function append() to append to the sequnce.
        #|
        #|function Sequence(source)
        #|  return source
        #|end
        #|
        #|return Sequence
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/lib/set.lua",
      (
        #|-- Set of items
        #|-- Fast check for inclusion, but unordered.
        #|-- 
        #|-- Instead of having to do:
        #|-- whitelist = { 'apple'=true, 'cherries'=true, 'melons'=true }
        #|-- 
        #|-- you can do:
        #|-- whitelist = Set { 'apple', 'cherries', 'melons' }
        #|--
        #|-- and then use it as:
        #|-- print( whitelist['cherries'] )     => true
        #|
        #|function Set(source)
        #|  set = {}
        #|  if source then
        #|    for i,v in ipairs(source) do
        #|      set[v] = true
        #|    end
        #|  end
        #|  return set
        #|end
        #|
        #|return Set
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/lib/tags.lua",
      (
        #|-- Helpers for searching and parsing tags
        #|
        #|local Tags = {}
        #|
        #|-- return [forward,backward] values for a specific tag.
        #|-- e.g. for maxspeed search forward:
        #|--   maxspeed:forward
        #|--   maxspeed
        #|-- and backward:
        #|--   maxspeed:backward
        #|--   maxspeed
        #|
        #|function Tags.get_forward_backward_by_key(way,data,key)
        #|  local forward = way:get_value_by_key(key .. ':forward')
        #|  local backward = way:get_value_by_key(key .. ':backward')
        #|
        #|  if not forward or not backward then
        #|     local common = way:get_value_by_key(key)
        #|
        #|     if data.is_forward_oneway then
        #|        forward = forward or common
        #|     elseif data.is_reverse_oneway then
        #|        backward = backward or common
        #|     else
        #|        forward = forward or common
        #|        backward = backward or common
        #|     end
        #|  end
        #|
        #|  return forward, backward
        #|end
        #|
        #|-- return [forward,backward] values, searching a
        #|-- prioritized sequence of tags
        #|-- e.g. for the sequence [maxspeed,advisory] search forward:
        #|--   maxspeed:forward
        #|--   maxspeed
        #|--   advisory:forward
        #|--   advisory
        #|-- and for backward:
        #|--   maxspeed:backward
        #|--   maxspeed
        #|--   advisory:backward
        #|--   advisory
        #|
        #|function Tags.get_forward_backward_by_set(way,data,keys)
        #|  local forward, backward
        #|  for i,key in ipairs(keys) do
        #|    if not forward then
        #|      forward = way:get_value_by_key(key .. ':forward')
        #|    end
        #|    if not backward then
        #|      backward = way:get_value_by_key(key .. ':backward')
        #|    end
        #|    if not forward or not backward then
        #|      local common = way:get_value_by_key(key)
        #|      forward = forward or common
        #|      backward = backward or common
        #|    end
        #|    if forward and backward then
        #|      break
        #|    end
        #|  end
        #|
        #|  return forward, backward
        #|end
        #|
        #|-- look through a sequence of keys combined with a prefix
        #|-- e.g. for the sequence [motorcar,motor_vehicle,vehicle] and the prefix 'oneway' search for:
        #|-- oneway:motorcar
        #|-- oneway:motor_vehicle
        #|-- oneway:vehicle
        #|
        #|function Tags.get_value_by_prefixed_sequence(way,seq,prefix)
        #|  local v
        #|  for i,key in ipairs(seq) do
        #|    v = way:get_value_by_key(prefix .. ':' .. key)
        #|    if v then
        #|      return v
        #|    end
        #|  end
        #|end
        #|
        #|-- look through a sequence of keys combined with a postfix
        #|-- e.g. for the sequence [motorcar,motor_vehicle,vehicle] and the postfix 'oneway' search for:
        #|-- motorcar:oneway
        #|-- motor_vehicle:oneway
        #|-- vehicle:oneway
        #|
        #|function Tags.get_value_by_postfixed_sequence(way,seq,postfix)
        #|  local v
        #|  for i,key in ipairs(seq) do
        #|    v = way:get_value_by_key(key .. ':' .. postfix)
        #|    if v then
        #|      return v
        #|    end
        #|  end
        #|end
        #|
        #|-- check if key-value pairs are set in a way and return a
        #|-- corresponding constant if it is. e.g. for this input:
        #|--
        #|-- local speeds = {
        #|--  highway = {
        #|--    residential = 20,
        #|--    primary = 40
        #|--  },
        #|--  amenity = {
        #|--    parking = 10
        #|--  }
        #|-- }
        #|--
        #|-- we would check whether the following key-value combinations
        #|-- are set, and return the corresponding constant:
        #|--
        #|-- highway = residential      => 20
        #|-- highway = primary          => 40
        #|-- amenity = parking          => 10
        #|
        #|function Tags.get_constant_by_key_value(way,lookup)
        #|  for key,set in pairs(lookup) do
        #|    local way_value = way:get_value_by_key(key)
        #|    for value,t in pairs(set) do
        #|      if way_value == value then
        #|        return key,value,t
        #|      end
        #|    end
        #|  end
        #|end
        #|
        #|return Tags
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/lib/traffic_signal.lua",
      (
        #|-- Assigns traffic light value to node as defined by
        #|-- include/extractor/traffic_lights.hpp
        #|
        #|local TrafficSignal = {}
        #|
        #|function TrafficSignal.get_value(node)
        #|    local tag = node:get_value_by_key("highway")
        #|    if "traffic_signals" == tag then
        #|        local direction = node:get_value_by_key("traffic_signals:direction")
        #|        if direction then
        #|            if "forward" == direction then
        #|                return traffic_lights.direction_forward
        #|            end
        #|            if "backward" == direction then
        #|                return traffic_lights.direction_reverse
        #|            end
        #|        end
        #|        -- return traffic_lights.direction_all
        #|        return true
        #|    end
        #|    -- return traffic_lights.none
        #|    return false
        #|end
        #|
        #|return TrafficSignal
        #|
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/lib/utils.lua",
      (
        #|-- Profile functions to implement common algorithms of data processing
        #|--
        #|-- You can run a selection you find useful in your profile,
        #|-- or do you own processing if/when required.
        #|
        #|Utils = {}
        #|
        #|-- split string 'a; b; c' to table with values ['a', 'b', 'c']
        #|-- so it use just one separator ';'
        #|function Utils.string_list_tokens(str)
        #|  result = {}
        #|  local idx = 0
        #|  for s in str.gmatch(str, "([^;]*)") do
        #|    if s ~= nil and s ~= '' then
        #|      idx = idx + 1
        #|      result[idx] = s:gsub("^%s*(.-)%s*$", "%1")
        #|    end
        #|  end
        #|
        #|  return result
        #|end
        #|
        #|-- same as Utils.StringListTokens, but with many possible separators:
        #|-- ',' | ';' | ' '| '(' | ')'
        #|function Utils.tokenize_common(str)
        #|  result = {}
        #|  local idx = 0
        #|  for s in str.gmatch(str, "%S+") do
        #|    if s ~= nil and s ~= '' then
        #|      idx = idx + 1
        #|      result[idx] = s:gsub("^%s*(.-)%s*$", "%1")
        #|    end
        #|  end
        #|
        #|  return result
        #|end
        #|
        #|-- returns true, if string contains a number
        #|function Utils.is_number(str)
        #|  return (tonumber(str) ~= nil)
        #|end
        #|
        #|return Utils
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/lib/way_handlers.lua",
      (
        #|-- Profile handlers dealing with various aspects of tag parsing
        #|--
        #|-- You can run a selection you find useful in your profile,
        #|-- or do you own processing if/when required.
        #|
        #|
        #|local get_turn_lanes = require("lib/guidance").get_turn_lanes
        #|local set_classification = require("lib/guidance").set_classification
        #|local get_destination = require("lib/destination").get_destination
        #|local Tags = require('lib/tags')
        #|local Measure = require("lib/measure")
        #|local resolve_access = require("lib/access").resolve_access
        #|
        #|WayHandlers = {}
        #|
        #|-- check that way has at least one tag that could imply routability-
        #|-- we store the checked tags in data, to avoid fetching again later
        #|function WayHandlers.tag_prefetch(profile,way,result,data)
        #|  for key,v in pairs(profile.prefetch) do
        #|    data[key] = way:get_value_by_key( key )
        #|  end
        #|
        #|  return next(data) ~= nil
        #|end
        #|
        #|-- set default mode
        #|function WayHandlers.default_mode(profile,way,result,data)
        #|  result.forward_mode = profile.default_mode
        #|  result.backward_mode = profile.default_mode
        #|end
        #|
        #|-- handles name, including ref and pronunciation
        #|function WayHandlers.names(profile,way,result,data)
        #|  -- parse the remaining tags
        #|  local name = way:get_value_by_key("name")
        #|  local pronunciation = way:get_value_by_key("name:pronunciation")
        #|  local ref = way:get_value_by_key("ref")
        #|  local exits = way:get_value_by_key("junction:ref")
        #|
        #|  -- Set the name that will be used for instructions
        #|  if name then
        #|    result.name = name
        #|  else
        #|    -- Fallback for unnamed sidewalks and sidepaths
        #|    -- Use is_sidepath:of:name or street:name when way is marked as a sidepath
        #|    local sidepath_name = way:get_value_by_key("is_sidepath:of:name") or
        #|                          way:get_value_by_key("street:name")
        #|    if sidepath_name then
        #|      local highway = way:get_value_by_key("highway")
        #|      local footway = way:get_value_by_key("footway")
        #|      local cycleway = way:get_value_by_key("cycleway")
        #|      local is_sidepath = way:get_value_by_key("is_sidepath")
        #|      -- Only apply to footway/cycleway/path highway types
        #|      if highway == "footway" or highway == "cycleway" or highway == "path" then
        #|        if footway == "sidewalk" or cycleway == "sidepath" or is_sidepath == "yes" then
        #|          result.name = sidepath_name
        #|        end
        #|      end
        #|    end
        #|  end
        #|
        #|  if ref then
        #|    result.ref = canonicalizeStringList(ref, ";")
        #|  end
        #|
        #|  if pronunciation then
        #|    result.pronunciation = pronunciation
        #|  end
        #|
        #|  if exits then
        #|    result.exits = canonicalizeStringList(exits, ";")
        #|  end
        #|end
        #|
        #|-- junctions
        #|function WayHandlers.roundabouts(profile,way,result,data)
        #|  local junction = way:get_value_by_key("junction");
        #|
        #|  if junction == "roundabout" then
        #|    result.roundabout = true
        #|  end
        #|
        #|  -- See Issue 3361: roundabout-shaped not following roundabout rules.
        #|  -- This will get us "At Strausberger Platz do Maneuver X" instead of multiple quick turns.
        #|  -- In a new API version we can think of having a separate type passing it through to the user.
        #|  if junction == "circular" then
        #|    result.circular = true
        #|  end
        #|end
        #|
        #|-- determine if this way can be used as a start/end point for routing
        #|function WayHandlers.startpoint(profile,way,result,data)
        #|  -- if profile specifies set of allowed start modes, then check for that
        #|  -- otherwise require default mode
        #|  if profile.allowed_start_modes then
        #|    result.is_startpoint = profile.allowed_start_modes[result.forward_mode] == true or
        #|                           profile.allowed_start_modes[result.backward_mode] == true
        #|  else
        #|    result.is_startpoint = result.forward_mode == profile.default_mode or
        #|                           result.backward_mode == profile.default_mode
        #|  end
        #|  -- highway=service and access tags check
        #|  local is_service = data.highway == "service"
        #|  if is_service then
        #|    if profile.service_access_tag_blacklist[data.forward_access] then
        #|      result.is_startpoint = false
        #|    end
        #|  end
        #|end
        #|
        #|-- handle turn lanes
        #|function WayHandlers.turn_lanes(profile,way,result,data)
        #|  local forward, backward = get_turn_lanes(way,data)
        #|
        #|  if forward then
        #|    result.turn_lanes_forward = forward
        #|  end
        #|
        #|  if backward then
        #|    result.turn_lanes_backward = backward
        #|  end
        #|end
        #|
        #|-- set the road classification based on guidance globals configuration
        #|function WayHandlers.classification(profile,way,result,data)
        #|  set_classification(data.highway,result,way)
        #|end
        #|
        #|-- handle destination tags
        #|function WayHandlers.destinations(profile,way,result,data)
        #|  if data.is_forward_oneway or data.is_reverse_oneway then
        #|    local destination = get_destination(way, data.is_forward_oneway)
        #|    result.destinations = canonicalizeStringList(destination, ",")
        #|  end
        #|end
        #|
        #|-- handling ferries and piers
        #|function WayHandlers.ferries(profile,way,result,data)
        #|  local route = data.route
        #|  if route then
        #|    local route_speed = profile.route_speeds[route]
        #|    if route_speed and route_speed > 0 then
        #|     local duration  = way:get_value_by_key("duration")
        #|     if duration and durationIsValid(duration) then
        #|       result.duration = math.max( parseDuration(duration), 1 )
        #|     end
        #|     result.forward_mode = mode.ferry
        #|     result.backward_mode = mode.ferry
        #|     result.forward_speed = route_speed
        #|     result.backward_speed = route_speed
        #|    end
        #|  end
        #|end
        #|
        #|-- handling movable bridges
        #|function WayHandlers.movables(profile,way,result,data)
        #|  local bridge = data.bridge
        #|  if bridge then
        #|    local bridge_speed = profile.bridge_speeds[bridge]
        #|    if bridge_speed and bridge_speed > 0 then
        #|      local capacity_car = way:get_value_by_key("capacity:car")
        #|      if capacity_car ~= 0 then
        #|        result.forward_mode = profile.default_mode
        #|        result.backward_mode = profile.default_mode
        #|        local duration  = way:get_value_by_key("duration")
        #|        if duration and durationIsValid(duration) then
        #|          result.duration = math.max( parseDuration(duration), 1 )
        #|        else
        #|          result.forward_speed = bridge_speed
        #|          result.backward_speed = bridge_speed
        #|        end
        #|      end
        #|    end
        #|  end
        #|end
        #|
        #|-- service roads
        #|function WayHandlers.service(profile,way,result,data)
        #|  local service = way:get_value_by_key("service")
        #|  if service then
        #|    -- Set don't allow access to certain service roads
        #|    if profile.service_tag_forbidden[service] then
        #|      result.forward_mode = mode.inaccessible
        #|      result.backward_mode = mode.inaccessible
        #|      return false
        #|    end
        #|  end
        #|end
        #|
        #|-- all lanes restricted to hov vehicles?
        #|function WayHandlers.has_all_designated_hov_lanes(lanes)
        #|  if not lanes then
        #|    return false
        #|  end
        #|  -- This gmatch call effectively splits the string on | chars.
        #|  -- we append an extra | to the end so that we can match the final part
        #|  for lane in (lanes .. '|'):gmatch("([^|]*)|") do
        #|    if lane and lane ~= "designated" then
        #|      return false
        #|    end
        #|  end
        #|  return true
        #|end
        #|
        #|-- handle high occupancy vehicle tags
        #|function WayHandlers.hov(profile,way,result,data)
        #|  -- respect user-preference for HOV
        #|  if not profile.avoid.hov_lanes then
        #|    return
        #|  end
        #|
        #|  local hov = way:get_value_by_key("hov")
        #|    if "designated" == hov then
        #|      result.forward_restricted = true
        #|      result.backward_restricted = true
        #|  end
        #|
        #|  data.hov_lanes_forward, data.hov_lanes_backward = Tags.get_forward_backward_by_key(way,data,'hov:lanes')
        #|  local all_hov_forward = WayHandlers.has_all_designated_hov_lanes(data.hov_lanes_forward)
        #|  local all_hov_backward = WayHandlers.has_all_designated_hov_lanes(data.hov_lanes_backward)
        #|
        #|  -- in this case we will use turn penalties instead of filtering out
        #|  if profile.properties.weight_name == 'routability' then
        #|    if (all_hov_forward) then
        #|      result.forward_restricted = true
        #|    end
        #|    if (all_hov_backward) then
        #|      result.backward_restricted = true
        #|    end
        #|    return
        #|  end
        #|
        #|  -- filter out ways where all lanes are hov only
        #|  if all_hov_forward then
        #|    result.forward_mode = mode.inaccessible
        #|  end
        #|  if all_hov_backward then
        #|    result.backward_mode = mode.inaccessible
        #|  end
        #|end
        #|
        #|
        #|-- set highway and access classification by user preference
        #|function WayHandlers.way_classification_for_turn(profile,way,result,data)
        #|  local highway = way:get_value_by_key("highway")
        #|  local access = way:get_value_by_key("access")
        #|
        #|  if highway and profile.highway_turn_classification[highway] then
        #|    assert(profile.highway_turn_classification[highway] < 16, "highway_turn_classification must be smaller than 16")
        #|    result.highway_turn_classification = profile.highway_turn_classification[highway]
        #|  end
        #|  if access and profile.access_turn_classification[access] then
        #|    assert(profile.access_turn_classification[access] < 16, "access_turn_classification must be smaller than 16")
        #|    result.access_turn_classification = profile.access_turn_classification[access]
        #|  end
        #|end
        #|
        #|
        #|-- check accessibility by traversing our access tag hierarchy
        #|function WayHandlers.access(profile,way,result,data)
        #|  data.forward_access, data.backward_access =
        #|    Tags.get_forward_backward_by_set(way,data,profile.access_tags_hierarchy)
        #|
        #|  data.forward_access = resolve_access(data.forward_access, profile)
        #|  data.backward_access = resolve_access(data.backward_access, profile)
        #|
        #|  -- only allow a subset of roads to be treated as restricted
        #|  if profile.restricted_highway_whitelist[data.highway] then
        #|      if profile.restricted_access_tag_list[data.forward_access] then
        #|          result.forward_restricted = true
        #|      end
        #|
        #|      if profile.restricted_access_tag_list[data.backward_access] then
        #|          result.backward_restricted = true
        #|      end
        #|  end
        #|
        #|  -- blacklist access tags that aren't marked as restricted
        #|  if profile.access_tag_blacklist[data.forward_access] and not result.forward_restricted then
        #|    result.forward_mode = mode.inaccessible
        #|  end
        #|
        #|  if profile.access_tag_blacklist[data.backward_access] and not result.backward_restricted then
        #|    result.backward_mode = mode.inaccessible
        #|  end
        #|
        #|  if result.forward_mode == mode.inaccessible and result.backward_mode == mode.inaccessible then
        #|    return false
        #|  end
        #|end
        #|
        #|-- handle speed (excluding maxspeed)
        #|function WayHandlers.speed(profile,way,result,data)
        #|  if result.forward_speed ~= -1 then
        #|    return        -- abort if already set, eg. by a route
        #|  end
        #|
        #|  local key,value,speed = Tags.get_constant_by_key_value(way,profile.speeds)
        #|
        #|  if speed then
        #|    -- set speed by way type
        #|    result.forward_speed = speed
        #|    result.backward_speed = speed
        #|  else
        #|    -- Set the avg speed on ways that are marked accessible
        #|    if profile.access_tag_whitelist[data.forward_access] then
        #|      result.forward_speed = profile.default_speed
        #|    elseif data.forward_access and not profile.access_tag_blacklist[data.forward_access] then
        #|      result.forward_speed = profile.default_speed -- fallback to the avg speed if access tag is not blacklisted
        #|    elseif not data.forward_access and data.backward_access then
        #|       result.forward_mode = mode.inaccessible
        #|    end
        #|
        #|    if profile.access_tag_whitelist[data.backward_access] then
        #|      result.backward_speed = profile.default_speed
        #|    elseif data.backward_access and not profile.access_tag_blacklist[data.backward_access] then
        #|      result.backward_speed = profile.default_speed -- fallback to the avg speed if access tag is not blacklisted
        #|    elseif not data.backward_access and data.forward_access then
        #|       result.backward_mode = mode.inaccessible
        #|    end
        #|  end
        #|
        #|  if result.forward_speed == -1 and result.backward_speed == -1 and result.duration <= 0 then
        #|    return false
        #|  end
        #|end
        #|
        #|-- add class information
        #|function WayHandlers.classes(profile,way,result,data)
        #|    if not profile.classes then
        #|        return
        #|    end
        #|
        #|    local allowed_classes = Set {}
        #|    for k, v in pairs(profile.classes) do
        #|        allowed_classes[v] = true
        #|    end
        #|
        #|    local forward_toll, backward_toll = Tags.get_forward_backward_by_key(way, data, "toll")
        #|    local forward_route, backward_route = Tags.get_forward_backward_by_key(way, data, "route")
        #|    local tunnel = way:get_value_by_key("tunnel")
        #|
        #|    if allowed_classes["tunnel"] and tunnel and tunnel ~= "no" then
        #|      result.forward_classes["tunnel"] = true
        #|      result.backward_classes["tunnel"] = true
        #|    end
        #|
        #|    if allowed_classes["toll"] and forward_toll == "yes" then
        #|        result.forward_classes["toll"] = true
        #|    end
        #|    if allowed_classes["toll"] and backward_toll == "yes" then
        #|        result.backward_classes["toll"] = true
        #|    end
        #|
        #|    if allowed_classes["ferry"] and forward_route == "ferry" then
        #|        result.forward_classes["ferry"] = true
        #|    end
        #|    if allowed_classes["ferry"] and backward_route == "ferry" then
        #|        result.backward_classes["ferry"] = true
        #|    end
        #|
        #|    if allowed_classes["restricted"] and result.forward_restricted then
        #|        result.forward_classes["restricted"] = true
        #|    end
        #|    if allowed_classes["restricted"] and result.backward_restricted then
        #|        result.backward_classes["restricted"] = true
        #|    end
        #|
        #|    if allowed_classes["motorway"] and (data.highway == "motorway" or data.highway == "motorway_link") then
        #|        result.forward_classes["motorway"] = true
        #|        result.backward_classes["motorway"] = true
        #|    end
        #|end
        #|
        #|-- reduce speed on bad surfaces
        #|function WayHandlers.surface(profile,way,result,data)
        #|  local surface = way:get_value_by_key("surface")
        #|  local tracktype = way:get_value_by_key("tracktype")
        #|  local smoothness = way:get_value_by_key("smoothness")
        #|
        #|  if surface and profile.surface_speeds[surface] then
        #|    result.forward_speed = math.min(profile.surface_speeds[surface], result.forward_speed)
        #|    result.backward_speed = math.min(profile.surface_speeds[surface], result.backward_speed)
        #|  end
        #|  if tracktype and profile.tracktype_speeds[tracktype] then
        #|    result.forward_speed = math.min(profile.tracktype_speeds[tracktype], result.forward_speed)
        #|    result.backward_speed = math.min(profile.tracktype_speeds[tracktype], result.backward_speed)
        #|  end
        #|  if smoothness and profile.smoothness_speeds[smoothness] then
        #|    result.forward_speed = math.min(profile.smoothness_speeds[smoothness], result.forward_speed)
        #|    result.backward_speed = math.min(profile.smoothness_speeds[smoothness], result.backward_speed)
        #|  end
        #|end
        #|
        #|-- scale speeds to get better average driving times
        #|function WayHandlers.penalties(profile,way,result,data)
        #|  -- heavily penalize a way tagged with all HOV lanes
        #|  -- in order to only route over them if there is no other option
        #|  local service_penalty = 1.0
        #|  local service = way:get_value_by_key("service")
        #|  if service and profile.service_penalties[service] then
        #|    service_penalty = profile.service_penalties[service]
        #|  end
        #|
        #|  local width_penalty = 1.0
        #|  local width = Measure.get_max_width(way:get_value_by_key("width"))
        #|  local lanes = math.huge
        #|
        #|  local lanes_string = way:get_value_by_key("lanes")
        #|  if lanes_string and tonumber(lanes_string:match("%d*")) then
        #|    lanes = tonumber(lanes_string:match("%d*"))
        #|  end
        #|
        #|  local is_bidirectional = result.forward_mode ~= mode.inaccessible and
        #|                           result.backward_mode ~= mode.inaccessible
        #|
        #|  -- Apply penalty for roads with no lane markings (on bidirectional roads)
        #|  local lane_markings = way:get_value_by_key("lane_markings")
        #|  if lane_markings == "no" and is_bidirectional then
        #|    width_penalty = profile.lane_markings_penalty
        #|  end
        #|
        #|  if width and is_bidirectional then
        #|    if width <= 3 then
        #|      width_penalty = 0.5
        #|    elseif width < 4 then
        #|      width_penalty = 0.6
        #|    elseif width < 5 then
        #|      width_penalty = 0.75
        #|    elseif width < 6 then
        #|      width_penalty = 0.8
        #|    end
        #|  end
        #|
        #|  if lanes <= 1 and is_bidirectional then
        #|    width_penalty = 0.5
        #|  end
        #|
        #|  -- Handle high frequency reversible oneways (think traffic signal controlled, changing direction every 15 minutes).
        #|  -- Scaling speed to take average waiting time into account plus some more for start / stop.
        #|  local alternating_penalty = 1.0
        #|  if data.oneway == "alternating" then
        #|    alternating_penalty = 0.4
        #|  end
        #|
        #|  local sideroad_penalty = 1.0
        #|  data.sideroad = way:get_value_by_key("side_road")
        #|  if "yes" == data.sideroad or "rotary" == data.sideroad then
        #|    sideroad_penalty = profile.side_road_multiplier
        #|  end
        #|
        #|  local priority_forward_penalty = 1.0
        #|  local priority_backward_penalty = 1.0
        #|  if profile.priority_penalty then
        #|    -- priority_penalty scales the disadvantaged direction's per-direction rate (speed).
        #|    -- A value < 1 reduces that direction's rate, which increases its routing weight
        #|    -- because weight is computed as duration / rate.
        #|    local priority = way:get_value_by_key("priority")
        #|    if priority == "forward" then
        #|      priority_backward_penalty = profile.priority_penalty
        #|    elseif priority == "backward" then
        #|      priority_forward_penalty = profile.priority_penalty
        #|    end
        #|  end
        #|
        #|  local forward_penalty = math.min(service_penalty, width_penalty, alternating_penalty, sideroad_penalty, priority_forward_penalty)
        #|  local backward_penalty = math.min(service_penalty, width_penalty, alternating_penalty, sideroad_penalty, priority_backward_penalty)
        #|
        #|  if profile.properties.weight_name == 'routability' then
        #|    if result.forward_speed > 0 then
        #|      result.forward_rate = (result.forward_speed * forward_penalty) / 3.6
        #|    end
        #|    if result.backward_speed > 0 then
        #|      result.backward_rate = (result.backward_speed * backward_penalty) / 3.6
        #|    end
        #|    if result.duration > 0 then
        #|      -- Only set a bidirectional weight when penalties are equal.
        #|      -- When forward/backward penalties differ (directional penalty), avoid setting result.weight,
        #|      -- so the extractor uses per-direction rates (forward_rate/backward_rate) to compute weights.
        #|      if forward_penalty == backward_penalty then
        #|        result.weight = result.duration / forward_penalty
        #|      end
        #|    end
        #|  end
        #|end
        #|
        #|-- maxspeed and advisory maxspeed
        #|function WayHandlers.maxspeed(profile,way,result,data)
        #|  local keys = Sequence {  'maxspeed:advisory', 'maxspeed', 'source:maxspeed', 'maxspeed:type' }
        #|  local forward, backward = Tags.get_forward_backward_by_set(way,data,keys)
        #|  forward = WayHandlers.parse_maxspeed(forward,profile)
        #|  backward = WayHandlers.parse_maxspeed(backward,profile)
        #|
        #|  if forward and forward > 0 then
        #|    result.forward_speed = forward * profile.speed_reduction
        #|  end
        #|
        #|  if backward and backward > 0 then
        #|    result.backward_speed = backward * profile.speed_reduction
        #|  end
        #|end
        #|
        #|function WayHandlers.parse_maxspeed(source,profile)
        #|  if not source then
        #|    return 0
        #|  end
        #|
        #|  local n = Measure.get_max_speed(source)
        #|  if not n then
        #|    -- parse maxspeed like FR:urban
        #|    source = string.lower(source)
        #|    n = profile.maxspeed_table[source]
        #|    if not n then
        #|      local highway_type = string.match(source, "%a%a:(%a+)")
        #|      n = profile.maxspeed_table_default[highway_type]
        #|      if not n then
        #|        n = 0
        #|      end
        #|    end
        #|  end
        #|  return n
        #|end
        #|
        #|-- handle maxheight tags
        #|function WayHandlers.handle_height(profile,way,result,data)
        #|  local keys = Sequence { 'maxheight:physical', 'maxheight' }
        #|  local forward, backward = Tags.get_forward_backward_by_set(way,data,keys)
        #|  forward = Measure.get_max_height(forward,way)
        #|  backward = Measure.get_max_height(backward,way)
        #|
        #|  if forward and forward < profile.vehicle_height then
        #|    result.forward_mode = mode.inaccessible
        #|  end
        #|
        #|  if backward and backward < profile.vehicle_height then
        #|    result.backward_mode = mode.inaccessible
        #|  end
        #|end
        #|
        #|-- handle maxwidth tags
        #|function WayHandlers.handle_width(profile,way,result,data)
        #|  local keys = Sequence { 'maxwidth:physical', 'maxwidth', 'width', 'est_width' }
        #|  local forward, backward = Tags.get_forward_backward_by_set(way,data,keys)
        #|  local narrow = way:get_value_by_key('narrow')
        #|
        #|  if ((forward and forward == 'narrow') or (narrow and narrow == 'yes')) and profile.vehicle_width > 2.2 then
        #|    result.forward_mode = mode.inaccessible
        #|  elseif forward then
        #|    forward = Measure.get_max_width(forward)
        #|    if forward and forward <= profile.vehicle_width then
        #|      result.forward_mode = mode.inaccessible
        #|    end
        #|  end
        #|
        #|  if ((backward and backward == 'narrow') or (narrow and narrow == 'yes')) and profile.vehicle_width > 2.2 then
        #|    result.backward_mode = mode.inaccessible
        #|  elseif backward then
        #|    backward = Measure.get_max_width(backward)
        #|    if backward and backward <= profile.vehicle_width then
        #|      result.backward_mode = mode.inaccessible
        #|    end
        #|  end
        #|end
        #|
        #|-- handle maxweight tags
        #|function WayHandlers.handle_weight(profile,way,result,data)
        #|  local keys = Sequence { 'maxweightrating', 'maxweight' }
        #|  local forward, backward = Tags.get_forward_backward_by_set(way,data,keys)
        #|  forward = Measure.get_max_weight(forward)
        #|  backward = Measure.get_max_weight(backward)
        #|
        #|  if forward and forward < profile.vehicle_weight then
        #|    result.forward_mode = mode.inaccessible
        #|  end
        #|
        #|  if backward and backward < profile.vehicle_weight then
        #|    result.backward_mode = mode.inaccessible
        #|  end
        #|end
        #|
        #|-- handle maxlength tags
        #|function WayHandlers.handle_length(profile,way,result,data)
        #|  local keys = Sequence { 'maxlength' }
        #|  local forward, backward = Tags.get_forward_backward_by_set(way,data,keys)
        #|  forward = Measure.get_max_length(forward)
        #|  backward = Measure.get_max_length(backward)
        #|
        #|  if forward and forward < profile.vehicle_length then
        #|    result.forward_mode = mode.inaccessible
        #|  end
        #|
        #|  if backward and backward < profile.vehicle_length then
        #|    result.backward_mode = mode.inaccessible
        #|  end
        #|end
        #|
        #|-- handle oneways tags
        #|function WayHandlers.oneway(profile,way,result,data)
        #|  if not profile.oneway_handling then
        #|    return
        #|  end
        #|
        #|  local oneway
        #|  if profile.oneway_handling == true then
        #|    oneway = Tags.get_value_by_prefixed_sequence(way,profile.restrictions,'oneway') or way:get_value_by_key("oneway")
        #|  elseif profile.oneway_handling == 'specific' then
        #|    oneway = Tags.get_value_by_prefixed_sequence(way,profile.restrictions,'oneway')
        #|  elseif profile.oneway_handling == 'conditional' then
        #|    -- Following code assumes that `oneway` and `oneway:conditional` tags have opposite values and takes weakest (always `no`).
        #|    -- So if we will have:
        #|    -- oneway=yes, oneway:conditional=no @ (condition1)
        #|    -- oneway=no, oneway:conditional=yes @ (condition2)
        #|    -- condition1 will be always true and condition2 will be always false.
        #|    if way:get_value_by_key("oneway:conditional") then
        #|        oneway = "no"
        #|    else
        #|        oneway = Tags.get_value_by_prefixed_sequence(way,profile.restrictions,'oneway') or way:get_value_by_key("oneway")
        #|    end
        #|  end
        #|
        #|  data.oneway = oneway
        #|
        #|  if oneway == "-1" then
        #|    data.is_reverse_oneway = true
        #|    result.forward_mode = mode.inaccessible
        #|  elseif oneway == "yes" or
        #|         oneway == "1" or
        #|         oneway == "true" then
        #|    data.is_forward_oneway = true
        #|    result.backward_mode = mode.inaccessible
        #|  elseif profile.oneway_handling == true then
        #|    local junction = way:get_value_by_key("junction")
        #|    if data.highway == "motorway" or
        #|       junction == "roundabout" or
        #|       junction == "circular" then
        #|      if oneway ~= "no" then
        #|        -- implied oneway
        #|        data.is_forward_oneway = true
        #|        result.backward_mode = mode.inaccessible
        #|      end
        #|    end
        #|  end
        #|end
        #|
        #|function WayHandlers.weights(profile,way,result,data)
        #|  if profile.properties.weight_name == 'distance' then
        #|    result.weight = -1
        #|     -- set weight rates to 1 for the distance weight, edge weights are distance / rate
        #|    if (result.forward_mode ~= mode.inaccessible and result.forward_speed > 0) then
        #|       result.forward_rate = 1
        #|    end
        #|    if (result.backward_mode ~= mode.inaccessible and result.backward_speed > 0) then
        #|       result.backward_rate = 1
        #|    end
        #|  end
        #|end
        #|
        #|
        #|-- handle general avoid rules
        #|
        #|function WayHandlers.avoid_ways(profile,way,result,data)
        #|  if profile.avoid[data.highway] then
        #|    return false
        #|  end
        #|end
        #|
        #|-- handle various that can block access
        #|function WayHandlers.blocked_ways(profile,way,result,data)
        #|
        #|  -- areas
        #|  if profile.avoid.area and way:get_value_by_key("area") == "yes" then
        #|    return false
        #|  end
        #|
        #|  -- toll roads
        #|  if profile.avoid.toll and way:get_value_by_key("toll") == "yes" then
        #|    return false
        #|  end
        #|
        #|  -- don't route over steps
        #|  if profile.avoid.steps and data.highway == "steps" then
        #|    return false
        #|  end
        #|
        #|  -- construction
        #|  -- TODO if highway is valid then we shouldn't check railway, and vica versa
        #|  if profile.avoid.construction and (data.highway == 'construction' or way:get_value_by_key('railway') == 'construction') then
        #|    return false
        #|  end
        #|
        #|  -- motorroad
        #|  if profile.avoid.motorroad and way:get_value_by_key("motorroad") == "yes" then
        #|    return false
        #|  end
        #|
        #|  -- In addition to the highway=construction tag above handle the construction=* tag
        #|  -- http://wiki.openstreetmap.org/wiki/Key:construction
        #|  -- https://taginfo.openstreetmap.org/keys/construction#values
        #|  if profile.avoid.construction then
        #|    local construction = way:get_value_by_key('construction')
        #|
        #|    -- Of course there are negative tags to handle, too
        #|    if construction and not profile.construction_whitelist[construction] then
        #|      return false
        #|    end
        #|  end
        #|
        #|  -- Not only are there multiple construction tags there is also a proposed=* tag.
        #|  -- http://wiki.openstreetmap.org/wiki/Key:proposed
        #|  -- https://taginfo.openstreetmap.org/keys/proposed#values
        #|  if profile.avoid.proposed and way:get_value_by_key('proposed') then
        #|    -- Only block if the highway itself is 'proposed' (road not yet built).
        #|    -- A road with a real highway type and a proposed upgrade tag (e.g. highway=tertiary,
        #|    -- proposed=secondary) is a real, routable road -- the proposed tag is implicitly ignored.
        #|    if not data.highway or data.highway == 'proposed' then
        #|      return false
        #|    end
        #|  end
        #|
        #|  -- Reversible oneways change direction with low frequency (think twice a day):
        #|  -- do not route over these at all at the moment because of time dependence.
        #|  -- Note: alternating (high frequency) oneways are handled below with penalty.
        #|  if profile.avoid.reversible and way:get_value_by_key("oneway") == "reversible" then
        #|    return false
        #|  end
        #|
        #|  -- impassables
        #|  if profile.avoid.impassable  then
        #|    if way:get_value_by_key("impassable") == "yes" then
        #|      return false
        #|    end
        #|
        #|    if way:get_value_by_key("status") == "impassable" then
        #|      return false
        #|    end
        #|  end
        #|end
        #|
        #|-- Apply vehicle-specific maximum speed cap
        #|-- This handler ensures that no derived speed exceeds the vehicle_max_speed
        #|-- if it is defined in the profile. When vehicle_max_speed is nil, no capping occurs.
        #|function WayHandlers.vehicle_speed_cap(profile,way,result,data)
        #|  if profile.vehicle_max_speed then
        #|    if result.forward_speed and result.forward_speed > 0 then
        #|      result.forward_speed = math.min(result.forward_speed, profile.vehicle_max_speed)
        #|    end
        #|    if result.backward_speed and result.backward_speed > 0 then
        #|      result.backward_speed = math.min(result.backward_speed, profile.vehicle_max_speed)
        #|    end
        #|  end
        #|end
        #|
        #|-- Resolve which side of the road a way is driven on, most specific source
        #|-- first: the way's own tag, then a driving_side property from
        #|-- --location-dependent-data, then an explicit profile-wide setting, then the
        #|-- driving side index built from the way's coordinates.
        #|--
        #|-- A profile that sets left_hand_driving either way is making a deliberate
        #|-- statement and outranks the index. Leaving it unset is what lets the index
        #|-- answer, which is why the shipped profiles do not set it.
        #|function WayHandlers.driving_side(profile, way, result, data)
        #|   local driving_side = way:get_value_by_key('driving_side')
        #|   if driving_side == nil then
        #|      driving_side = way:get_location_tag('driving_side')
        #|   end
        #|
        #|   if driving_side == 'left' then
        #|      result.is_left_hand_driving = true
        #|      return
        #|   elseif driving_side == 'right' then
        #|      result.is_left_hand_driving = false
        #|      return
        #|   end
        #|
        #|   if profile.properties.left_hand_driving ~= nil then
        #|      result.is_left_hand_driving = profile.properties.left_hand_driving
        #|      return
        #|   end
        #|
        #|   result.is_left_hand_driving = way:is_left_hand_traffic() == true
        #|end
        #|
        #|-- Handle conveying tag on escalators and moving walkways
        #|-- The conveying tag indicates the direction of movement on a conveyor device
        #|-- Only applies to highway=steps (escalators) and highway=footway (moving walkways)
        #|-- conveying=forward: movement in way direction only (block backward unless oneway=no)
        #|-- conveying=backward: movement opposite to way direction only (block forward unless oneway=no)
        #|-- conveying=reversible: movement can go either direction
        #|-- Escalators and moving walkways are directional and block travel in the opposite direction
        #|function WayHandlers.conveying(profile, way, result, data)
        #|  local conveying = way:get_value_by_key("conveying")
        #|
        #|  if not conveying or conveying == "yes" or conveying == "reversible" then
        #|    return
        #|  end
        #|
        #|  local highway = data.highway
        #|  if highway ~= "steps" and highway ~= "footway" then
        #|    return
        #|  end
        #|
        #|  local oneway = data.oneway or way:get_value_by_key("oneway")
        #|  local allow_reverse = oneway == "no"
        #|  if conveying == "forward" then
        #|    -- Block backward travel unless explicitly allowed by oneway=no
        #|    if not allow_reverse then
        #|      result.backward_mode = mode.inaccessible
        #|    end
        #|  elseif conveying == "backward" then
        #|    -- Block forward travel unless explicitly allowed by oneway=no
        #|    if not allow_reverse then
        #|      result.forward_mode = mode.inaccessible
        #|    end
        #|  end
        #|end
        #|
        #|
        #|-- Call a sequence of handlers, aborting in case a handler returns false. Example:
        #|--
        #|-- handlers = Sequence {
        #|--   WayHandlers.tag_prefetch,
        #|--   WayHandlers.default_mode,
        #|--   WayHandlers.blocked_ways,
        #|--   WayHandlers.access,
        #|--   WayHandlers.speed,
        #|--   WayHandlers.names
        #|-- }
        #|--
        #|-- WayHandlers.run(handlers,way,result,data,profile)
        #|--
        #|-- Each method in the list will be called on the WayHandlers object.
        #|-- All handlers must accept the parameteres (profile, way, result, data, relations) and return false
        #|-- if the handler chain should be aborted.
        #|-- To ensure the correct order of method calls, use a Sequence of handler names.
        #|
        #|function WayHandlers.run(profile, way, result, data, handlers, relations)
        #|  for i,handler in ipairs(handlers) do
        #|    if handler(profile, way, result, data, relations) == false then
        #|      return false
        #|    end
        #|  end
        #|end
        #|
        #|return WayHandlers
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/rasterbot.lua",
      (
        #|-- Rasterbot profile
        #|
        #|api_version = 2
        #|
        #|function setup()
        #|  local raster_path = os.getenv('OSRM_RASTER_SOURCE') or "rastersource.asc"
        #|
        #|  return {
        #|    properties = {
        #|      force_split_edges = true,
        #|      process_call_tagless_node = false,
        #|    },
        #|    
        #|    raster_source = raster:load(
        #|      raster_path,
        #|      0,    -- lon_min
        #|      0.1,  -- lon_max
        #|      0,    -- lat_min
        #|      0.1,  -- lat_max
        #|      5,    -- nrows
        #|      4     -- ncols
        #|    )
        #|  }
        #|end
        #|
        #|-- Minimalist process_ways in order to test source_ and process_segments
        #|function process_way (profile, way, result)
        #|  local highway = way:get_value_by_key("highway")
        #|  local name = way:get_value_by_key("name")
        #|
        #|  if name then
        #|    result.name = name
        #|  end
        #|
        #|  result.forward_mode = mode.cycling
        #|  result.backward_mode = mode.cycling
        #|
        #|  result.forward_speed = 15
        #|  result.backward_speed = 15
        #|end
        #|
        #|function process_segment (profile, segment)
        #|  local sourceData = raster:query(profile.raster_source, segment.source.lon, segment.source.lat)
        #|  local targetData = raster:query(profile.raster_source, segment.target.lon, segment.target.lat)
        #|  io.write("evaluating segment: " .. sourceData.datum .. " " .. targetData.datum .. "\n")
        #|  local invalid = sourceData.invalid_data()
        #|  local scaled_weight = segment.weight
        #|  local scaled_duration = segment.duration
        #|
        #|  if sourceData.datum ~= invalid and targetData.datum ~= invalid then
        #|    local slope = (targetData.datum - sourceData.datum) / segment.distance
        #|    scaled_weight = scaled_weight / (1.0 - (slope * 5.0))
        #|    scaled_duration = scaled_duration / (1.0 - (slope * 5.0))
        #|    io.write("   slope: " .. slope .. "\n")
        #|    io.write("   was weight: " .. segment.weight .. "\n")
        #|    io.write("   new weight: " .. scaled_weight .. "\n")
        #|    io.write("   was duration: " .. segment.duration .. "\n")
        #|    io.write("   new duration: " .. scaled_duration .. "\n")
        #|  end
        #|
        #|  segment.weight = scaled_weight
        #|  segment.duration = scaled_duration
        #|end
        #|
        #|return {
        #|  setup = setup,
        #|  process_way = process_way,
        #|  process_segment = process_segment
        #|}
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/rasterbotinterp.lua",
      (
        #|-- Rasterbot with interpolation profile
        #|
        #|functions = require('rasterbot')
        #|
        #|functions.process_segment = function(profile, segment)
        #|  local sourceData = raster:interpolate(profile.raster_source, segment.source.lon, segment.source.lat)
        #|  local targetData = raster:interpolate(profile.raster_source, segment.target.lon, segment.target.lat)
        #|  io.write("evaluating segment: " .. sourceData.datum .. " " .. targetData.datum .. "\n")
        #|  local invalid = sourceData.invalid_data()
        #|  local scaled_weight = segment.weight
        #|  local scaled_duration = segment.duration
        #|
        #|  if sourceData.datum ~= invalid and targetData.datum ~= invalid then
        #|    local slope = math.abs(sourceData.datum - targetData.datum) / segment.distance
        #|    io.write("   slope: " .. slope .. "\n")
        #|    io.write("   was weight: " .. segment.weight .. "\n")
        #|    io.write("   was speed: " .. segment.duration .. "\n")
        #|
        #|    scaled_weight = scaled_weight / (1 - (slope * 5))
        #|    io.write("   new weight: " .. scaled_weight .. "\n")
        #|    scaled_duration = scaled_duration / (1 - (slope * 5))
        #|    io.write("   new speed: " .. scaled_duration .. "\n")
        #|  end
        #|  segment.weight = scaled_weight
        #|  segment.duration = scaled_duration
        #|end
        #|
        #|return functions
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/test.lua",
      (
        #|-- Enable calling our lua profile code directly from the lua command line,
        #|-- which makes it easier to debug.
        #|-- We simulate the normal C++ environment by defining the required globals and functions.
        #|
        #|-- Usage:
        #|-- > cd profiles
        #|-- > lua5.1 debug.lua
        #|
        #|
        #|-- for more convenient printing of tables
        #|local pprint = require('lib/pprint')
        #|
        #|-- globals that are normally set from C++
        #|
        #|-- profiles code modifies this table
        #|properties = {}
        #|
        #|-- should match values defined in include/extractor/road_classification.hpp
        #|road_priority_class = {
        #|  motorway = 0,
        #|  trunk = 2,
        #|  primary = 4,
        #|  secondary = 6,
        #|  tertiary = 8,
        #|  main_residential = 10,
        #|  side_residential = 11,
        #|  link_road = 14,
        #|  bike_path = 16,
        #|  foot_path = 18,
        #|  connectivity = 31,
        #|}
        #|
        #|-- should match values defined in include/extractor/travel_mode.hpp
        #|mode = {
        #|  inaccessible = 0,
        #|  driving = 1,
        #|  cycling = 2,
        #|  walking = 3,
        #|  ferry = 4,
        #|  train = 5,
        #|  pushing_bike = 6,
        #|}
        #|
        #|-- input tags, normally extracted from OSM data
        #|local way = {
        #|  highway = 'primary',
        #|  name = 'Main Street',
        #|  --width = '3',
        #|  --maxspeed = '30',
        #|  --['maxspeed:advisory'] = '25',
        #|  --oneway = '-1',
        #|  --service = 'alley',
        #|  --['oneway:bicycle'] = 'yes',
        #|  --junction = 'roundabout',
        #|  --['name:pronunciation'] = 'fuerloong',
        #|  --route = 'ferry',
        #|  --duration = '00:01:00',
        #|  --hov = 'designated',
        #|  --access = 'no'
        #|}
        #|-- tag function normally provided via C++
        #|function way:get_value_by_key(k)
        #|  return self[k]
        #|end
        #|
        #|-- Mock C++ helper functions which are called from LUA.
        #|-- FIXME
        #|-- Debugging LUA code that uses these will not work correctly
        #|-- unless we reimplement themethods in LUA.
        #|
        #|function durationIsValid(str)
        #|  return true
        #|end
        #|
        #|function parseDuration(str)
        #|  return 1
        #|end
        #|
        #|function canonicalizeStringList(str)
        #|  return str
        #|end
        #| 
        #|-- start state of result table, normally set form C++
        #|local result = {
        #|  road_classification = {},
        #|  forward_speed = -1,
        #|  backward_speed = -1,
        #|}
        #|
        #|-- the profile we want to debug
        #|require("car")
        #|
        #|-- call the way function
        #|for i=0,10000,1
        #|do
        #|  way_function(way,result)
        #|end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/testbot.lua",
      (
        #|-- Testbot profile
        #|
        #|-- Moves at fixed, well-known speeds, practical for testing speed and travel times:
        #|-- Primary road:  36km/h = 36000m/3600s = 100m/10s
        #|-- Secondary road:  18km/h = 18000m/3600s = 100m/20s
        #|-- Tertiary road:  12km/h = 12000m/3600s = 100m/30s
        #|TrafficSignal = require("lib/traffic_signal")
        #|
        #|api_version = 4
        #|
        #|function setup()
        #|  return {
        #|    properties = {
        #|      continue_straight_at_waypoint = true,
        #|      max_speed_for_map_matching    = 30/3.6, --km -> m/s
        #|      weight_name                   = 'duration',
        #|      process_call_tagless_node     = false,
        #|      u_turn_penalty                = 20,
        #|      traffic_signal_penalty        = 7,     -- seconds
        #|      use_turn_restrictions         = true
        #|    },
        #|
        #|    classes = {"motorway", "toll", "TooWords2"},
        #|
        #|    excludable = {
        #|        {["motorway"] = true},
        #|        {["toll"] = true},
        #|        {["motorway"] = true, ["toll"] = true}
        #|    },
        #|
        #|    default_speed  = 24,
        #|    speeds = {
        #|      primary = 36,
        #|      secondary = 18,
        #|      tertiary = 12,
        #|      steps = 6
        #|    }
        #|  }
        #|end
        #|
        #|function process_node (profile, node, result)
        #|  -- check if node is a traffic light
        #|  result.traffic_lights = TrafficSignal.get_value(node)
        #|  -- TODO: a way to set the penalty value
        #|end
        #|
        #|function process_way (profile, way, result)
        #|  local highway = way:get_value_by_key("highway")
        #|  local toll = way:get_value_by_key("toll")
        #|  local name = way:get_value_by_key("name")
        #|  local oneway = way:get_value_by_key("oneway")
        #|  local route = way:get_value_by_key("route")
        #|  local duration = way:get_value_by_key("duration")
        #|  local maxspeed = tonumber(way:get_value_by_key ( "maxspeed"))
        #|  local maxspeed_forward = tonumber(way:get_value_by_key( "maxspeed:forward"))
        #|  local maxspeed_backward = tonumber(way:get_value_by_key( "maxspeed:backward"))
        #|  local junction = way:get_value_by_key("junction")
        #|
        #|  if name then
        #|    result.name = name
        #|  end
        #|
        #|  result.forward_mode = mode.driving
        #|  result.backward_mode = mode.driving
        #|
        #|  if duration and durationIsValid(duration) then
        #|    result.duration = math.max( 1, parseDuration(duration) )
        #|    result.forward_mode = mode.route
        #|    result.backward_mode = mode.route
        #|  else
        #|    local speed_forw = profile.speeds[highway] or profile.default_speed
        #|    local speed_back = speed_forw
        #|
        #|    if highway == "river" then
        #|      local temp_speed = speed_forw
        #|      result.forward_mode = mode.river_down
        #|      result.backward_mode = mode.river_up
        #|      speed_forw = temp_speed*1.5
        #|      speed_back = temp_speed/1.5
        #|    elseif highway == "steps" then
        #|      result.forward_mode = mode.steps_down
        #|      result.backward_mode = mode.steps_up
        #|    end
        #|
        #|    if maxspeed_forward ~= nil and maxspeed_forward > 0 then
        #|      speed_forw = maxspeed_forward
        #|    else
        #|      if maxspeed ~= nil and maxspeed > 0 and speed_forw > maxspeed then
        #|        speed_forw = maxspeed
        #|      end
        #|    end
        #|
        #|    if maxspeed_backward ~= nil and maxspeed_backward > 0 then
        #|      speed_back = maxspeed_backward
        #|    else
        #|      if maxspeed ~=nil and maxspeed > 0 and speed_back > maxspeed then
        #|        speed_back = maxspeed
        #|      end
        #|    end
        #|
        #|    result.forward_speed = speed_forw
        #|    result.backward_speed = speed_back
        #|  end
        #|
        #|  if oneway == "no" or oneway == "0" or oneway == "false" then
        #|    -- nothing to do
        #|  elseif oneway == "-1" then
        #|    result.forward_mode = mode.inaccessible
        #|  elseif oneway == "yes" or oneway == "1" or oneway == "true" or junction == "roundabout" then
        #|    result.backward_mode = mode.inaccessible
        #|  end
        #|
        #|  if highway == 'motorway' then
        #|      result.forward_classes["motorway"] = true
        #|      result.backward_classes["motorway"] = true
        #|  end
        #|
        #|  if toll == "yes" then
        #|      result.forward_classes["toll"] = true
        #|      result.backward_classes["toll"] = true
        #|  end
        #|
        #|  if junction == 'roundabout' then
        #|    result.roundabout = true
        #|  end
        #|end
        #|
        #|function process_turn (profile, turn)
        #|  if turn.is_u_turn then
        #|    turn.duration = turn.duration + profile.properties.u_turn_penalty
        #|    turn.weight = turn.weight + profile.properties.u_turn_penalty
        #|  end
        #|  if turn.has_traffic_light then
        #|     turn.duration = turn.duration + profile.properties.traffic_signal_penalty
        #|  end
        #|end
        #|
        #|return {
        #|  setup = setup,
        #|  process_way = process_way,
        #|  process_node = process_node,
        #|  process_turn = process_turn
        #|}
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "profiles/turnbot.lua",
      (
        #|-- Testbot, with turn penalty
        #|-- Used for testing turn penalties
        #|
        #|functions = require 'testbot'
        #|
        #|functions.process_turn = function(profile, turn)
        #|  turn.duration = 20 * math.abs(turn.angle) / 180
        #|end
        #|
        #|return functions
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/bicycle/alley.feature:5",
      (
        #|        profile.properties.weight_name = 'cyclability'
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/bicycle/distance.feature:8",
      (
        #|        local functions = require('bicycle')
        #|        functions.setup_testbot = functions.setup
        #|
        #|        functions.setup = function()
        #|          local profile = functions.setup_testbot()
        #|          profile.properties.weight_name = 'distance'
        #|          return profile
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/bicycle/exclude.feature:4",
      (
        #|        profile.excludable = Sequence { Set { 'ferry' } }
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/bicycle/safety.feature:5",
      (
        #|        profile.properties.weight_name = 'cyclability'
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/bicycle/turn_penalty.feature:10",
      (
        #|        profile.properties.weight_name = 'cyclability'
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/avoid.feature:5",
      (
        #|        profile.avoid = Set { 'motorway', 'motorway_link' }
        #|        profile.speeds = Sequence {
        #|            highway = {
        #|                motorway      = 90,
        #|                motorway_link = 45,
        #|                primary       = 50
        #|            }
        #|        }
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/driving_side.feature:219",
      (
        #|        profile.properties.left_hand_driving = false
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/maxspeed.feature:213",
      (
        #|        profile.vehicle_max_speed = 87
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/maxspeed.feature:240",
      (
        #|        profile.vehicle_max_speed = nil
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/maxspeed.feature:265",
      (
        #|        profile.vehicle_max_speed = 87
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/multi_via_restrictions.feature:524",
      (
        #|        profile.properties.left_hand_driving = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/route_relations.feature:7",
      (
        #|        profile.cardinal_directions = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/route_relations.feature:35",
      (
        #|        profile.cardinal_directions = false
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/route_relations.feature:86",
      (
        #|        profile.cardinal_directions = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/route_relations.feature:115",
      (
        #|        profile.cardinal_directions = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/route_relations.feature:144",
      (
        #|        profile.cardinal_directions = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/route_relations.feature:173",
      (
        #|        profile.cardinal_directions = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/route_relations.feature:197",
      (
        #|        profile.cardinal_directions = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/route_relations.feature:224",
      (
        #|        profile.cardinal_directions = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/route_relations.feature:251",
      (
        #|        profile.cardinal_directions = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/route_relations.feature:278",
      (
        #|        profile.cardinal_directions = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/side_bias.feature:5",
      (
        #|        profile.properties.left_hand_driving = true
        #|        profile.turn_bias = 1.075
        #|        profile.oncoming_turn_penalty = 0
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/side_bias.feature:29",
      (
        #|        profile.properties.left_hand_driving = true
        #|        profile.turn_bias = 1 / 1.075
        #|        profile.oncoming_turn_penalty = 0
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/side_bias.feature:53",
      (
        #|        profile.properties.left_hand_driving = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/side_bias.feature:148",
      (
        #|        profile.oncoming_turn_penalty = 10
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/side_bias.feature:172",
      (
        #|        profile.oncoming_turn_penalty = 0
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/traffic_light_penalties.feature:81",
      (
        #|        profile.properties.weight_name = 'distance'
        #|        profile.properties.traffic_signal_penalty = 1000
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/traffic_turn_penalties.feature:73",
      (
        #|        profile.oncoming_turn_penalty = 0
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/car/weight.feature:65",
      (
        #|        profile.properties.weight_name = 'distance'
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/foot/distance.feature:8",
      (
        #|        local functions = require('foot')
        #|        functions.setup_testbot = functions.setup
        #|
        #|        functions.setup = function()
        #|          local profile = functions.setup_testbot()
        #|          profile.properties.weight_name = 'distance'
        #|          return profile
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/guidance/anticipate-lanes.feature:585",
      (
        #|        profile.left_hand_driving = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/guidance/continue.feature:156",
      (
        #|       profile.oncoming_turn_penalty = 0
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/guidance/roundabout-left-sided.feature:6",
      (
        #|            profile.properties.left_hand_driving = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/contract/edge-weight-updates-over-factor.feature:36",
      (
        #|        local functions = require('testbot')
        #|        functions.setup_testbot = functions.setup
        #|
        #|        functions.setup = function()
        #|          local profile = functions.setup_testbot()
        #|          profile.properties.weight_name = 'steps'
        #|          return profile
        #|        end
        #|
        #|        functions.process_way = function(profile, way, result)
        #|          result.forward_mode = mode.driving
        #|          result.backward_mode = mode.driving
        #|          result.weight = 1
        #|          result.duration = 1
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/extract/lua.feature:5",
      (
        #|        functions = require('testbot')
        #|
        #|        functions.process_way = function(profile, way, result)
        #|          for _, node in ipairs(way:get_nodes()) do
        #|            print('node id ' .. node:id())
        #|          end
        #|          result.forward_mode = mode.driving
        #|          result.forward_speed = 1
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/extract/lua.feature:35",
      (
        #|        functions = require('testbot')
        #|
        #|        functions.process_way = function(profile, way, result, relations)
        #|           print(way:get_location_tag('driving_side'))
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/extract/lua.feature:59",
      (
        #|        functions = require('testbot')
        #|
        #|        functions.process_way = function(profile, way, result, relations)
        #|           for _, key in ipairs({'answer', 'boolean', 'object', 'array'}) do
        #|             print (key .. ' ' .. tostring(way:get_location_tag(key)))
        #|           end
        #|           result.forward_mode = mode.driving
        #|           result.forward_speed = 1
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/extract/lua.feature:91",
      (
        #|        functions = require('testbot')
        #|
        #|        functions.process_way = function(profile, way, result, relations)
        #|           print('ISO3166-1 ' .. (way:get_location_tag('ISO3166-1') or 'none'))
        #|           print('answer ' .. (way:get_location_tag('answer') or 'none'))
        #|           result.forward_mode = mode.driving
        #|           result.forward_speed = 1
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/extract/lua.feature:128",
      (
        #|        functions = require('testbot')
        #|
        #|        functions.process_node = function(profile, node, result, relations)
        #|           print ('node ' .. tostring(node:get_location_tag('answer')))
        #|        end
        #|
        #|        functions.process_way = function(profile, way, result, relations)
        #|           print ('way ' .. tostring(way:get_location_tag('answer')))
        #|           result.forward_mode = mode.driving
        #|           result.forward_speed = 1
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/extract/lua.feature:159",
      (
        #|        functions = require('testbot')
        #|
        #|        functions.process_segment = function (profile, segment)
        #|            print('segment forward ' .. tostring(segment.flags.forward) .. ' backward ' .. tostring(segment.flags.backward))
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/extract/turn_function.feature:6",
      (
        #|        functions = require('car')
        #|
        #|        function test_setup()
        #|          profile = functions.setup()
        #|          profile.highway_turn_classification = {
        #|              ['motorway'] = 4,
        #|              ['motorway_link'] = 4,
        #|              ['trunk'] = 4,
        #|              ['trunk_link'] = 4,
        #|              ['primary'] = 4,
        #|              ['primary_link'] = 4,
        #|              ['secondary'] = 3,
        #|              ['secondary_link'] = 3,
        #|              ['tertiary'] = 2,
        #|              ['tertiary_link'] = 2,
        #|              ['residential'] = 1,
        #|              ['living_street'] = 1,
        #|          }
        #|
        #|          profile.access_turn_classification = {
        #|              ['discouraged'] = 1;
        #|              ['permissive'] = 1;
        #|              ['private'] = 1;
        #|              ['customers'] = 1;
        #|              ['dismount'] = 1;
        #|          }
        #|          return profile
        #|        end
        #|
        #|        function turn_leg_string (leg)
        #|          return 'speed: ' .. tostring(leg.speed)
        #|             .. ', is_incoming: ' .. tostring(leg.is_incoming)
        #|             .. ', is_outgoing: ' .. tostring(leg.is_outgoing)
        #|             .. ', highway_turn_classification: ' .. tostring(leg.highway_turn_classification)
        #|             .. ', access_turn_classification: ' .. tostring(leg.access_turn_classification)
        #|             .. ', priority_class: ' .. tostring(leg.priority_class)
        #|        end
        #|
        #|        function print_turn (profile, turn)
        #|          print ('source_restricted ' .. string.format("%s", tostring(turn.source_restricted)))
        #|          print ('source_is_motorway ' .. string.format("%s", tostring(turn.source_is_motorway)))
        #|          print ('source_is_link ' .. string.format("%s", tostring(turn.source_is_link)))
        #|          print ('source_number_of_lanes ' .. string.format("%s", tostring(turn.source_number_of_lanes)))
        #|          print ('source_highway_turn_classification ' .. string.format("%s", tostring(turn.source_highway_turn_classification)))
        #|          print ('source_access_turn_classification ' .. string.format("%s", tostring(turn.source_access_turn_classification)))
        #|          print ('source_speed ' .. string.format("%s", tostring(turn.source_speed)))
        #|          print ('source_priority_class ' .. string.format("%s", tostring(turn.source_priority_class)))
        #|          print ('source_mode ' .. string.format("%s", tostring(turn.source_mode)))
        #|
        #|          print ('target_restricted ' .. string.format("%s", tostring(turn.target_restricted)))
        #|          print ('target_is_motorway ' .. string.format("%s", tostring(turn.target_is_motorway)))
        #|          print ('target_is_link ' .. string.format("%s", tostring(turn.target_is_link)))
        #|          print ('target_number_of_lanes ' .. string.format("%s", tostring(turn.target_number_of_lanes)))
        #|          print ('target_highway_turn_classification ' .. string.format("%s", tostring(turn.target_highway_turn_classification)))
        #|          print ('target_access_turn_classification ' .. string.format("%s", tostring(turn.target_access_turn_classification)))
        #|          print ('target_speed ' .. string.format("%s", tostring(turn.target_speed)))
        #|          print ('target_priority_class ' .. string.format("%s", tostring(turn.target_priority_class)))
        #|          print ('target_mode ' .. string.format("%s", tostring(turn.target_mode)))
        #|
        #|          print ('number_of_roads ' .. string.format("%s", tostring(turn.number_of_roads)))
        #|          if not turn.is_u_turn then
        #|          for roadCount, road in ipairs(turn.roads_on_the_right) do
        #|              print('roads_on_the_right [' .. tostring(roadCount) .. '] ' .. turn_leg_string(road))
        #|            end
        #|
        #|            for roadCount, road in ipairs(turn.roads_on_the_left) do
        #|              print('roads_on_the_left [' .. tostring(roadCount) .. '] ' .. turn_leg_string(road))
        #|            end
        #|          end
        #|        end
        #|
        #|        return {
        #|            setup = test_setup,
        #|            process_way = functions.process_way,
        #|            process_node = functions.process_node,
        #|            process_turn = print_turn
        #|        }
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/extract/verbosity.feature:15",
      (
        #|        functions = require('testbot')
        #|
        #|        function way_function(profile, way, result)
        #|          result.forward_mode = mode.driving
        #|          result.forward_speed = 1
        #|        end
        #|
        #|        functions.process_way = way_function
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/profiles/invalid_version.feature:7",
      (
        #|          api_version = -1
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/profiles/invalid_version.feature:25",
      (
        #|          api_version = 5
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/profiles/version0.feature:4",
      (
        #|        api_version = 0
        #|        -- set profile properties
        #|        properties.u_turn_penalty                  = 20
        #|        properties.traffic_signal_penalty          = 2
        #|        properties.max_speed_for_map_matching      = 180/3.6
        #|        properties.use_turn_restrictions           = true
        #|        properties.continue_straight_at_waypoint   = true
        #|        properties.left_hand_driving               = false
        #|        properties.weight_name                     = 'duration'
        #|        function node_function (node, result)
        #|          print ('node_function ' .. node:id())
        #|        end
        #|        function way_function(way, result)
        #|          result.name = way:get_value_by_key('name')
        #|          result.forward_mode = mode.driving
        #|          result.backward_mode = mode.driving
        #|          result.forward_speed = 36
        #|          result.backward_speed = 36
        #|          print ('way_function ' .. way:id() .. ' ' .. result.name)
        #|        end
        #|        function turn_function (angle)
        #|          print('turn_function ' .. angle)
        #|          return angle == 0 and 0 or 42
        #|        end
        #|        function segment_function (source, target, distance, weight)
        #|            print ('segment_function ' .. source.lon .. ' ' .. source.lat)
        #|        end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/profiles/version0.feature:62",
      (
        #|        -- set profile properties
        #|        properties.u_turn_penalty                  = 20
        #|        properties.traffic_signal_penalty          = 2
        #|        properties.max_speed_for_map_matching      = 180/3.6
        #|        properties.use_turn_restrictions           = true
        #|        properties.continue_straight_at_waypoint   = true
        #|        properties.left_hand_driving               = false
        #|        properties.weight_name                     = 'duration'
        #|        function node_function (node, result)
        #|          print ('node_function ' .. node:id())
        #|        end
        #|        function way_function(way, result)
        #|          result.name = way:get_value_by_key('name')
        #|          result.forward_mode = mode.driving
        #|          result.backward_mode = mode.driving
        #|          result.forward_speed = 36
        #|          result.backward_speed = 36
        #|          print ('way_function ' .. way:id() .. ' ' .. result.name)
        #|        end
        #|        function turn_function (angle)
        #|          print('turn_function ' .. angle)
        #|          return angle == 0 and 0 or 42
        #|        end
        #|        function segment_function (source, target, distance, weight)
        #|            print ('segment_function ' .. source.lon .. ' ' .. source.lat)
        #|        end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/profiles/version1.feature:7",
      (
        #|          api_version = 1
        #|
        #|          -- set profile properties
        #|          properties.max_speed_for_map_matching      = 180/3.6
        #|          properties.use_turn_restrictions           = true
        #|          properties.continue_straight_at_waypoint   = true
        #|          properties.weight_name                     = 'test_version1'
        #|          properties.weight_precision                = 2
        #|
        #|          assert(properties.max_turn_weight == 327.67)
        #|
        #|          function node_function (node, result)
        #|            print(node, result)
        #|            print ('node_function ' .. node:id())
        #|          end
        #|
        #|          function way_function(way, result)
        #|            result.name = way:get_value_by_key('name')
        #|            result.weight = 10
        #|            result.forward_mode = mode.driving
        #|            result.backward_mode = mode.driving
        #|            result.forward_speed = 36
        #|            result.backward_speed = 36
        #|            print ('way_function ' .. way:id() .. ' ' .. result.name)
        #|          end
        #|
        #|          function turn_function (turn)
        #|            print('turn_function', turn.angle, turn.turn_type, turn.direction_modifier, turn.has_traffic_light)
        #|            turn.weight = turn.angle == 0 and 0 or 4.2
        #|            turn.duration = turn.weight
        #|          end
        #|
        #|          function segment_function (segment)
        #|              print ('segment_function ' .. segment.source.lon .. ' ' .. segment.source.lat)
        #|          end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/profiles/version1.feature:73",
      (
        #|          api_version = 1
        #|
        #|          -- set profile properties
        #|          properties.max_speed_for_map_matching      = 180/3.6
        #|          properties.use_turn_restrictions           = true
        #|          properties.continue_straight_at_waypoint   = true
        #|          properties.weight_name                     = 'test_version1'
        #|          properties.weight_precision                = 2
        #|
        #|          assert(properties.max_turn_weight == 327.67)
        #|
        #|          function node_function (node, result)
        #|            print(node, result)
        #|            print ('node_function ' .. node:id())
        #|          end
        #|
        #|          function way_function(way, result)
        #|            result.name = way:get_value_by_key('name')
        #|            result.weight = 10
        #|            result.forward_mode = mode.driving
        #|            result.backward_mode = mode.driving
        #|            result.forward_speed = 36
        #|            result.backward_speed = 36
        #|            print ('way_function ' .. way:id() .. ' ' .. result.name)
        #|          end
        #|
        #|          function turn_function (turn)
        #|            print('turn_function', turn.angle, turn.turn_type, turn.direction_modifier, turn.has_traffic_light)
        #|            turn.weight = turn.angle == 0 and 0 or 4.2
        #|            turn.duration = turn.weight
        #|          end
        #|
        #|          function segment_function (segment)
        #|              print ('segment_function ' .. segment.source.lon .. ' ' .. segment.source.lat)
        #|          end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/profiles/version1.feature:139",
      (
        #|        api_version = 1
        #|
        #|        properties.force_split_edges = true
        #|
        #|        function source_function()
        #|          local path = os.getenv('OSRM_RASTER_SOURCE')
        #|          if not path then
        #|            path = 'rastersource.asc'
        #|          end
        #|          raster_source = sources:load(
        #|            path,
        #|            0,    -- lon_min
        #|            0.1,  -- lon_max
        #|            0,    -- lat_min
        #|            0.1,  -- lat_max
        #|            5,    -- nrows
        #|            4     -- ncols
        #|          )
        #|        end
        #|
        #|        function way_function (way, result)
        #|          result.name = way:get_value_by_key('name')
        #|          result.forward_mode = mode.cycling
        #|          result.backward_mode = mode.cycling
        #|          result.forward_speed = 15
        #|          result.backward_speed = 15
        #|        end
        #|
        #|        function segment_function (segment)
        #|          local sourceData = sources:query(raster_source, segment.source.lon, segment.source.lat)
        #|          local targetData = sources:query(raster_source, segment.target.lon, segment.target.lat)
        #|          io.write('evaluating segment: ' .. sourceData.datum .. ' ' .. targetData.datum .. '\n')
        #|          local invalid = sourceData.invalid_data()
        #|          local scaled_weight = segment.weight
        #|          local scaled_duration = segment.duration
        #|
        #|          if sourceData.datum ~= invalid and targetData.datum ~= invalid then
        #|            local slope = (targetData.datum - sourceData.datum) / segment.distance
        #|            scaled_weight = scaled_weight / (1.0 - (slope * 5.0))
        #|            scaled_duration = scaled_duration / (1.0 - (slope * 5.0))
        #|            io.write('   slope: ' .. slope .. '\n')
        #|            io.write('   was weight: ' .. segment.weight .. '\n')
        #|            io.write('   new weight: ' .. scaled_weight .. '\n')
        #|            io.write('   was duration: ' .. segment.duration .. '\n')
        #|            io.write('   new duration: ' .. scaled_duration .. '\n')
        #|          end
        #|
        #|          segment.weight = scaled_weight
        #|          segment.duration = scaled_duration
        #|        end
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/profiles/version2.feature:7",
      (
        #|            api_version = 2
        #|
        #|            Set = require('lib/set')
        #|            Sequence = require('lib/sequence')
        #|            Handlers = require("lib/way_handlers")
        #|            find_access_tag = require("lib/access").find_access_tag
        #|            limit = require("lib/maxspeed").limit
        #|
        #|
        #|            function setup()
        #|              return {
        #|                properties = {
        #|                  max_speed_for_map_matching      = 180/3.6,
        #|                  use_turn_restrictions           = true,
        #|                  continue_straight_at_waypoint   = true,
        #|                  weight_name                     = 'test_version2',
        #|                  weight_precision                = 2
        #|                }
        #|              }
        #|            end
        #|
        #|            function process_node(profile, node, result)
        #|              print ('process_node ' .. node:id())
        #|            end
        #|
        #|            function process_way(profile, way, result)
        #|              result.name = way:get_value_by_key('name')
        #|              result.weight = 10
        #|              result.forward_mode = mode.driving
        #|              result.backward_mode = mode.driving
        #|              result.forward_speed = 36
        #|              result.backward_speed = 36
        #|              print ('process_way ' .. way:id() .. ' ' .. result.name)
        #|            end
        #|
        #|            function process_turn (profile, turn)
        #|              print('process_turn', turn.angle, turn.turn_type, turn.direction_modifier, turn.has_traffic_light)
        #|              turn.weight = turn.angle == 0 and 0 or 4.2
        #|              turn.duration = turn.weight
        #|            end
        #|
        #|            function process_segment (profile, segment)
        #|                print ('process_segment ' .. segment.source.lon .. ' ' .. segment.source.lat)
        #|            end
        #|
        #|            return {
        #|              setup = setup,
        #|              process_node = process_node,
        #|              process_way = process_way,
        #|              process_segment = process_segment,
        #|              process_turn = process_turn
        #|            }
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/options/profiles/version3.feature:7",
      (
        #|            api_version = 3
        #|
        #|            Set = require('lib/set')
        #|            Sequence = require('lib/sequence')
        #|            Handlers = require("lib/way_handlers")
        #|            find_access_tag = require("lib/access").find_access_tag
        #|            limit = require("lib/maxspeed").limit
        #|
        #|            function setup()
        #|              return {
        #|                properties = {
        #|                  max_speed_for_map_matching      = 180/3.6,
        #|                  use_turn_restrictions           = true,
        #|                  continue_straight_at_waypoint   = true,
        #|                  weight_name                     = 'test_version2',
        #|                  weight_precision                = 2
        #|                },
        #|                relation_types = Sequence { "route" }
        #|              }
        #|            end
        #|
        #|            function process_node(profile, node, result, relations)
        #|              print ('process_node ' .. node:id())
        #|            end
        #|
        #|            function process_way(profile, way, result, relations)
        #|              result.name = way:get_value_by_key('name')
        #|              result.weight = 10
        #|              result.forward_mode = mode.driving
        #|              result.backward_mode = mode.driving
        #|              result.forward_speed = 36
        #|              result.backward_speed = 36
        #|
        #|              local rel_id_list = relations:get_relations(way)
        #|              for i, rel_id in ipairs(rel_id_list) do
        #|                local rel = relations:relation(rel_id)
        #|                local role = rel:get_role(way)
        #|                print('role_' .. role)
        #|              end
        #|              print ('process_way ' .. way:id() .. ' ' .. result.name)
        #|            end
        #|
        #|            function process_turn (profile, turn)
        #|              print('process_turn', turn.angle, turn.turn_type, turn.direction_modifier, turn.has_traffic_light)
        #|              turn.weight = turn.angle == 0 and 0 or 4.2
        #|              turn.duration = turn.weight
        #|            end
        #|
        #|            function process_segment (profile, segment)
        #|                print ('process_segment ' .. segment.source.lon .. ' ' .. segment.source.lat)
        #|            end
        #|
        #|            return {
        #|              setup = setup,
        #|              process_node = process_node,
        #|              process_way = process_way,
        #|              process_relation = process_relation,
        #|              process_segment = process_segment,
        #|              process_turn = process_turn
        #|            }
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/approaches.feature:369",
      (
        #|        local functions = require('testbot')
        #|        local testbot_process_way = functions.process_way
        #|        functions.process_way = function(profile, way, result)
        #|          testbot_process_way(profile, way, result)
        #|          result.is_left_hand_driving = true
        #|        end
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/approaches.feature:395",
      (
        #|        local functions = require('testbot')
        #|        local testbot_process_way = functions.process_way
        #|        functions.process_way = function(profile, way, result)
        #|          testbot_process_way(profile, way, result)
        #|          result.is_left_hand_driving = true
        #|        end
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/approaches.feature:426",
      (
        #|        profile.properties.left_hand_driving = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/approaches.feature:446",
      (
        #|        profile.properties.left_hand_driving = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/approaches.feature:466",
      (
        #|        profile.properties.left_hand_driving = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/approaches.feature:486",
      (
        #|        profile.properties.left_hand_driving = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/approaches.feature:506",
      (
        #|        profile.properties.left_hand_driving = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/approaches.feature:527",
      (
        #|        profile.properties.left_hand_driving = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/approaches.feature:548",
      (
        #|        profile.properties.left_hand_driving = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/approaches.feature:569",
      (
        #|        profile.properties.left_hand_driving = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/distance_matrix.feature:393",
      (
        #|        local functions = require('testbot')
        #|        functions.setup_testbot = functions.setup
        #|
        #|        functions.setup = function()
        #|          local profile = functions.setup_testbot()
        #|          profile.traffic_signal_penalty = 0
        #|          profile.u_turn_penalty = 0
        #|          return profile
        #|        end
        #|
        #|        functions.process_segment = function(profile, segment)
        #|          segment.weight = 2
        #|          segment.duration = 11
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/distance_matrix.feature:434",
      (
        #|        local functions = require('testbot')
        #|        functions.setup_testbot = functions.setup
        #|
        #|        functions.setup = function()
        #|          local profile = functions.setup_testbot()
        #|          profile.traffic_signal_penalty = 0
        #|          profile.u_turn_penalty = 0
        #|          profile.weight_precision = 3
        #|          return profile
        #|        end
        #|
        #|        functions.process_segment = function(profile, segment)
        #|          segment.weight = 777
        #|          segment.duration = 3
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/duration_matrix.feature:371",
      (
        #|        local functions = require('testbot')
        #|        functions.setup_testbot = functions.setup
        #|
        #|        functions.setup = function()
        #|          local profile = functions.setup_testbot()
        #|          profile.traffic_signal_penalty = 0
        #|          profile.u_turn_penalty = 0
        #|          return profile
        #|        end
        #|
        #|        functions.process_segment = function(profile, segment)
        #|          segment.weight = 2
        #|          segment.duration = 11
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/duration_matrix.feature:413",
      (
        #|        local functions = require('testbot')
        #|        functions.setup_testbot = functions.setup
        #|
        #|        functions.setup = function()
        #|          local profile = functions.setup_testbot()
        #|          profile.traffic_signal_penalty = 0
        #|          profile.u_turn_penalty = 0
        #|          profile.weight_precision = 3
        #|          return profile
        #|        end
        #|
        #|        functions.process_segment = function(profile, segment)
        #|          segment.weight = 777
        #|          segment.duration = 3
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/duration_matrix.feature:461",
      (
        #|        local functions = require('testbot')
        #|        functions.process_segment = function(profile, segment)
        #|          segment.weight = 1
        #|          segment.duration = 1
        #|        end
        #|        functions.process_turn = function(profile, turn)
        #|          if turn.angle >= 0 then
        #|            turn.duration = 16
        #|          else
        #|            turn.duration = 4
        #|          end
        #|          turn.weight = 0
        #|        end
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/fixed.feature:50",
      (
        #|            profile.properties.left_hand_driving = true
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/nil.feature:4",
      (
        #|        functions = require('testbot')
        #|
        #|        function way_function(profile, way, result)
        #|          result.name = ""
        #|          result.ref = ""
        #|          result.destinations = ""
        #|          result.exits = ""
        #|          result.pronunciation = ""
        #|          result.turn_lanes_forward = ""
        #|          result.turn_lanes_backward = ""
        #|
        #|          result.forward_speed = 10
        #|          result.backward_speed = 10
        #|          result.forward_mode = mode.driving
        #|          result.backward_mode = mode.driving
        #|        end
        #|
        #|        functions.process_way = way_function
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/projection.feature:42",
      (
        #|        functions = require('testbot')
        #|
        #|        function segment_function(profile, segment)
        #|          segment.weight = 5.5
        #|          segment.duration = 2.8
        #|        end
        #|
        #|        functions.process_segment = segment_function
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/traffic_speeds.feature:87",
      (
        #|        profile.properties.traffic_signal_penalty = 0
        #|        profile.properties.u_turn_penalty = 0
        #|        profile.properties.weight_precision = 2
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/traffic_speeds_overflow.feature:11",
      (
        #|        profile.properties.traffic_signal_penalty = 0
        #|        profile.properties.u_turn_penalty = 0
        #|        profile.properties.weight_precision = 2
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/weight.feature:63",
      (
        #|        local functions = require('testbot')
        #|        functions.setup_testbot = functions.setup
        #|
        #|        functions.setup = function()
        #|          local profile = functions.setup_testbot()
        #|          profile.properties.traffic_signal_penalty = 0
        #|          profile.properties.u_turn_penalty = 0
        #|          profile.properties.weight_name = 'steps'
        #|          return profile
        #|        end
        #|
        #|        functions.process_way = function(profile, way, result)
        #|          result.forward_mode = mode.driving
        #|          result.backward_mode = mode.driving
        #|          result.forward_speed = 42
        #|          result.backward_speed = 42
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/weight.feature:99",
      (
        #|        local functions = require('testbot')
        #|        functions.setup_testbot = functions.setup
        #|
        #|        functions.setup = function()
        #|          local profile = functions.setup_testbot()
        #|          profile.properties.traffic_signal_penalty = 0
        #|          profile.properties.u_turn_penalty = 0
        #|          profile.properties.weight_name = 'steps'
        #|          return profile
        #|        end
        #|
        #|        functions.process_way = function(profile, way, result)
        #|          result.forward_mode = mode.driving
        #|          result.backward_mode = mode.driving
        #|          result.duration = 42
        #|          result.weight = 35
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/weight.feature:140",
      (
        #|        local functions = require('testbot')
        #|        functions.setup_testbot = functions.setup
        #|
        #|        functions.setup = function()
        #|          local profile = functions.setup_testbot()
        #|          profile.properties.traffic_signal_penalty = 0
        #|          profile.properties.u_turn_penalty = 0
        #|          profile.properties.weight_name = 'steps'
        #|          return profile
        #|        end
        #|
        #|        functions.process_way = function(profile, way, result)
        #|          result.forward_mode = mode.driving
        #|          result.backward_mode = mode.driving
        #|          result.duration = 42
        #|          result.forward_rate = 1
        #|          result.backward_rate = 0.5
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/weight.feature:185",
      (
        #|        local functions = require('testbot')
        #|        functions.setup_testbot = functions.setup
        #|
        #|        functions.setup = function()
        #|          local profile = functions.setup_testbot()
        #|          profile.properties.traffic_signal_penalty = 0
        #|          profile.properties.u_turn_penalty = 0
        #|          profile.properties.weight_name = 'steps'
        #|          return profile
        #|        end
        #|
        #|        functions.process_way = function(profile, way, result)
        #|          result.forward_mode = mode.driving
        #|          result.backward_mode = mode.driving
        #|          result.weight = 42
        #|          result.duration = 3
        #|        end
        #|
        #|        functions.process_segment = function(profile, segment)
        #|          segment.weight = 1
        #|          segment.duration = 11
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/weight.feature:235",
      (
        #|        local functions = require('testbot')
        #|        functions.setup_testbot = functions.setup
        #|
        #|        functions.setup = function()
        #|          local profile = functions.setup_testbot()
        #|          profile.properties.traffic_signal_penalty = 0
        #|          profile.properties.u_turn_penalty = 0
        #|          profile.properties.weight_name = 'steps'
        #|          profile.properties.weight_precision = 3
        #|          return profile
        #|        end
        #|
        #|        functions.process_way = function(profile, way, result)
        #|          result.forward_mode = mode.driving
        #|          result.backward_mode = mode.driving
        #|          result.weight = 42
        #|          result.duration = 3
        #|        end
        #|
        #|        functions.process_segment = function(profile, segment)
        #|          segment.weight = 1.11
        #|          segment.duration = 100
        #|        end
        #|
        #|        functions.process_turn = function(profile, turn)
        #|          print (turn.angle)
        #|          turn.weight = 2 + turn.angle / 100
        #|          turn.duration = turn.angle
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/weight.feature:292",
      (
        #|        local functions = require('testbot')
        #|        functions.setup_testbot = functions.setup
        #|
        #|        functions.setup = function()
        #|          local profile = functions.setup_testbot()
        #|          profile.properties.traffic_signal_penalty = 0
        #|          profile.properties.u_turn_penalty = 0
        #|          profile.properties.weight_name = 'steps'
        #|          return profile
        #|        end
        #|
        #|        functions.process_way = function(profile, way, result)
        #|          result.forward_mode = mode.driving
        #|          result.backward_mode = mode.driving
        #|          result.weight = 42
        #|          result.duration = 3
        #|        end
        #|
        #|        functions.process_segment = function(profile, segment)
        #|          segment.weight = 10
        #|          segment.duration = 11
        #|        end
        #|
        #|        return functions
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/weight.feature:350",
      (
        #|        profile.properties.weight_precision = 3
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
    (
      "features/testbot/weight.feature:385",
      (
        #|        profile.properties.weight_precision = 3
        #|
      ),
      (
        #|ok
        #|
      ),
      false,
    ),
  ]
}
