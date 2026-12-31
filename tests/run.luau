--!strict
-- The modules' tests: `lune run tests/run` from the repository's root.
local check = require("./check")

require("./test_browse")
require("./test_catalog")
require("./test_line")
require("./test_manifest")
require("./test_origin")
require("./test_platforms")
require("./test_readme")
require("./test_scene")

print(`{check.count} checks passed`)
