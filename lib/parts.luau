--!strict
-- Pieces the cards and a plugin's page share. They draw; they keep nothing.
local Browse = require("./browse")
local Catalog = require("./catalog")
local Categories = require("./categories")
local Installed = require("./installed")
local Platforms = require("./platforms")

local ui = tern.ui

type Plugin = Catalog.Plugin

local Parts = {}

-- The system this Tern runs on.
local HERE = tern.runtime.os

--- One line of text; the whole of it is the tooltip.
function Parts.line(text: string, token: string?): Node
	return ui.node("text", { spans = { ui.span(text, token) }, lines = 1, grow = 1, title = text })
end

--- A mark for a plugin this machine has.
function Parts.mark(): Node
	return ui.node("icon", { key = "mark", name = "check", tone = "success", title = "Installed" })
end

--- A word for a plugin that says it does not run on this system.
function Parts.elsewhere(plugin: Plugin): Node
	local statement = Platforms.of(plugin.repo, plugin.path)
	return ui.node("text", {
		key = "elsewhere",
		spans = { ui.span(`not on {Platforms.name(HERE)}`, "warning") },
		wrap = "none",
		shrink = 0,
		title = if statement then Platforms.words(statement) else nil,
		hidden = Platforms.runs(plugin.repo, plugin.path, HERE),
	})
end

--- Its stars; none for a plugin that is not in the list, whose stars are not known.
function Parts.stars(plugin: Plugin): Node
	return ui.node("text", { spans = { ui.span(`★ {plugin.stars}`, "muted mono") }, wrap = "none", shrink = 0, hidden = plugin.section == "" })
end

--- A description's spans, its code in the `code` token.
function Parts.description(plugin: Plugin, token: string?, code: string?): { Span }
	local spans = {}
	for _, run in Browse.runs(plugin.description) do
		table.insert(spans, ui.span(run.text, if run.code then code else token))
	end
	return spans
end

--- A screenshot, or the category's icon on a plain tile. Without `click` a click zooms the picture.
function Parts.picture(plugin: Plugin, blob: (string | false)?, role: string, click: string?): Node
	if blob then
		return ui.node("image", {
			key = "shot",
			role = role,
			blob = blob,
			alt = `{plugin.name}, screenshot`,
			actions = if click then { click = click } else nil,
		})
	end
	return ui.node("row", { key = "tile", role = role .. ".tile" }, {
		ui.node("icon", { name = Categories.of(plugin.section).icon, tone = "muted" }),
	})
end

--- What the list says of a plugin, as pairs.
function Parts.facts(plugin: Plugin, now: number, installed: Installed.Installed?, more: { { Spans } }): Node
	local rows: { { Spans } } = {}
	-- One that is on this machine only has no such facts.
	if plugin.section ~= "" then
		table.insert(rows, { "Does", ui.span(Categories.of(plugin.section).title) } :: { Spans })
		table.insert(rows, { "Stars", ui.span(tostring(plugin.stars), "mono") } :: { Spans })
	end
	if installed then
		table.insert(rows, { "Installed", ui.span(if installed.linked then `linked from {installed.dir}` else installed.version, "mono") } :: { Spans })
	end
	local statement = Platforms.of(plugin.repo, plugin.path)
	if statement then
		table.insert(rows, { "Runs on", ui.span(Platforms.words(statement)) } :: { Spans })
	elseif plugin.section ~= "" then
		table.insert(rows, { "Runs on", ui.span("no limit named", "muted") } :: { Spans })
	end
	if plugin.pushed ~= "" then
		table.insert(rows, { "Updated", ui.span(Browse.age(plugin.pushed, now)) } :: { Spans })
	end
	for _, row in more do
		table.insert(rows, row)
	end
	table.insert(rows, { "Source", ui.span(Catalog.source(plugin), "mono") } :: { Spans })
	local node = ui.kv(rows)
	-- A new node for each plugin: one that is only given new rows keeps the old rows' widths.
	local p: { [string]: any } = node.p or {}
	p.key = `facts-{plugin.id}`
	node.p = p
	return node
end

local STATUS = {
	archived = "Archived: its owner no longer works on it.",
	inactive = "No push in six months.",
	unavailable = "Its repository is gone.",
}

--- The name, the owner, what is wrong with it if anything, and what it does.
function Parts.about(plugin: Plugin): { Node }
	local out = {
		ui.node("col", { key = "title", gap = "xs" }, {
			ui.node("text", { spans = { ui.span(plugin.name) }, role = "gt.name" }),
			ui.node("text", { spans = { ui.span(plugin.repo or "On this computer only", "muted") } }),
		}),
	}
	local problem = plugin.status and STATUS[plugin.status]
	if problem then
		table.insert(out, ui.node("text", { key = "status", spans = { ui.span(problem, "warning") } }))
	end
	local statement = Platforms.of(plugin.repo, plugin.path)
	if statement and not Platforms.runs(plugin.repo, plugin.path, HERE) then
		table.insert(out, ui.node("text", { key = "system", spans = { ui.span(`Made for {Platforms.words(statement)}, not for {Platforms.name(HERE)}.`, "warning") } }))
	end
	table.insert(out, ui.node("text", { key = "about", spans = Parts.description(plugin, nil, "code") }))
	return out
end

--- Others that do the same thing; a click opens one's page.
function Parts.similar(plugins: { Plugin }): Node
	local rows = { ui.node("text", { key = "head", spans = { ui.span("Similar", "strong") } }) }
	for _, other in plugins do
		table.insert(rows, ui.node("row", { key = other.id, role = "gt.similar", gap = "sm", actions = { click = `open={other.id}` } }, {
			Parts.line(other.name),
			Parts.stars(other),
		}))
	end
	return ui.node("col", { key = "similar", gap = "none", hidden = #plugins == 0 }, rows)
end

return Parts
