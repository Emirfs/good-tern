--!strict
local Origin = require("../lib/origin")
local check = require("./check")

check.eq(Origin.repo("https://github.com/o/r"), "o/r", "an https address")
check.eq(Origin.repo("https://github.com/o/r.git"), "o/r", "with .git")
check.eq(Origin.repo("https://me@github.com/o/r.js/"), "o/r.js", "with a user, a dot and a slash")
check.eq(Origin.repo("git@github.com:o/r.git"), "o/r", "an ssh address")
check.eq(Origin.repo("ssh://git@github.com/o/r"), "o/r", "an ssh URL")
check.eq(Origin.repo("https://example.com/o/r"), nil, "another site")
check.eq(Origin.repo("https://github.com/o"), nil, "no repository")

check.eq(Origin.key("Own/Repo", "A"), Origin.key("own/repo", "A"), "a repository in any case")
check.eq(Origin.key("o/r", "A") == Origin.key("o/r", "a"), false, "a folder in its own case")

check.eq(Origin.remote('[core]\n\turl = no\n[remote "up"]\n\turl = up\n[remote "origin"]\n\tfetch = +x\n\turl = https://github.com/o/r\n[branch "main"]'), "https://github.com/o/r", "the remote called origin")
check.eq(Origin.remote("[core]"), nil, "no remote")
