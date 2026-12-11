local value = { name = "cycle" }
package.loaded.cycle = value
value.self = require("cycle")
return value
