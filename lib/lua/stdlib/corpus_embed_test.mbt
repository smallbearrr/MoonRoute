// MoonRoute infrastructure, no OSRM source.

///|
let corpus_cases : Array[(String, String, String, String?)] = [
  (
    "format/case_01",
    (
      #|print(string.format("%d", -42))
      #|
    ),
    (
      #|-42
      #|
    ),
    None,
  ),
  (
    "format/case_02",
    (
      #|print(string.format("%i", 42))
      #|
    ),
    (
      #|42
      #|
    ),
    None,
  ),
  (
    "format/case_03",
    (
      #|print(string.format("%u", -1))
      #|
    ),
    (
      #|18446744073709551615
      #|
    ),
    None,
  ),
  (
    "format/case_04",
    (
      #|print(string.format("%o", 511))
      #|
    ),
    (
      #|777
      #|
    ),
    None,
  ),
  (
    "format/case_05",
    (
      #|print(string.format("%x", 255))
      #|
    ),
    (
      #|ff
      #|
    ),
    None,
  ),
  (
    "format/case_06",
    (
      #|print(string.format("%X", 255))
      #|
    ),
    (
      #|FF
      #|
    ),
    None,
  ),
  (
    "format/case_07",
    (
      #|print(string.format("%c", 65))
      #|
    ),
    (
      #|A
      #|
    ),
    None,
  ),
  (
    "format/case_08",
    (
      #|print(string.format("%s", "text"))
      #|
    ),
    (
      #|text
      #|
    ),
    None,
  ),
  (
    "format/case_09",
    (
      #|print(string.format("%%"))
      #|
    ),
    (
      #|%
      #|
    ),
    None,
  ),
  (
    "format/case_10",
    (
      #|print(string.format("%e", 1.25))
      #|
    ),
    (
      #|1.250000e+00
      #|
    ),
    None,
  ),
  (
    "format/case_11",
    (
      #|print(string.format("%E", 1.25))
      #|
    ),
    (
      #|1.250000E+00
      #|
    ),
    None,
  ),
  (
    "format/case_12",
    (
      #|print(string.format("%f", 1.25))
      #|
    ),
    (
      #|1.250000
      #|
    ),
    None,
  ),
  (
    "format/case_13",
    (
      #|print(string.format("%g", 1.25))
      #|
    ),
    (
      #|1.25
      #|
    ),
    None,
  ),
  (
    "format/case_14",
    (
      #|print(string.format("%G", 1.25))
      #|
    ),
    (
      #|1.25
      #|
    ),
    None,
  ),
  (
    "format/case_15",
    (
      #|print(string.format("%a", 1/3))
      #|
    ),
    (
      #|0x1.5555555555555p-2
      #|
    ),
    None,
  ),
  (
    "format/case_16",
    (
      #|print(string.format("%A", 0.5))
      #|
    ),
    (
      #|0X1P-1
      #|
    ),
    None,
  ),
  (
    "format/case_17",
    (
      #|print(string.format("%q", "quote ' and \""))
      #|
    ),
    (
      #|"quote ' and \""
      #|
    ),
    None,
  ),
  (
    "format/case_18",
    (
      #|print(string.format("%+08d", 42))
      #|
    ),
    (
      #|+0000042
      #|
    ),
    None,
  ),
  (
    "format/case_19",
    (
      #|print(string.format("%#08x", 255))
      #|
    ),
    (
      #|0x0000ff
      #|
    ),
    None,
  ),
  (
    "format/case_20",
    (
      #|print(string.format("%-8s", "x"))
      #|
    ),
    (
      #|x       
      #|
    ),
    None,
  ),
  (
    "format/case_21",
    (
      #|print(string.format("%.3s", "abcdef"))
      #|
    ),
    (
      #|abc
      #|
    ),
    None,
  ),
  (
    "format/case_22",
    (
      #|print(string.format("%.0d", 0))
      #|
    ),
    (
      #|
      #|
    ),
    None,
  ),
  (
    "format/case_23",
    (
      #|print(string.format("%.4o", 8))
      #|
    ),
    (
      #|0010
      #|
    ),
    None,
  ),
  (
    "format/case_24",
    (
      #|print(string.format("%#.0a", 1.5))
      #|
    ),
    (
      #|0x2.p+0
      #|
    ),
    None,
  ),
  (
    "format/case_25",
    (
      #|print(string.format("%.1a", 1.5))
      #|
    ),
    (
      #|0x1.8p+0
      #|
    ),
    None,
  ),
  (
    "format/case_26",
    (
      #|print(string.format("%010a", 1.0))
      #|
    ),
    (
      #|0x00001p+0
      #|
    ),
    None,
  ),
  (
    "format/case_28",
    (
      #|print(string.format("%10.3e", 1/3))
      #|
    ),
    (
      #| 3.333e-01
      #|
    ),
    None,
  ),
  (
    "format/case_29",
    (
      #|print(string.format("%#g", 100.0))
      #|
    ),
    (
      #|100.000
      #|
    ),
    None,
  ),
  (
    "format/case_30",
    (
      #|print(string.format("%q", 3))
      #|
    ),
    (
      #|3
      #|
    ),
    None,
  ),
  (
    "format/case_31",
    (
      #|print(string.format("%q", 3.0))
      #|
    ),
    (
      #|0x1.8p+1
      #|
    ),
    None,
  ),
  (
    "format/case_32",
    (
      #|print(string.format("%q", -math.huge))
      #|
    ),
    (
      #|-1e9999
      #|
    ),
    None,
  ),
  (
    "format/case_33",
    (
      #|print(string.format("%q", "tab\t9here\0zero"))
      #|
    ),
    (
      #|"tab\0099here\0zero"
      #|
    ),
    None,
  ),
  (
    "format/case_34",
    (
      #|local ok, err = pcall(string.format, "%+s", "x"); print(ok, err)
      #|
    ),
    (
      #|false	invalid conversion specification: '%+s'
      #|
    ),
    None,
  ),
  (
    "format/case_35",
    (
      #|local ok, err = pcall(string.format, "%#d", 1); print(ok, err)
      #|
    ),
    (
      #|false	invalid conversion specification: '%#d'
      #|
    ),
    None,
  ),
  (
    "format/core",
    (
      #|print(string.format("%d|%i|%u|%x|%X|%o|%.0d|%.4x", -42, -42, -1, -1, -1, 8, 0, 15))
      #|print(string.format("%s|%.2s|%e|%E|%f|%g|%G", "text", "abc", 1.25, 1.25, 1.25, 1.25, 1.25))
      #|print(string.format("%#.0a|%.1a|%010a|%+8.1f", 1.5, 1.5, 1.0, 2.25))
      #|for _, format in ipairs({ "%100d", "%.100s", "%#q", "%F", "%#d", "%+s", "%05s", "%#c" }) do
      #|  local ok, message = pcall(string.format, format, 1)
      #|  print(ok, message)
      #|end
      #|
    ),
    (
      #|-42|-42|18446744073709551615|ffffffffffffffff|FFFFFFFFFFFFFFFF|10||000f
      #|text|ab|1.250000e+00|1.250000E+00|1.250000|1.25|1.25
      #|0x2.p+0|0x1.8p+0|0x00001p+0|    +2.2
      #|false	invalid conversion specification: '%100d'
      #|false	invalid conversion specification: '%.100s'
      #|false	specifier '%q' cannot have modifiers
      #|false	invalid conversion '%F' to 'format'
      #|false	invalid conversion specification: '%#d'
      #|false	invalid conversion specification: '%+s'
      #|false	invalid conversion specification: '%05s'
      #|false	invalid conversion specification: '%#c'
      #|
    ),
    None,
  ),
  (
    "gmatch/case_01",
    (
      #|local r={}; for x in ("a b c"):gmatch("%a+") do r[#r+1]=x end; print(table.concat(r,"|"))
      #|
    ),
    (
      #|a|b|c
      #|
    ),
    None,
  ),
  (
    "gmatch/case_02",
    (
      #|local r={}; for x in ("1,22,333"):gmatch("%d+") do r[#r+1]=x end; print(table.concat(r,"|"))
      #|
    ),
    (
      #|1|22|333
      #|
    ),
    None,
  ),
  (
    "gmatch/case_03",
    (
      #|local r={}; for x in ("a;b;c"):gmatch("[^;]+") do r[#r+1]=x end; print(table.concat(r,"|"))
      #|
    ),
    (
      #|a|b|c
      #|
    ),
    None,
  ),
  (
    "gmatch/case_04",
    (
      #|local r={}; for x in ("a;b;;c"):gmatch("([^;]*)") do r[#r+1]=x end; print(table.concat(r,"|"))
      #|
    ),
    (
      #|a|b||c
      #|
    ),
    None,
  ),
  (
    "gmatch/case_05",
    (
      #|local r={}; for x in ("abc"):gmatch(".") do r[#r+1]=x end; print(table.concat(r,"|"))
      #|
    ),
    (
      #|a|b|c
      #|
    ),
    None,
  ),
  (
    "gmatch/case_06",
    (
      #|local r={}; for x in ("abc"):gmatch("()") do r[#r+1]=x end; print(table.concat(r,"|"))
      #|
    ),
    (
      #|1|2|3|4
      #|
    ),
    None,
  ),
  (
    "gmatch/case_07",
    (
      #|local r={}; for x in ("a b"):gmatch("%S+") do r[#r+1]=x end; print(table.concat(r,"|"))
      #|
    ),
    (
      #|a|b
      #|
    ),
    None,
  ),
  (
    "gmatch/case_08",
    (
      #|local r={}; for x in ("ab12cd34"):gmatch("(%a+)(%d+)") do r[#r+1]=x end; print(table.concat(r,"|"))
      #|
    ),
    (
      #|ab|cd
      #|
    ),
    None,
  ),
  (
    "gmatch/case_09",
    (
      #|local r={}; for x in ("abc"):gmatch("%a",2) do r[#r+1]=x end; print(table.concat(r,"|"))
      #|
    ),
    (
      #|b|c
      #|
    ),
    None,
  ),
  (
    "gmatch/case_10",
    (
      #|local r={}; for x in ("abc"):gmatch("%a",0) do r[#r+1]=x end; print(table.concat(r,"|"))
      #|
    ),
    (
      #|a|b|c
      #|
    ),
    None,
  ),
  (
    "gmatch/case_11",
    (
      #|local r={}; for x in ("abc"):gmatch("b*") do r[#r+1]=x end; print(table.concat(r,"|"))
      #|
    ),
    (
      #||b|
      #|
    ),
    None,
  ),
  (
    "gmatch/case_12",
    (
      #|local r={}; for x in ("a1b2"):gmatch("(%a)(%d)") do r[#r+1]=x end; print(table.concat(r,"|"))
      #|
    ),
    (
      #|a|b
      #|
    ),
    None,
  ),
  (
    "gsub/case_01",
    (
      #|print(("abc"):gsub("a","A"))
      #|
    ),
    (
      #|Abc	1
      #|
    ),
    None,
  ),
  (
    "gsub/case_02",
    (
      #|print(("abc"):gsub("(%a)","[%1]"))
      #|
    ),
    (
      #|[a][b][c]	3
      #|
    ),
    None,
  ),
  (
    "gsub/case_03",
    (
      #|print(("ab12"):gsub("(%a+)(%d+)","%2:%1"))
      #|
    ),
    (
      #|12:ab	1
      #|
    ),
    None,
  ),
  (
    "gsub/case_04",
    (
      #|print(("abc"):gsub("","-"))
      #|
    ),
    (
      #|-a-b-c-	4
      #|
    ),
    None,
  ),
  (
    "gsub/case_05",
    (
      #|print(("a1 b2"):gsub("(%a)(%d)","%2%1"))
      #|
    ),
    (
      #|1a 2b	2
      #|
    ),
    None,
  ),
  (
    "gsub/case_06",
    (
      #|print(("abc"):gsub("(%a)","%0"))
      #|
    ),
    (
      #|abc	3
      #|
    ),
    None,
  ),
  (
    "gsub/case_07",
    (
      #|print(("abc"):gsub("(%a)","%%"))
      #|
    ),
    (
      #|%%%	3
      #|
    ),
    None,
  ),
  (
    "gsub/case_08",
    (
      #|print(("abc"):gsub("a","x",0))
      #|
    ),
    (
      #|abc	0
      #|
    ),
    None,
  ),
  (
    "gsub/case_09",
    (
      #|print(("abcabc"):gsub("a","x",1))
      #|
    ),
    (
      #|xbcabc	1
      #|
    ),
    None,
  ),
  (
    "gsub/case_10",
    (
      #|print(("abcabc"):gsub("a","x",2))
      #|
    ),
    (
      #|xbcxbc	2
      #|
    ),
    None,
  ),
  (
    "gsub/case_11",
    (
      #|print(("abc"):gsub("(%a)",function(x) return x:upper() end))
      #|
    ),
    (
      #|ABC	3
      #|
    ),
    None,
  ),
  (
    "gsub/case_12",
    (
      #|print(("a1 b2"):gsub("(%a)(%d)",function(a,b) return b..a end))
      #|
    ),
    (
      #|1a 2b	2
      #|
    ),
    None,
  ),
  (
    "gsub/case_13",
    (
      #|local m={a="A",b="B"}; print(("abc"):gsub("%a",m))
      #|
    ),
    (
      #|ABc	3
      #|
    ),
    None,
  ),
  (
    "gsub/case_14",
    (
      #|local m={a="A"}; print(("abc"):gsub("%a",m))
      #|
    ),
    (
      #|Abc	3
      #|
    ),
    None,
  ),
  (
    "gsub/case_15",
    (
      #|print(("abc"):gsub("%a",function() return false end))
      #|
    ),
    (
      #|abc	3
      #|
    ),
    None,
  ),
  (
    "gsub/case_16",
    (
      #|print(("abc"):gsub("%a",function() return nil end))
      #|
    ),
    (
      #|abc	3
      #|
    ),
    None,
  ),
  (
    "gsub/case_17",
    (
      #|print(("a1"):gsub("(%a)(%d)","%1-%2-%0"))
      #|
    ),
    (
      #|a-1-a1	1
      #|
    ),
    None,
  ),
  (
    "gsub/case_18",
    (
      #|print(("a;b;c"):gsub("([^;]+)","<%1>"))
      #|
    ),
    (
      #|<a>;<b>;<c>	3
      #|
    ),
    None,
  ),
  (
    "gsub/case_19",
    (
      #|print(("aaa"):gsub("a*","x"))
      #|
    ),
    (
      #|x	1
      #|
    ),
    None,
  ),
  (
    "gsub/case_20",
    (
      #|print(("aaa"):gsub("a-","x"))
      #|
    ),
    (
      #|xaxaxax	4
      #|
    ),
    None,
  ),
  (
    "gsub/case_21",
    (
      #|print(("abc"):gsub("b","2",1))
      #|
    ),
    (
      #|a2c	1
      #|
    ),
    None,
  ),
  (
    "gsub/case_22",
    (
      #|print(("abc"):gsub("b","2",9))
      #|
    ),
    (
      #|a2c	1
      #|
    ),
    None,
  ),
  (
    "gsub/case_23",
    (
      #|local ok, err=pcall(string.gsub,"abc","a","%q"); print(ok,err)
      #|
    ),
    (
      #|false	invalid use of '%' in replacement string
      #|
    ),
    None,
  ),
  (
    "gsub/case_24",
    (
      #|local ok, err=pcall(string.gsub,"abc","(a)","%2"); print(ok,err)
      #|
    ),
    (
      #|false	invalid capture index %2
      #|
    ),
    None,
  ),
  (
    "gsub/case_25",
    (
      #|local ok, err=pcall(string.gsub,"x",".",function() return true end); print(ok,err)
      #|
    ),
    (
      #|false	invalid replacement value (a boolean)
      #|
    ),
    None,
  ),
  (
    "idioms/core",
    (
      #|package.path = "./mods/?.lua"
      #|
      #|local Set = require("lib/set")
      #|_G.Set = Set
      #|local values = Set { "apple", "pear" }
      #|print(values.apple, values.orange)
      #|
      #|local Sequence = require("lib/sequence")
      #|local sequence = Sequence { "north", "south" }
      #|print(table.concat(sequence, ","))
      #|
      #|local Utils = require("lib/utils")
      #|print(table.concat(Utils.string_list_tokens("a; b ;c"), "|"))
      #|print(table.concat(Utils.tokenize_common("a,b (c);d"), "|"))
      #|print(Utils.is_number("12.5"), Utils.is_number("x"))
      #|
      #|Set = Set
      #|local Measure = require("lib/measure")
      #|print(Measure.parse_value_speed("50 mph"), Measure.parse_value_speed("30"))
      #|print(Measure.parse_value_meters("3'6\""), Measure.parse_value_meters("2,5"))
      #|print(Measure.parse_value_meters("x"))
      #|
      #|
    ),
    (
      #|true	nil
      #|north,south
      #|a|b|c
      #|a,b|(c);d
      #|true	false
      #|80.45	30
      #|1.0668	2.5
      #|
      #|
    ),
    None,
  ),
  (
    "idioms/measure_comma",
    (
      #|package.path = "./mods/?.lua"
      #|Set = require("lib/set")
      #|local Measure = require("lib/measure")
      #|print(Measure.parse_value_meters("2,5"), Measure.parse_value_meters("12,75 m"))
      #|
    ),
    (
      #|2.5	12.75
      #|
    ),
    None,
  ),
  (
    "idioms/measure_invalid",
    (
      #|package.path = "./mods/?.lua"
      #|Set = require("lib/set")
      #|local Measure = require("lib/measure")
      #|print(Measure.parse_value_speed("walk"), Measure.parse_value_meters("unknown"))
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "idioms/measure_meters",
    (
      #|package.path = "./mods/?.lua"
      #|Set = require("lib/set")
      #|local Measure = require("lib/measure")
      #|print(Measure.parse_value_meters("3'6\""), Measure.parse_value_meters("2.5 m"))
      #|
    ),
    (
      #|1.0668	2.5
      #|
    ),
    None,
  ),
  (
    "idioms/measure_speed",
    (
      #|package.path = "./mods/?.lua"
      #|Set = require("lib/set")
      #|local Measure = require("lib/measure")
      #|print(Measure.parse_value_speed("50 mph"), Measure.parse_value_speed("30 mp/h"))
      #|
    ),
    (
      #|80.45	48.27
      #|
    ),
    None,
  ),
  (
    "idioms/measure_weight",
    (
      #|package.path = "./mods/?.lua"
      #|Set = require("lib/set")
      #|local Measure = require("lib/measure")
      #|print(Measure.parse_value_kilograms("1000 kg"), Measure.parse_value_kilograms("100 lbs"))
      #|
    ),
    (
      #|1000	45.359237
      #|
    ),
    None,
  ),
  (
    "idioms/pprint",
    (
      #|package.path = "./mods/?.lua"
      #|local pprint = require("lib/pprint")
      #|print(pprint.pformat({ z = 1, a = { x = true }, [3] = "three" }))
      #|
    ),
    (
      #|{ 
      #|  [3] = 'three',
      #|  a = { 
      #|    x = true 
      #|  },
      #|  z = 1 
      #|}
      #|
    ),
    None,
  ),
  (
    "idioms/pprint_array",
    (
      #|package.path = "./mods/?.lua"
      #|local pprint = require("lib/pprint")
      #|print(pprint.pformat({ "red", "green", "blue" }))
      #|
    ),
    (
      #|{ 'red', 'green', 'blue' }
      #|
    ),
    None,
  ),
  (
    "idioms/sequence_concat",
    (
      #|package.path = "./mods/?.lua"
      #|local Sequence = require("lib/sequence")
      #|print(table.concat(Sequence { "one", "two", "three" }, "/"))
      #|
    ),
    (
      #|one/two/three
      #|
    ),
    None,
  ),
  (
    "idioms/sequence_empty",
    (
      #|package.path = "./mods/?.lua"
      #|local Sequence = require("lib/sequence")
      #|print(#Sequence {})
      #|
    ),
    (
      #|0
      #|
    ),
    None,
  ),
  (
    "idioms/set_empty",
    (
      #|package.path = "./mods/?.lua"
      #|local Set = require("lib/set")
      #|local values = Set {}
      #|print(values.any)
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "idioms/set_lookup",
    (
      #|package.path = "./mods/?.lua"
      #|local Set = require("lib/set")
      #|local values = Set { "bus", "car", "taxi" }
      #|print(values.bus, values.car, values.bike)
      #|
    ),
    (
      #|true	true	nil
      #|
    ),
    None,
  ),
  (
    "idioms/tags",
    (
      #|package.path = "./mods/?.lua"
      #|local Tags = require("lib/tags")
      #|local way = { tags = { speed = "50", ["speed:forward"] = "40" } }
      #|function way.get_value_by_key(self, key)
      #|  return self.tags[key]
      #|end
      #|local forward, backward = Tags.get_forward_backward_by_key(
      #|  way,
      #|  { is_forward_oneway = false, is_reverse_oneway = false },
      #|  "speed"
      #|)
      #|print(forward, backward)
      #|print(Tags.get_value_by_prefixed_sequence(way, { "car", "vehicle" }, "access"))
      #|
    ),
    (
      #|40	50
      #|
      #|
    ),
    None,
  ),
  (
    "idioms/tags_oneway",
    (
      #|package.path = "./mods/?.lua"
      #|local Tags = require("lib/tags")
      #|local way = { values = { speed = "50" } }
      #|function way.get_value_by_key(self, key)
      #|  return self.values[key]
      #|end
      #|local forward, backward = Tags.get_forward_backward_by_key(
      #|  way,
      #|  { is_forward_oneway = true },
      #|  "speed"
      #|)
      #|print(forward, backward)
      #|
    ),
    (
      #|50	nil
      #|
    ),
    None,
  ),
  (
    "idioms/tags_sequence",
    (
      #|package.path = "./mods/?.lua"
      #|local Tags = require("lib/tags")
      #|local way = { values = { ["speed:advisory"] = "25" } }
      #|function way.get_value_by_key(self, key)
      #|  return self.values[key]
      #|end
      #|local forward, backward = Tags.get_forward_backward_by_set(
      #|  way,
      #|  {},
      #|  { "speed", "speed:advisory" }
      #|)
      #|print(forward, backward)
      #|
    ),
    (
      #|25	25
      #|
    ),
    None,
  ),
  (
    "idioms/tags_suffix",
    (
      #|package.path = "./mods/?.lua"
      #|local Tags = require("lib/tags")
      #|local way = { values = { ["motorcar:oneway"] = "yes", ["access:vehicle"] = "permissive" } }
      #|function way.get_value_by_key(self, key)
      #|  return self.values[key]
      #|end
      #|print(Tags.get_value_by_postfixed_sequence(way, { "bicycle", "motorcar" }, "oneway"))
      #|print(Tags.get_value_by_prefixed_sequence(way, { "car", "vehicle" }, "access"))
      #|
    ),
    (
      #|yes
      #|permissive
      #|
    ),
    None,
  ),
  (
    "idioms/utils_empty",
    (
      #|package.path = "./mods/?.lua"
      #|local Utils = require("lib/utils")
      #|print(#Utils.string_list_tokens(""), #Utils.tokenize_common("  \t "))
      #|
    ),
    (
      #|0	0
      #|
    ),
    None,
  ),
  (
    "idioms/utils_numbers",
    (
      #|package.path = "./mods/?.lua"
      #|local Utils = require("lib/utils")
      #|print(Utils.is_number("12"), Utils.is_number("2.5"), Utils.is_number("no"))
      #|
    ),
    (
      #|true	true	false
      #|
    ),
    None,
  ),
  (
    "idioms/utils_tokens",
    (
      #|package.path = "./mods/?.lua"
      #|local Utils = require("lib/utils")
      #|print(table.concat(Utils.tokenize_common("alpha beta\tgamma"), ":"))
      #|
    ),
    (
      #|alpha:beta:gamma
      #|
    ),
    None,
  ),
  (
    "idioms/utils_trim",
    (
      #|package.path = "./mods/?.lua"
      #|local Utils = require("lib/utils")
      #|print(table.concat(Utils.string_list_tokens(" first ; second ;third "), "|"))
      #|
    ),
    (
      #|first|second|third
      #|
    ),
    None,
  ),
  (
    "inline/case_01",
    (
      #|local x="road"; print(string.format("%s-%d",x,42))
      #|
    ),
    (
      #|road-42
      #|
    ),
    None,
  ),
  (
    "inline/case_02",
    (
      #|local a,b="left","right"; print(a..":"..b)
      #|
    ),
    (
      #|left:right
      #|
    ),
    None,
  ),
  (
    "inline/case_03",
    (
      #|local function join(a,b) return a.."/"..b end; print(join("one","two"))
      #|
    ),
    (
      #|one/two
      #|
    ),
    None,
  ),
  (
    "inline/case_04",
    (
      #|local tokens={}; for word in ("a b c"):gmatch("%S+") do tokens[#tokens+1]=word end; print(table.concat(tokens,","))
      #|
    ),
    (
      #|a,b,c
      #|
    ),
    None,
  ),
  (
    "inline/case_05",
    (
      #|local value="12"; print(tonumber(value)+3,string.format("%.1f",2.25))
      #|
    ),
    (
      #|15	2.2
      #|
    ),
    None,
  ),
  (
    "inline/case_06",
    (
      #|local items={"z","a","m"}; table.sort(items); print(table.concat(items,"|"))
      #|
    ),
    (
      #|a|m|z
      #|
    ),
    None,
  ),
  (
    "io_os/case_01",
    (
      #|io.write("alpha", "-", 12, "\n")
      #|
    ),
    (
      #|alpha-12
      #|
    ),
    None,
  ),
  (
    "io_os/case_02",
    (
      #|io.write(2.0," ",1e15," ",3," ",-0.0,"\n")
      #|
    ),
    (
      #|2 1e+15 3 -0
      #|
    ),
    None,
  ),
  (
    "io_os/case_03",
    (
      #|local f=io.stdout; f:write("a"):write("b"):flush(); io.write("\n")
      #|
    ),
    (
      #|ab
      #|
    ),
    None,
  ),
  (
    "io_os/case_04",
    (
      #|io.stderr:write("err"); io.stderr:flush(); print(type(io.stdout),type(io.stderr))
      #|
    ),
    (
      #|userdata	userdata
      #|
    ),
    None,
  ),
  (
    "io_os/case_05",
    (
      #|print(os.getenv("LUATEST_NAME"),os.getenv("LUATEST_EMPTY"))
      #|
    ),
    (
      #|reader	
      #|
    ),
    None,
  ),
  (
    "io_os/case_06",
    (
      #|local ok,e=pcall(io.write,{}); print(ok,e)
      #|
    ),
    (
      #|false	bad argument #1 to 'io.write' (string expected, got table)
      #|
    ),
    None,
  ),
  (
    "loadfile/case_01",
    (
      #|local f=assert(loadfile("./mods/value.lua")); print(f())
      #|
    ),
    (
      #|value	23
      #|
    ),
    None,
  ),
  (
    "loadfile/case_02",
    (
      #|print(dofile("./mods/value.lua"))
      #|
    ),
    (
      #|value	23
      #|
    ),
    None,
  ),
  (
    "loadfile/case_03",
    (
      #|local env={x=40}; local f=assert(loadfile("./mods/env.lua","t",env)); print(f())
      #|
    ),
    (
      #|42
      #|
    ),
    None,
  ),
  (
    "loadfile/case_04",
    (
      #|local f,e=loadfile("missing.lua"); print(f,e:match("^[^:]+"))
      #|
    ),
    (
      #|nil	cannot open missing.lua
      #|
    ),
    None,
  ),
  (
    "loadfile/case_05",
    (
      #|local ok,e=pcall(dofile,"missing.lua"); print(ok,e:match("^[^:]+"))
      #|
    ),
    (
      #|false	cannot open missing.lua
      #|
    ),
    None,
  ),
  (
    "loadfile/case_06",
    (
      #|local ok,value=pcall(loadfile,"./mods/value.lua"); print(ok,type(value)); print(value())
      #|
    ),
    (
      #|true	function
      #|value	23
      #|
    ),
    None,
  ),
  (
    "math/case_01",
    (
      #|print(math.abs(-12),math.abs(3.5))
      #|
    ),
    (
      #|12	3.5
      #|
    ),
    None,
  ),
  (
    "math/case_02",
    (
      #|print(math.abs(math.mininteger)==math.mininteger)
      #|
    ),
    (
      #|true
      #|
    ),
    None,
  ),
  (
    "math/case_03",
    (
      #|print(math.ceil(-0.5),math.floor(3.7))
      #|
    ),
    (
      #|0	3
      #|
    ),
    None,
  ),
  (
    "math/case_04",
    (
      #|print(math.type(math.floor(3.7)),math.type(math.floor(3.0)))
      #|
    ),
    (
      #|integer	integer
      #|
    ),
    None,
  ),
  (
    "math/case_05",
    (
      #|print(math.fmod(-7,3),math.modf(3.75))
      #|
    ),
    (
      #|-1	3	0.75
      #|
    ),
    None,
  ),
  (
    "math/case_06",
    (
      #|print(math.tointeger("12"),math.tointeger("2.5"),math.tointeger("x"))
      #|
    ),
    (
      #|12	nil	nil
      #|
    ),
    None,
  ),
  (
    "math/case_07",
    (
      #|print(math.type(1),math.type(1.0),math.type("1"))
      #|
    ),
    (
      #|integer	float	nil
      #|
    ),
    None,
  ),
  (
    "math/case_08",
    (
      #|print(math.min(3,1,2),math.max(3,1,2))
      #|
    ),
    (
      #|1	3
      #|
    ),
    None,
  ),
  (
    "math/case_09",
    (
      #|print(string.format("%.10g",math.exp(1)),string.format("%.10g",math.log(math.exp(1))))
      #|
    ),
    (
      #|2.718281828	1
      #|
    ),
    None,
  ),
  (
    "math/case_10",
    (
      #|print(math.log(8,2),math.log(100,10))
      #|
    ),
    (
      #|3.0	2.0
      #|
    ),
    None,
  ),
  (
    "math/case_11",
    (
      #|print(string.format("%.10g",math.sin(math.pi/2)),string.format("%.10g",math.cos(0)))
      #|
    ),
    (
      #|1	1
      #|
    ),
    None,
  ),
  (
    "math/case_12",
    (
      #|print(string.format("%.10g",math.tan(0)),string.format("%.10g",math.sqrt(2)))
      #|
    ),
    (
      #|0	1.414213562
      #|
    ),
    None,
  ),
  (
    "math/case_13",
    (
      #|print(string.format("%.10g",math.asin(1)),string.format("%.10g",math.acos(1)))
      #|
    ),
    (
      #|1.570796327	0
      #|
    ),
    None,
  ),
  (
    "math/case_14",
    (
      #|print(string.format("%.10g",math.atan(1)))
      #|
    ),
    (
      #|0.7853981634
      #|
    ),
    None,
  ),
  (
    "math/case_15",
    (
      #|print(math.ult(-1,1),math.pi>3,math.huge==math.huge)
      #|
    ),
    (
      #|false	true	true
      #|
    ),
    None,
  ),
  (
    "patterns/case_01",
    (
      #|local value = string.match("\t", "([%c\\\\])")
      #|print(value)
      #|
    ),
    (
      #|	
      #|
    ),
    None,
  ),
  (
    "patterns/case_02",
    (
      #|local value = string.match("\\", "([%c\\\\])")
      #|print(value)
      #|
    ),
    (
      #|\
      #|
    ),
    None,
  ),
  (
    "patterns/case_03",
    (
      #|local value = string.match("a", "([%c\\\\])")
      #|print(value)
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "patterns/case_04",
    (
      #|local value = string.match("alpha_1", "^[%a_][%a%d_]*$")
      #|print(value)
      #|
    ),
    (
      #|alpha_1
      #|
    ),
    None,
  ),
  (
    "patterns/case_05",
    (
      #|local value = string.match("_x", "^[%a_][%a%d_]*$")
      #|print(value)
      #|
    ),
    (
      #|_x
      #|
    ),
    None,
  ),
  (
    "patterns/case_06",
    (
      #|local value = string.match("1x", "^[%a_][%a%d_]*$")
      #|print(value)
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "patterns/case_07",
    (
      #|local value = string.match("123", "%d+")
      #|print(value)
      #|
    ),
    (
      #|123
      #|
    ),
    None,
  ),
  (
    "patterns/case_08",
    (
      #|local value = string.match("x42", "%d+")
      #|print(value)
      #|
    ),
    (
      #|42
      #|
    ),
    None,
  ),
  (
    "patterns/case_09",
    (
      #|local value = string.match("x", "%d+")
      #|print(value)
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "patterns/case_10",
    (
      #|local value = string.match("[[abc]]", "%[%[")
      #|print(value)
      #|
    ),
    (
      #|[[
      #|
    ),
    None,
  ),
  (
    "patterns/case_11",
    (
      #|local value = string.match("x[[", "%[%[")
      #|print(value)
      #|
    ),
    (
      #|[[
      #|
    ),
    None,
  ),
  (
    "patterns/case_12",
    (
      #|local value = string.match("[", "%[%[")
      #|print(value)
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "patterns/case_13",
    (
      #|local value = string.match("   ", "^ +$")
      #|print(value)
      #|
    ),
    (
      #|   
      #|
    ),
    None,
  ),
  (
    "patterns/case_14",
    (
      #|local value = string.match("x", "^ +$")
      #|print(value)
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "patterns/case_15",
    (
      #|local value = string.match("", "^ +$")
      #|print(value)
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "patterns/case_16",
    (
      #|local value = string.match("a, \t", ",%s*$")
      #|print(value)
      #|
    ),
    (
      #|, 	
      #|
    ),
    None,
  ),
  (
    "patterns/case_17",
    (
      #|local value = string.match("a,b", ",%s*$")
      #|print(value)
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "patterns/case_18",
    (
      #|local value = string.match("x,", ",%s*$")
      #|print(value)
      #|
    ),
    (
      #|,
      #|
    ),
    None,
  ),
  (
    "patterns/case_19",
    (
      #|local value = string.match("a;b", "[^;]+")
      #|print(value)
      #|
    ),
    (
      #|a
      #|
    ),
    None,
  ),
  (
    "patterns/case_20",
    (
      #|local value = string.match(";;", "[^;]+")
      #|print(value)
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "patterns/case_21",
    (
      #|local value = string.match("", "[^;]+")
      #|print(value)
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "patterns/case_22",
    (
      #|local value = string.match("  text  ", "^%s*(.-)%s*$")
      #|print(value)
      #|
    ),
    (
      #|text
      #|
    ),
    None,
  ),
  (
    "patterns/case_23",
    (
      #|local value = string.match(" x ", "^%s*(.-)%s*$")
      #|print(value)
      #|
    ),
    (
      #|x
      #|
    ),
    None,
  ),
  (
    "patterns/case_24",
    (
      #|local value = string.match("", "^%s*(.-)%s*$")
      #|print(value)
      #|
    ),
    (
      #|
      #|
    ),
    None,
  ),
  (
    "patterns/case_25",
    (
      #|local value = string.match("123x", "%d*")
      #|print(value)
      #|
    ),
    (
      #|123
      #|
    ),
    None,
  ),
  (
    "patterns/case_26",
    (
      #|local value = string.match("abc", "%d*")
      #|print(value)
      #|
    ),
    (
      #|
      #|
    ),
    None,
  ),
  (
    "patterns/case_27",
    (
      #|local value = string.match("", "%d*")
      #|print(value)
      #|
    ),
    (
      #|
      #|
    ),
    None,
  ),
  (
    "patterns/case_28",
    (
      #|local value = string.match("12.5x", "%d+%.?%d*")
      #|print(value)
      #|
    ),
    (
      #|12.5
      #|
    ),
    None,
  ),
  (
    "patterns/case_29",
    (
      #|local value = string.match("42", "%d+%.?%d*")
      #|print(value)
      #|
    ),
    (
      #|42
      #|
    ),
    None,
  ),
  (
    "patterns/case_30",
    (
      #|local value = string.match("x", "%d+%.?%d*")
      #|print(value)
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "patterns/case_31",
    (
      #|local value = string.match("'abc'", "'.*")
      #|print(value)
      #|
    ),
    (
      #|'abc'
      #|
    ),
    None,
  ),
  (
    "patterns/case_32",
    (
      #|local value = string.match("plain", "'.*")
      #|print(value)
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "patterns/case_33",
    (
      #|local value = string.match("'x'y", "'.*")
      #|print(value)
      #|
    ),
    (
      #|'x'y
      #|
    ),
    None,
  ),
  (
    "patterns/case_34",
    (
      #|local value = string.match("a|b", "([^|]*)|")
      #|print(value)
      #|
    ),
    (
      #|a
      #|
    ),
    None,
  ),
  (
    "patterns/case_35",
    (
      #|local value = string.match("|x", "([^|]*)|")
      #|print(value)
      #|
    ),
    (
      #|
      #|
    ),
    None,
  ),
  (
    "patterns/case_36",
    (
      #|local value = string.match("no", "([^|]*)|")
      #|print(value)
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "patterns/case_37",
    (
      #|local value = string.match("en:road", "%a%a:(%a+)")
      #|print(value)
      #|
    ),
    (
      #|road
      #|
    ),
    None,
  ),
  (
    "patterns/case_38",
    (
      #|local value = string.match("x:road", "%a%a:(%a+)")
      #|print(value)
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "patterns/case_39",
    (
      #|local value = string.match("en:42", "%a%a:(%a+)")
      #|print(value)
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "patterns/case_40",
    (
      #|local value = string.match("a;b;;c", "([^;]*)")
      #|print(value)
      #|
    ),
    (
      #|a
      #|
    ),
    None,
  ),
  (
    "patterns/case_41",
    (
      #|local value = string.match(";", "([^;]*)")
      #|print(value)
      #|
    ),
    (
      #|
      #|
    ),
    None,
  ),
  (
    "patterns/case_42",
    (
      #|local value = string.match("abc", "([^;]*)")
      #|print(value)
      #|
    ),
    (
      #|abc
      #|
    ),
    None,
  ),
  (
    "patterns/core",
    (
      #|print(string.match("road42", "^(%a+)(%d+)$"))
      #|print(string.match("ab abab", "(ab)%s+%1"))
      #|print(string.match("(a(b)c)", "%b()"))
      #|print(string.match(" one two", "%f[%a](%a+)"))
      #|print(string.match("aaaab", "a-b"))
      #|local first, last, left, right = string.find("key=27", "(%a+)=(%d+)")
      #|print(first, last, left, right)
      #|local replaced, count = string.gsub("a1 b2", "(%a)(%d)", "%2:%1:%0:%%")
      #|print(replaced, count)
      #|for capture in string.gmatch("a;b;;c", "([^;]*)") do
      #|  print("[" .. capture .. "]")
      #|end
      #|for _, pattern in ipairs({"%", "[", "%f", "%1", ")"}) do
      #|  local ok, message = pcall(string.match, "a", pattern)
      #|  print(ok, message)
      #|end
      #|
    ),
    (
      #|road	42
      #|ab
      #|(a(b)c)
      #|one
      #|aaaab
      #|1	6	key	27
      #|1:a:a1:% 2:b:b2:%	2
      #|[a]
      #|[b]
      #|[]
      #|[c]
      #|false	malformed pattern (ends with '%')
      #|false	malformed pattern (missing ']')
      #|false	missing '[' after '%f' in pattern
      #|false	invalid capture index %1
      #|false	invalid pattern capture
      #|
    ),
    None,
  ),
  (
    "require/case_01",
    (
      #|package.path="./mods/?.lua"; print(require("alpha").value)
      #|
    ),
    (
      #|1
      #|
    ),
    None,
  ),
  (
    "require/case_02",
    (
      #|package.path="./mods/?.lua"; print(require("lib/set").name)
      #|
    ),
    (
      #|set
      #|
    ),
    None,
  ),
  (
    "require/case_03",
    (
      #|package.path="./mods/?.lua"; local a=require("alpha"); local b=require("alpha"); print(a.value,b.value,alpha_count)
      #|
    ),
    (
      #|1	1	1
      #|
    ),
    None,
  ),
  (
    "require/case_04",
    (
      #|package.path="./mods/?.lua"; local a=require("nilmod"); local b=require("nilmod"); print(a,b,nilmod_count,package.loaded.nilmod)
      #|
    ),
    (
      #|true	true	1	true
      #|
    ),
    None,
  ),
  (
    "require/case_05",
    (
      #|package.path="./mods/?.lua"; local a=require("falsemod"); local b=require("falsemod"); print(a,b,falsemod_count)
      #|
    ),
    (
      #|false	false	2
      #|
    ),
    None,
  ),
  (
    "require/case_06",
    (
      #|package.path="./mods/?.lua"; package.preload.localmod=function(name) return {name=name} end; print(require("localmod").name)
      #|
    ),
    (
      #|localmod
      #|
    ),
    None,
  ),
  (
    "require/case_07",
    (
      #|package.path="./mods/?.lua"; package.loaded.manual={value=17}; print(require("manual").value)
      #|
    ),
    (
      #|17
      #|
    ),
    None,
  ),
  (
    "require/case_08",
    (
      #|package.path="./mods/?.lua"; print(require("nested").value)
      #|
    ),
    (
      #|11
      #|
    ),
    None,
  ),
  (
    "require/case_09",
    (
      #|package.path="./mods/?.lua"; print(package.searchpath("alpha",package.path))
      #|
    ),
    (
      #|./mods/alpha.lua
      #|
    ),
    None,
  ),
  (
    "require/case_10",
    (
      #|package.path="./mods/?.lua;./mods/?/init.lua"; print(require("initmod").value)
      #|
    ),
    (
      #|init
      #|
    ),
    None,
  ),
  (
    "require/case_11",
    (
      #|local ok,e=pcall(require,"missing.name"); print(ok,e:match("^[^\n]+"))
      #|
    ),
    (
      #|false	module 'missing.name' not found:
      #|
    ),
    None,
  ),
  (
    "require/case_12",
    (
      #|package.path="./mods/?.lua"; table.insert(package.searchers,1,function(name) if name=="extra" then return function(n,data) return data..":"..n end,"payload" end end); print(require("extra"))
      #|
    ),
    (
      #|payload:extra	payload
      #|
    ),
    None,
  ),
  (
    "require/case_13",
    (
      #|package.path="./mods/?.lua"; package.loaded.alpha=false; print(require("alpha").value,alpha_count)
      #|
    ),
    (
      #|1	1
      #|
    ),
    None,
  ),
  (
    "require/case_14",
    (
      #|package.path="./mods/?.lua"; local value=require("cycle"); print(value.name,value.self==value)
      #|
    ),
    (
      #|cycle	true
      #|
    ),
    None,
  ),
  (
    "require/case_15",
    (
      #|package.path="./mods/?.lua"; package.preload.once=function() once_count=(once_count or 0)+1; return {count=once_count} end; local a=require("once"); local b=require("once"); print(a.count,b.count,once_count)
      #|
    ),
    (
      #|1	1	1
      #|
    ),
    None,
  ),
  (
    "strarith/case_01",
    (
      #|print("10"+1,"3.0"+1,"0x10"+0)
      #|
    ),
    (
      #|11	4.0	16
      #|
    ),
    None,
  ),
  (
    "strarith/case_02",
    (
      #|print("10"*"2","3"^2)
      #|
    ),
    (
      #|20	9.0
      #|
    ),
    None,
  ),
  (
    "strarith/case_03",
    (
      #|print(7//"2", #"abc" + "2")
      #|
    ),
    (
      #|3	5
      #|
    ),
    None,
  ),
  (
    "strarith/case_04",
    (
      #|print("8"-3,"9"/"3","8"%"3")
      #|
    ),
    (
      #|5	3.0	2
      #|
    ),
    None,
  ),
  (
    "strarith/case_05",
    (
      #|local ok,e=pcall(function() return "a"+1 end); print(ok,e:match("attempt.*"))
      #|
    ),
    (
      #|false	attempt to add a 'string' with a 'number'
      #|
    ),
    None,
  ),
  (
    "strarith/case_06",
    (
      #|local ok,e=pcall(function() return -"a" end); print(ok,e:match("attempt.*"))
      #|
    ),
    (
      #|false	attempt to unm a 'string' with a 'string'
      #|
    ),
    None,
  ),
  (
    "strarith/case_07",
    (
      #|local t=setmetatable({}, {__add=function(a,b) return "table:"..b end}); print(t+"x")
      #|
    ),
    (
      #|table:x
      #|
    ),
    None,
  ),
  (
    "strarith/case_08",
    (
      #|print("2".." apples")
      #|
    ),
    (
      #|2 apples
      #|
    ),
    None,
  ),
  (
    "strarith/case_09",
    (
      #|print("3.0"=="3")
      #|
    ),
    (
      #|false
      #|
    ),
    None,
  ),
  (
    "strarith/case_10",
    (
      #|local t=setmetatable({}, {__add=function() return 7 end}); print(t+"a")
      #|
    ),
    (
      #|7
      #|
    ),
    None,
  ),
  (
    "strbasic/case_01",
    (
      #|print(string.len(""))
      #|
    ),
    (
      #|0
      #|
    ),
    None,
  ),
  (
    "strbasic/case_02",
    (
      #|print(string.len("a"))
      #|
    ),
    (
      #|1
      #|
    ),
    None,
  ),
  (
    "strbasic/case_03",
    (
      #|print(string.len("hello"))
      #|
    ),
    (
      #|5
      #|
    ),
    None,
  ),
  (
    "strbasic/case_04",
    (
      #|print(string.len("a b"))
      #|
    ),
    (
      #|3
      #|
    ),
    None,
  ),
  (
    "strbasic/case_06",
    (
      #|print(string.sub("abc", 1, 1))
      #|
    ),
    (
      #|a
      #|
    ),
    None,
  ),
  (
    "strbasic/case_07",
    (
      #|print(string.sub("abc", 2, 3))
      #|
    ),
    (
      #|bc
      #|
    ),
    None,
  ),
  (
    "strbasic/case_08",
    (
      #|print(string.sub("abc", -2, -1))
      #|
    ),
    (
      #|bc
      #|
    ),
    None,
  ),
  (
    "strbasic/case_09",
    (
      #|print(string.sub("hello", 1, -1))
      #|
    ),
    (
      #|hello
      #|
    ),
    None,
  ),
  (
    "strbasic/case_11",
    (
      #|print(string.upper("abc"), string.lower("abc"))
      #|
    ),
    (
      #|ABC	abc
      #|
    ),
    None,
  ),
  (
    "strbasic/case_12",
    (
      #|print(string.upper("Lua 5.4"), string.lower("Lua 5.4"))
      #|
    ),
    (
      #|LUA 5.4	lua 5.4
      #|
    ),
    None,
  ),
  (
    "strbasic/case_14",
    (
      #|print(string.upper("123abc"), string.lower("123abc"))
      #|
    ),
    (
      #|123ABC	123abc
      #|
    ),
    None,
  ),
  (
    "strbasic/case_16",
    (
      #|print(string.rep("a", 0, "-"))
      #|
    ),
    (
      #|
      #|
    ),
    None,
  ),
  (
    "strbasic/case_17",
    (
      #|print(string.rep("ab", 1, ":"))
      #|
    ),
    (
      #|ab
      #|
    ),
    None,
  ),
  (
    "strbasic/case_18",
    (
      #|print(string.rep("xy", 3, "-"))
      #|
    ),
    (
      #|xy-xy-xy
      #|
    ),
    None,
  ),
  (
    "strbasic/case_21",
    (
      #|print(string.byte("abc", 1, 3))
      #|
    ),
    (
      #|97	98	99
      #|
    ),
    None,
  ),
  (
    "strbasic/case_22",
    (
      #|print(string.byte("abc", -2, -1))
      #|
    ),
    (
      #|98	99
      #|
    ),
    None,
  ),
  (
    "strbasic/case_23",
    (
      #|print(string.byte("", 1, 1))
      #|
    ),
    (
      #|
      #|
    ),
    None,
  ),
  (
    "strbasic/case_26",
    (
      #|print(string.char(65))
      #|
    ),
    (
      #|A
      #|
    ),
    None,
  ),
  (
    "strbasic/case_27",
    (
      #|print(string.char(65,66,67))
      #|
    ),
    (
      #|ABC
      #|
    ),
    None,
  ),
  (
    "strbasic/case_28",
    (
      #|print(string.char())
      #|
    ),
    (
      #|
      #|
    ),
    None,
  ),
  (
    "strbasic/case_31",
    (
      #|print(string.reverse("abc"))
      #|
    ),
    (
      #|cba
      #|
    ),
    None,
  ),
  (
    "strbasic/case_32",
    (
      #|print(string.reverse(""))
      #|
    ),
    (
      #|
      #|
    ),
    None,
  ),
  (
    "strbasic/case_33",
    (
      #|print(string.reverse("abcd"))
      #|
    ),
    (
      #|dcba
      #|
    ),
    None,
  ),
  (
    "strbasic/case_36",
    (
      #|local ok, err = pcall(string.char, 256); print(ok, err)
      #|
    ),
    (
      #|false	bad argument #1 to 'string.char' (value out of range)
      #|
    ),
    None,
  ),
  (
    "strbasic/case_37",
    (
      #|local ok, err = pcall(string.rep, "x", 1e10); print(ok, err)
      #|
    ),
    (
      #|false	resulting string too large
      #|
    ),
    None,
  ),
  (
    "strfind/case_01",
    (
      #|print(string.find("alpha beta","beta"))
      #|
    ),
    (
      #|7	10
      #|
    ),
    None,
  ),
  (
    "strfind/case_02",
    (
      #|print(string.find("alpha.beta","%.",1))
      #|
    ),
    (
      #|6	6
      #|
    ),
    None,
  ),
  (
    "strfind/case_03",
    (
      #|print(string.find("alpha.beta",".",1,true))
      #|
    ),
    (
      #|6	6
      #|
    ),
    None,
  ),
  (
    "strfind/case_04",
    (
      #|print(string.find("abc123","%d+"))
      #|
    ),
    (
      #|4	6
      #|
    ),
    None,
  ),
  (
    "strfind/case_05",
    (
      #|print(string.find("abc123","%d+",-3))
      #|
    ),
    (
      #|4	6
      #|
    ),
    None,
  ),
  (
    "strfind/case_06",
    (
      #|print(string.find("abc","z",1,true))
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "strfind/case_07",
    (
      #|print(string.find("abc","",4,true))
      #|
    ),
    (
      #|4	3
      #|
    ),
    None,
  ),
  (
    "strfind/case_08",
    (
      #|print(string.find("abc","",5,true))
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "strfind/case_09",
    (
      #|print(string.find("abc","^a"))
      #|
    ),
    (
      #|1	1
      #|
    ),
    None,
  ),
  (
    "strfind/case_10",
    (
      #|print(string.find("abc","^a",2))
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "strfind/case_11",
    (
      #|print(string.match("route42","(%a+)(%d+)"))
      #|
    ),
    (
      #|route	42
      #|
    ),
    None,
  ),
  (
    "strfind/case_12",
    (
      #|print(string.match("a:b:c","([^:]+):([^:]+)"))
      #|
    ),
    (
      #|a	b
      #|
    ),
    None,
  ),
  (
    "strfind/case_13",
    (
      #|print(string.match("abc","()b()"))
      #|
    ),
    (
      #|2	3
      #|
    ),
    None,
  ),
  (
    "strfind/case_14",
    (
      #|print(string.match("abc","b"))
      #|
    ),
    (
      #|b
      #|
    ),
    None,
  ),
  (
    "strfind/case_15",
    (
      #|print(string.match("abc","z"))
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "strfind/case_16",
    (
      #|print(string.match("abc","%a+",-2))
      #|
    ),
    (
      #|bc
      #|
    ),
    None,
  ),
  (
    "strfind/case_17",
    (
      #|print(string.match("abc","%a+",5))
      #|
    ),
    (
      #|nil
      #|
    ),
    None,
  ),
  (
    "strfind/case_18",
    (
      #|print(string.find("key=27","(%a+)=(%d+)"))
      #|
    ),
    (
      #|1	6	key	27
      #|
    ),
    None,
  ),
  (
    "strfind/case_19",
    (
      #|print(string.find("red green","(%a+)%s+(%a+)"))
      #|
    ),
    (
      #|1	9	red	green
      #|
    ),
    None,
  ),
  (
    "strfind/case_20",
    (
      #|print(string.find("abc","[b-d]"))
      #|
    ),
    (
      #|2	2
      #|
    ),
    None,
  ),
  (
    "strfind/case_21",
    (
      #|print(string.find("abc","[^a]"))
      #|
    ),
    (
      #|2	2
      #|
    ),
    None,
  ),
  (
    "strfind/case_22",
    (
      #|print(string.find("a+b","%+"))
      #|
    ),
    (
      #|2	2
      #|
    ),
    None,
  ),
  (
    "strfind/case_23",
    (
      #|print(string.find("a+b","+b",1,true))
      #|
    ),
    (
      #|2	3
      #|
    ),
    None,
  ),
  (
    "strfind/case_24",
    (
      #|local ok, err = pcall(string.match,"abc","%1"); print(ok,err)
      #|
    ),
    (
      #|false	invalid capture index %1
      #|
    ),
    None,
  ),
  (
    "strfind/case_25",
    (
      #|local ok, err = pcall(string.match,"abc","["); print(ok,err)
      #|
    ),
    (
      #|false	malformed pattern (missing ']')
      #|
    ),
    None,
  ),
  (
    "table/case_01",
    (
      #|local t={1,3}; table.insert(t,2); print(table.concat(t,","))
      #|
    ),
    (
      #|1,3,2
      #|
    ),
    None,
  ),
  (
    "table/case_02",
    (
      #|local t={"a","c"}; table.insert(t,2,"b"); print(table.concat(t,""))
      #|
    ),
    (
      #|abc
      #|
    ),
    None,
  ),
  (
    "table/case_03",
    (
      #|local ok,e=pcall(table.insert,{},3,"x"); print(ok,e)
      #|
    ),
    (
      #|false	bad argument #2 to 'table.insert' (position out of bounds)
      #|
    ),
    None,
  ),
  (
    "table/case_04",
    (
      #|local t={"a","b","c"}; print(table.remove(t),table.concat(t,","))
      #|
    ),
    (
      #|c	a,b
      #|
    ),
    None,
  ),
  (
    "table/case_05",
    (
      #|local t={"a","b","c"}; print(table.remove(t,2),table.concat(t,","))
      #|
    ),
    (
      #|b	a,c
      #|
    ),
    None,
  ),
  (
    "table/case_06",
    (
      #|local ok,e=pcall(table.remove,{},4); print(ok,e)
      #|
    ),
    (
      #|false	bad argument #2 to 'table.remove' (position out of bounds)
      #|
    ),
    None,
  ),
  (
    "table/case_07",
    (
      #|print(table.concat({"a","b","c"}))
      #|
    ),
    (
      #|abc
      #|
    ),
    None,
  ),
  (
    "table/case_08",
    (
      #|print(table.concat({1,2.0,3.5},","))
      #|
    ),
    (
      #|1,2.0,3.5
      #|
    ),
    None,
  ),
  (
    "table/case_09",
    (
      #|print(table.concat({"a","b","c"},":",2,3))
      #|
    ),
    (
      #|b:c
      #|
    ),
    None,
  ),
  (
    "table/case_10",
    (
      #|print(table.concat({"a","b","c"},":",2,1))
      #|
    ),
    (
      #|
      #|
    ),
    None,
  ),
  (
    "table/case_11",
    (
      #|local ok,e=pcall(table.concat,{"a",{}, "c"},","); print(ok,e)
      #|
    ),
    (
      #|false	invalid value (table) at index 2 in table for 'concat'
      #|
    ),
    None,
  ),
  (
    "table/case_12",
    (
      #|local t=table.pack("a",nil,"c"); print(t.n,table.unpack(t,1,t.n))
      #|
    ),
    (
      #|3	a	nil	c
      #|
    ),
    None,
  ),
  (
    "table/case_13",
    (
      #|print(table.unpack({4,5,6},2,3))
      #|
    ),
    (
      #|5	6
      #|
    ),
    None,
  ),
  (
    "table/case_14",
    (
      #|local t={1,2,3,4}; table.move(t,1,3,2); print(table.concat(t,","))
      #|
    ),
    (
      #|1,1,2,3
      #|
    ),
    None,
  ),
  (
    "table/case_15",
    (
      #|local t={1,2,3,4}; table.move(t,2,4,1); print(table.concat(t,","))
      #|
    ),
    (
      #|2,3,4,4
      #|
    ),
    None,
  ),
  (
    "table/case_16",
    (
      #|local t={5,1,4,2,3}; table.sort(t); print(table.concat(t,","))
      #|
    ),
    (
      #|1,2,3,4,5
      #|
    ),
    None,
  ),
  (
    "table/case_17",
    (
      #|local t={5,1,4,2,3}; table.sort(t,function(a,b) return a>b end); print(table.concat(t,","))
      #|
    ),
    (
      #|5,4,3,2,1
      #|
    ),
    None,
  ),
  (
    "table/case_18",
    (
      #|local t={"z","a","m"}; table.sort(t); print(table.concat(t,","))
      #|
    ),
    (
      #|a,m,z
      #|
    ),
    None,
  ),
  (
    "table/case_19",
    (
      #|local function item(rank,name) return setmetatable({rank=rank,name=name},{__lt=function(a,b) return a.rank<b.rank end}) end; local t={item(2,"b"),item(1,"a")}; table.sort(t); print(t[1].name,t[2].name)
      #|
    ),
    (
      #|a	b
      #|
    ),
    None,
  ),
  (
    "table/case_20",
    (
      #|local ok,e=pcall(table.sort,{1,"x"}); print(ok,e)
      #|
    ),
    (
      #|false	attempt to compare string with number
      #|
    ),
    None,
  ),
  (
    "table/case_21",
    (
      #|local ok,e=pcall(table.sort,{1,2,3},function() return true end); print(ok,e)
      #|
    ),
    (
      #|true	nil
      #|
    ),
    None,
  ),
  (
    "table/case_22",
    (
      #|for n = 0, 20 do
      #|  local t = {}
      #|  for i = 1, n do t[i] = n - i + 1 end
      #|  table.sort(t)
      #|  print(n, table.concat(t, ","))
      #|end
      #|
    ),
    (
      #|0	
      #|1	1
      #|2	1,2
      #|3	1,2,3
      #|4	1,2,3,4
      #|5	1,2,3,4,5
      #|6	1,2,3,4,5,6
      #|7	1,2,3,4,5,6,7
      #|8	1,2,3,4,5,6,7,8
      #|9	1,2,3,4,5,6,7,8,9
      #|10	1,2,3,4,5,6,7,8,9,10
      #|11	1,2,3,4,5,6,7,8,9,10,11
      #|12	1,2,3,4,5,6,7,8,9,10,11,12
      #|13	1,2,3,4,5,6,7,8,9,10,11,12,13
      #|14	1,2,3,4,5,6,7,8,9,10,11,12,13,14
      #|15	1,2,3,4,5,6,7,8,9,10,11,12,13,14,15
      #|16	1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16
      #|17	1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17
      #|18	1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18
      #|19	1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19
      #|20	1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20
      #|
    ),
    None,
  ),
  (
    "table/case_24",
    (
      #|local t={1,1,1,1,1,1,1}; table.sort(t,function(a,b) return a<b end); print(table.concat(t,","))
      #|
    ),
    (
      #|1,1,1,1,1,1,1
      #|
    ),
    None,
  ),
  (
    "table/case_25",
    (
      #|local backing = { "a", "b" }
      #|local proxy = setmetatable({}, {
      #|  __index = backing,
      #|  __newindex = backing,
      #|  __len = function() return #backing end
      #|})
      #|table.insert(proxy, 2, "x")
      #|print(table.concat(proxy, ",", 1, 3), table.unpack(proxy, 1, 3))
      #|
    ),
    (
      #|a,x,b	a	x	b
      #|
    ),
    None,
  ),
  (
    "table/sort",
    (
      #|for n = 0, 20 do
      #|  local values = {}
      #|  for i = 1, n do values[i] = (i * 7 + 3) % 11 end
      #|  table.sort(values)
      #|  print(n, table.concat(values, ','))
      #|  table.sort(values, function(a, b) return a > b end)
      #|  print(n, table.concat(values, ','))
      #|  for shift = 0, n do
      #|    local permutation = {}
      #|    for i = 1, n do permutation[i] = (i + shift) % n + 1 end
      #|    table.sort(permutation)
      #|    for i = 1, n do assert(permutation[i] == i) end
      #|    table.sort(permutation, function(a, b) return a > b end)
      #|    for i = 1, n do assert(permutation[i] == n - i + 1) end
      #|  end
      #|end
      #|local values = {}
      #|for i = 1, 12 do values[i] = {key = i % 3, id = i} end
      #|table.sort(values, function(a, b) return a.key < b.key end)
      #|local ids = {}
      #|for i = 1, #values do ids[i] = values[i].id end
      #|print(table.concat(ids, ','))
      #|local ok, message = pcall(table.sort, {1,2,3,4,5,6,7}, function() return true end)
      #|print(ok, message)
      #|local storage = {5, 1, 4, 2, 3}
      #|local proxy = setmetatable({}, {
      #|  __len = function() return #storage end,
      #|  __index = storage,
      #|  __newindex = storage
      #|})
      #|table.sort(proxy)
      #|print(table.concat(storage, ','))
      #|
    ),
    (
      #|0	
      #|0	
      #|1	10
      #|1	10
      #|2	6,10
      #|2	10,6
      #|3	2,6,10
      #|3	10,6,2
      #|4	2,6,9,10
      #|4	10,9,6,2
      #|5	2,5,6,9,10
      #|5	10,9,6,5,2
      #|6	1,2,5,6,9,10
      #|6	10,9,6,5,2,1
      #|7	1,2,5,6,8,9,10
      #|7	10,9,8,6,5,2,1
      #|8	1,2,4,5,6,8,9,10
      #|8	10,9,8,6,5,4,2,1
      #|9	0,1,2,4,5,6,8,9,10
      #|9	10,9,8,6,5,4,2,1,0
      #|10	0,1,2,4,5,6,7,8,9,10
      #|10	10,9,8,7,6,5,4,2,1,0
      #|11	0,1,2,3,4,5,6,7,8,9,10
      #|11	10,9,8,7,6,5,4,3,2,1,0
      #|12	0,1,2,3,4,5,6,7,8,9,10,10
      #|12	10,10,9,8,7,6,5,4,3,2,1,0
      #|13	0,1,2,3,4,5,6,6,7,8,9,10,10
      #|13	10,10,9,8,7,6,6,5,4,3,2,1,0
      #|14	0,1,2,2,3,4,5,6,6,7,8,9,10,10
      #|14	10,10,9,8,7,6,6,5,4,3,2,2,1,0
      #|15	0,1,2,2,3,4,5,6,6,7,8,9,9,10,10
      #|15	10,10,9,9,8,7,6,6,5,4,3,2,2,1,0
      #|16	0,1,2,2,3,4,5,5,6,6,7,8,9,9,10,10
      #|16	10,10,9,9,8,7,6,6,5,5,4,3,2,2,1,0
      #|17	0,1,1,2,2,3,4,5,5,6,6,7,8,9,9,10,10
      #|17	10,10,9,9,8,7,6,6,5,5,4,3,2,2,1,1,0
      #|18	0,1,1,2,2,3,4,5,5,6,6,7,8,8,9,9,10,10
      #|18	10,10,9,9,8,8,7,6,6,5,5,4,3,2,2,1,1,0
      #|19	0,1,1,2,2,3,4,4,5,5,6,6,7,8,8,9,9,10,10
      #|19	10,10,9,9,8,8,7,6,6,5,5,4,4,3,2,2,1,1,0
      #|20	0,0,1,1,2,2,3,4,4,5,5,6,6,7,8,8,9,9,10,10
      #|20	10,10,9,9,8,8,7,6,6,5,5,4,4,3,2,2,1,1,0,0
      #|12,9,3,6,1,4,7,10,2,8,11,5
      #|false	invalid order function for sorting
      #|1,2,3,4,5
      #|
    ),
    None,
  ),
]

///|
let corpus_files : Array[(String, String)] = [
  (
    "idioms/mods/lib/measure.lua",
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
  ),
  (
    "idioms/mods/lib/pprint.lua",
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
  ),
  (
    "idioms/mods/lib/sequence.lua",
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
      #|
    ),
  ),
  (
    "idioms/mods/lib/set.lua",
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
      #|
    ),
  ),
  (
    "idioms/mods/lib/tags.lua",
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
  ),
  (
    "idioms/mods/lib/utils.lua",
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
      #|
    ),
  ),
  (
    "loadfile/mods/env.lua",
    (
      #|return x + 2
      #|
    ),
  ),
  (
    "loadfile/mods/value.lua",
    (
      #|return "value", 23
      #|
    ),
  ),
  (
    "require/mods/alpha.lua",
    (
      #|alpha_count = (alpha_count or 0) + 1
      #|return { value = alpha_count }
      #|
    ),
  ),
  (
    "require/mods/cycle.lua",
    (
      #|local value = { name = "cycle" }
      #|package.loaded.cycle = value
      #|value.self = require("cycle")
      #|return value
      #|
    ),
  ),
  (
    "require/mods/falsemod.lua",
    (
      #|falsemod_count = (falsemod_count or 0) + 1
      #|return false
      #|
    ),
  ),
  (
    "require/mods/initmod/init.lua",
    (
      #|return { value = "init" }
      #|
    ),
  ),
  (
    "require/mods/lib/set.lua",
    (
      #|return { name = "set" }
      #|
    ),
  ),
  (
    "require/mods/nested.lua",
    (
      #|return { value = require("alpha").value + 10 }
      #|
    ),
  ),
  (
    "require/mods/nilmod.lua",
    (
      #|nilmod_count = (nilmod_count or 0) + 1
      #|
    ),
  ),
]
