--!strict
local Platforms = require("../lib/platforms")
local check = require("./check")

check.eq(Platforms.runs("qiaoqinyu/tern-bell", "", "macos"), true, "the system it names")
check.eq(Platforms.runs("Qiaoqinyu/Tern-Bell", "", "windows"), false, "another system, the repository in any case")
check.eq(Platforms.runs("duzui300/tern-plugins", "plugins/netease", "linux"), false, "a folder of a repository")
check.eq(Platforms.runs("duzui300/tern-plugins", "", "linux"), true, "not the repository's other plugins")
check.eq(Platforms.runs("qiaoqinyu/tern-bell", "", Platforms.ANY), true, "no system asked for")
check.eq(Platforms.runs("nobody/says-nothing", "", "windows"), true, "one that names no system")
check.eq(Platforms.runs(nil, "", "windows"), true, "one without a repository")
check.eq(Platforms.words({ runs = { "macos" }, says = "" }), "macOS only", "one system")
check.eq(Platforms.words({ runs = { "macos", "linux" }, says = "" }), "macOS and Linux", "two systems")

for source, statement in Platforms.statements do
	check.truthy(#statement.runs > 0 and #statement.runs < 3, `{source}: names one or two systems`)
	check.truthy(statement.says ~= "", `{source}: has its sentence`)
end
