--!strict
-- Pieces the cards and a plugin's page share. They draw; they keep nothing.
local Browse = require("./browse")
local Catalog = require("./catalog")
local Categories = require("./categories")

local ui = tern.ui

type Plugin = Catalog.Plugin

local Parts = {}

--- One line of text; the whole of it is the tooltip.
function Parts.line(text: string, token: string?): Node
	return ui.node("text", { spans = { ui.span(text, token) }, lines = 1, grow = 1, title = text })
end

function Parts.stars(plugin: Plugin): Node
	return ui.node("text", { spans = { ui.span(`★ {plugin.stars}`, "muted mono") }, wrap = "none", shrink = 0 })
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
function Parts.facts(plugin: Plugin, now: number, more: { { Spans } }): Node
	local rows: { { Spans } } = {
		{ "Does", ui.span(Categories.of(plugin.section).title) },
		{ "Stars", ui.span(tostring(plugin.stars), "mono") },
	}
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
			ui.node("text", { spans = { ui.span(plugin.repo or "", "muted") } }),
		}),
	}
	local problem = plugin.status and STATUS[plugin.status]
	if problem then
		table.insert(out, ui.node("text", { key = "status", spans = { ui.span(problem, "warning") } }))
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
