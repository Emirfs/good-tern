--!strict
-- The modules' tests: `lune run tests/run` from the repository's root.
local check = require("./check")

require("./test_browse")
require("./test_catalog")

print(`{check.count} checks passed`)
