--!strict
-- What the store shows for a category, a search and an order. Does not use Tern's API.
local Catalog = require("./catalog")
local Categories = require("./categories")

type Plugin = Catalog.Plugin

local Browse = {}

export type Sort = "stars" | "updated" | "name"
export type Shelf = { title: string, plugins: { Plugin } }

local function words(query: string): { string }
	local out = {}
	for word in string.gmatch(string.lower(query), "%S+") do
		table.insert(out, word)
	end
	return out
end

local function before(sort: Sort): (Plugin, Plugin) -> boolean
	return function(a, b)
		if sort == "stars" and a.stars ~= b.stars then
			return a.stars > b.stars
		elseif sort ~= "name" and a.pushed ~= b.pushed then
			return a.pushed > b.pushed
		end
		local x, y = string.lower(a.name), string.lower(b.name)
		return if x ~= y then x < y else a.id < b.id
	end
end

-- Every word is somewhere in the plugin: 2 when all are in its name, 1 otherwise; nil when one is missing.
local function rank(plugin: Plugin, wanted: { string }): number?
	local name = string.lower(plugin.name)
	local category = Categories.of(plugin.section).title
	local text = string.lower(`{plugin.name} {plugin.repo} {plugin.section} {category} {plugin.description}`)
	local named = true
	for _, word in wanted do
		if not string.find(text, word, 1, true) then
			return nil
		end
		named = named and string.find(name, word, 1, true) ~= nil
	end
	return if named then 2 else 1
end

--- The plugins of a category that hold every word of the query, those with all of them in the name first.
function Browse.filter(plugins: { Plugin }, category: string, query: string, sort: Sort): { Plugin }
	local wanted = words(query)
	local ranks: { [Plugin]: number } = {}
	local out: { Plugin } = {}
	for _, plugin in plugins do
		if category == Categories.ALL or Categories.of(plugin.section).id == category then
			local r = rank(plugin, wanted)
			if r then
				ranks[plugin] = r
				table.insert(out, plugin)
			end
		end
	end
	local order = before(sort)
	table.sort(out, function(a, b)
		if ranks[a] ~= ranks[b] then
			return ranks[a] > ranks[b]
		end
		return order(a, b)
	end)
	return out
end

--- The front page: the `count` most starred, as many of the others by their last push, then the rest by stars.
--- No plugin is on two shelves.
function Browse.front(plugins: { Plugin }, count: number): { Shelf }
	local taken: { [Plugin]: boolean } = {}
	local function take(sort: Sort, most: number): { Plugin }
		local out = {}
		for _, plugin in Browse.filter(plugins, Categories.ALL, "", sort) do
			if #out >= most then
				break
			elseif not taken[plugin] then
				taken[plugin] = true
				table.insert(out, plugin)
			end
		end
		return out
	end
	local shelves: { Shelf } = {}
	for _, shelf in {
		{ title = "Popular", plugins = take("stars", count) },
		{ title = "Recently updated", plugins = take("updated", count) },
		{ title = "All the others", plugins = take("stars", math.huge) },
	} do
		if #shelf.plugins > 0 then
			table.insert(shelves, shelf)
		end
	end
	return shelves
end

--- How many plugins each category has, by its id.
function Browse.counts(plugins: { Plugin }): { [string]: number }
	local out: { [string]: number } = { [Categories.ALL] = #plugins }
	for _, plugin in plugins do
		local id = Categories.of(plugin.section).id
		out[id] = (out[id] or 0) + 1
	end
	return out
end

--- Up to `count` others that do the same thing: of the same section, the most starred first.
function Browse.similar(plugins: { Plugin }, plugin: Plugin, count: number): { Plugin }
	local out = {}
	for _, other in Browse.filter(plugins, Categories.ALL, "", "stars") do
		if #out >= count then
			break
		elseif other.section == plugin.section and other ~= plugin then
			table.insert(out, other)
		end
	end
	return out
end

--- A description's runs of text, and whether each stands between backticks.
function Browse.runs(text: string): { { text: string, code: boolean } }
	local out = {}
	for i, part in string.split(text, "`") do
		if part ~= "" then
			table.insert(out, { text = part, code = i % 2 == 0 })
		end
	end
	return out
end

local function days(year: number, month: number, day: number): number
	return os.time({ year = year, month = month, day = day, hour = 12 }) // 86400
end

--- "today", "3d ago", "2w ago", "5mo ago" or "2y ago" for a day written `YYYY-MM-DD`; "" when it is none.
function Browse.age(day: string, now: number): string
	local y, m, d = string.match(day, "^(%d+)%-(%d+)%-(%d+)$")
	if not y then
		return ""
	end
	local n = now // 86400 - days(tonumber(y) :: number, tonumber(m) :: number, tonumber(d) :: number)
	if n <= 0 then
		return "today"
	elseif n < 14 then
		return `{n}d ago`
	elseif n < 60 then
		return `{n // 7}w ago`
	elseif n < 730 then
		return `{n // 30}mo ago`
	end
	return `{n // 365}y ago`
end

return Browse
