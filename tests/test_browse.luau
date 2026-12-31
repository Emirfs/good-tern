--!strict
local Browse = require("../lib/browse")
local Categories = require("../lib/categories")
local check = require("./check")

local function plugin(name: string, section: string, stars: number, pushed: string, description: string?): any
	return {
		id = name, name = name, url = "", section = section, repo = "o/" .. name, path = "",
		stars = stars, pushed = pushed, description = description or "",
	}
end

local function names(list: { any }): string
	local out = {}
	for _, p in list do
		table.insert(out, p.name)
	end
	return table.concat(out, " ")
end

-- Categories
check.eq(Categories.of("Worktrees").id, "run", "a section's category")
check.eq(Categories.of("Something new").id, "more", "a section no category names")
check.eq(Categories.ids()[1], Categories.ALL, "everything comes first")
check.eq(Categories.title("installed"), "Installed", "a category that is no part of the list")
check.eq(Categories.get("limits") and (Categories.get("limits") :: any).title, "Track limits", "a category by its id")

-- Filter
local list = {
	plugin("beta", "Git", 5, "2026-12-01", "Shows a graph."),
	plugin("alpha", "Usage and quotas", 5, "2026-12-03", "Shows limits."),
	plugin("graph", "Git", 1, "2026-12-02"),
	plugin("Zed", "Fun", 9, ""),
}
check.eq(names(Browse.filter(list, "all", "", "stars")), "Zed alpha beta graph", "by stars, then the newer push")
check.eq(names(Browse.filter(list, "all", "", "updated")), "alpha graph beta Zed", "by the last push, unknown last")
check.eq(names(Browse.filter(list, "all", "", "name")), "alpha beta graph Zed", "by name, capitals aside")
check.eq(names(Browse.filter(list, "git", "", "stars")), "beta graph", "one category")
check.eq(names(Browse.filter(list, "all", "GRAPH", "stars")), "graph beta", "a name comes before a description")
check.eq(names(Browse.filter(list, "all", "shows limits", "stars")), "alpha", "every word counts")
check.eq(names(Browse.filter(list, "all", "track", "stars")), "alpha", "a category's title is searched")
check.eq(names(Browse.filter(list, "all", "%", "stars")), "", "a query is no pattern")

-- Counts and similar
local counts = Browse.counts(list)
check.eq(counts.all, 4, "all plugins")
check.eq(counts.git, 2, "a category's plugins")
check.eq(counts.issues, nil, "a category without any")
check.eq(names(Browse.similar(list, list[1], 3)), "graph", "others of the same section")

-- The front page
local many = {}
for i = 1, 14 do
	table.insert(many, plugin(`p{i}`, "Fun", 100 - i, string.format("2026-11-%02d", i)))
end
local front = Browse.front(many, 6)
check.eq(#front, 3, "three shelves")
check.eq(names(front[1].plugins), "p1 p2 p3 p4 p5 p6", "the most starred")
check.eq(names(front[2].plugins), "p14 p13 p12 p11 p10 p9", "the last updated of the others")
check.eq(names(front[3].plugins), "p7 p8", "the rest")
check.eq(#Browse.front({ many[1] }, 6), 1, "no empty shelf")

-- Descriptions
local runs = Browse.runs("Runs `omp` here.")
check.eq(#runs, 3, "text, code, text")
check.eq(runs[2].text, "omp", "the code without its backticks")
check.eq(runs[2].code and not runs[1].code and not runs[3].code, true, "only it is code")
check.eq(#Browse.runs(""), 0, "no description")

-- Ages
local now = os.time({ year = 2026, month = 12, day = 31, hour = 12 })
check.eq(Browse.age("2026-12-31", now), "today", "today")
check.eq(Browse.age("2027-01-01", now), "today", "a day ahead, in another time zone")
check.eq(Browse.age("2026-12-28", now), "3d ago", "days")
check.eq(Browse.age("2026-12-10", now), "3w ago", "weeks")
check.eq(Browse.age("2026-07-01", now), "6mo ago", "months")
check.eq(Browse.age("2023-12-31", now), "3y ago", "years")
check.eq(Browse.age("", now), "", "an unknown day")
