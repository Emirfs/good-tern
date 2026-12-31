--!strict
-- Draws the store from a model. Keeps no state and starts nothing.
local Browse = require("./browse")
local Catalog = require("./catalog")
local Categories = require("./categories")
local Line = require("./line")

local ui = tern.ui

type Plugin = Catalog.Plugin

local View = {}

--- What the pane has room for: all three columns, two of them, or one.
export type Size = "wide" | "medium" | "narrow"

export type Model = {
	size: Size,
	columns: number,
	--- nil until the first list arrives.
	plugins: { Plugin }?,
	counts: { [string]: number },
	--- What the category, the search and the order leave, and how many that is in all.
	shelves: { Browse.Shelf },
	total: number,
	more: number,
	category: string,
	sort: Browse.Sort,
	query: Line.Line,
	loading: boolean,
	error: string?,
	selected: Plugin?,
	similar: { Plugin },
	--- The details stand in the list's place, in a pane without room for both.
	open: boolean,
	--- Blob ids of the screenshots that arrived, by plugin id; false for one that will not.
	shots: { [string]: string | false },
	now: number,
}

View.SEARCH = "main.head.search"

local function clip(text: string, token: string?): Node
	return ui.node("text", { spans = { ui.span(text, token) }, lines = 1, title = text })
end

-- A description with its code marked; plain on a card, where a chip would stand out more than the name.
local function description(plugin: Plugin, token: string?, code: string?): { Span }
	local spans = {}
	for _, run in Browse.runs(plugin.description) do
		table.insert(spans, ui.span(run.text, if run.code then code else token))
	end
	return spans
end

local function category_title(id: string): string
	local category = Categories.get(id)
	return if category then category.title else "All plugins"
end

-- The head: the search field, the order and a refresh; the categories too where they have no column.
local function head(m: Model): Node
	local row: { Node } = {
		ui.node("text", { key = "name", spans = { ui.span("Good Tern", "title") }, wrap = "none" }),
		ui.node("input", {
			key = "search",
			text = m.query.text,
			cursor = Line.caret(m.query),
			placeholder = "What do you want to do?",
			icon = "search",
			keys = { "/" },
			clear = true,
			grow = 1,
			basis = "24ch",
			max = { w = "72ch" },
		}),
	}
	if m.size == "narrow" then
		local options = {}
		for _, id in Categories.ids() do
			table.insert(options, { value = id, label = category_title(id), detail = tostring(m.counts[id] or 0) })
		end
		table.insert(row, ui.node("select", { key = "category", variant = "quiet", value = m.category, options = options, aria = "Category" }))
	end
	table.insert(row, ui.node("select", {
		key = "sort",
		variant = "quiet",
		value = m.sort,
		aria = "Order",
		options = {
			{ value = "stars", label = "Most stars" },
			{ value = "updated", label = "Last updated" },
			{ value = "name", label = "Name" },
		},
	}))
	table.insert(row, ui.button("", { key = "refresh", icon = "refresh", variant = "quiet", busy = m.loading, title = "Refresh (r)", actions = { click = "refresh" } }))
	return ui.node("row", { key = "head", role = "gt.head", gap = "md", wrap = m.size == "narrow" }, row)
end

local function category_row(m: Model, id: string, title: string, icon: string): Node
	return ui.node("row", {
		key = id,
		role = if id == m.category then "gt.category.on" else "gt.category",
		gap = "sm",
		actions = { click = `category={id}` },
	}, {
		ui.node("icon", { name = icon, tone = "muted" }),
		ui.node("text", { spans = { ui.span(title) }, wrap = "none", grow = 1 }),
		ui.node("text", { spans = { ui.span(tostring(m.counts[id] or 0), "muted mono") }, wrap = "none" }),
	})
end

local function categories(m: Model): Node
	local rows = { category_row(m, Categories.ALL, category_title(Categories.ALL), "grid") }
	for _, group in Categories.groups do
		table.insert(rows, ui.node("text", { key = `group-{group.title}`, role = "gt.group", spans = { ui.span(group.title, "muted") } }))
		for _, category in group.categories do
			table.insert(rows, category_row(m, category.id, category.title, category.icon))
		end
	end
	return ui.node("scroll", { key = "categories", role = "gt.categories" }, rows)
end

-- A screenshot, or the category's icon on a plain tile. `click` nil leaves the click to Tern, which zooms.
local function picture(m: Model, plugin: Plugin, role: string, click: string?): Node
	local blob = m.shots[plugin.id]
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

local function card(m: Model, plugin: Plugin): Node
	local pick = `pick={plugin.id}`
	return ui.node("col", {
		key = plugin.id,
		role = if m.selected == plugin then "gt.card.on" else "gt.card",
		gap = "xs",
		aria = plugin.name,
		actions = { click = pick, dblclick = `open={plugin.id}` },
	}, {
		picture(m, plugin, "gt.thumb", pick),
		ui.node("row", { gap = "sm", justify = "between" }, {
			clip(plugin.name, "strong"),
			ui.node("text", { spans = { ui.span(`★ {plugin.stars}`, "muted mono") }, wrap = "none", shrink = 0 }),
		}),
		ui.node("text", { spans = description(plugin, "muted", "muted"), lines = 2, role = "gt.about" }),
	})
end

local function list(m: Model): Node
	local children: { Node } = {}
	if m.total == 0 then
		table.insert(children, ui.node("empty", {
			key = "none",
			icon = "search",
			title = "No plugin matches",
			text = if m.category == Categories.ALL then "Try fewer or other words." else `Nothing in {category_title(m.category)}.`,
		}, {
			ui.button("Show all plugins", { keys = { "escape" }, actions = { click = "reset" } }),
		}))
	end
	for i, shelf in m.shelves do
		local cards = {}
		for _, plugin in shelf.plugins do
			table.insert(cards, card(m, plugin))
		end
		table.insert(children, ui.node("text", { key = `title-{i}`, role = "gt.shelf", spans = { ui.span(shelf.title, "strong") } }))
		table.insert(children, ui.node("col", { key = `shelf-{i}`, role = `gt.grid.{m.columns}` }, cards))
	end
	if m.more > 0 then
		table.insert(children, ui.node("row", { key = "more", role = "gt.more" }, {
			ui.button(`Show more ({m.more} left)`, { actions = { click = "more" } }),
		}))
	end
	return ui.node("scroll", { key = "list", role = "gt.list", grow = 1 }, children)
end

local function facts(m: Model, plugin: Plugin): Node
	local rows: { { Spans } } = {
		{ "Does", ui.span(Categories.of(plugin.section).title) },
		{ "Stars", ui.span(tostring(plugin.stars), "mono") },
	}
	if plugin.pushed ~= "" then
		table.insert(rows, { "Updated", ui.span(Browse.age(plugin.pushed, m.now)) } :: { Spans })
	end
	table.insert(rows, { "Source", ui.span(Catalog.source(plugin), "mono") } :: { Spans })
	-- A new node for each plugin: one that is only given new rows keeps the old rows' widths.
	local node = ui.kv(rows)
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

local function details(m: Model, plugin: Plugin): Node
	local children: { Node } = {}
	if m.open and m.size ~= "wide" then
		table.insert(children, ui.node("row", { key = "back" }, {
			ui.button("Plugins", { icon = "arrow-left", variant = "quiet", keys = { "escape" }, actions = { click = "back" } }),
		}))
	end
	table.insert(children, ui.node("col", { key = "title", gap = "xs" }, {
		ui.node("text", { spans = { ui.span(plugin.name) }, role = "gt.name" }),
		ui.node("text", { spans = { ui.span(plugin.repo or "", "muted") } }),
	}))
	local problem = plugin.status and STATUS[plugin.status]
	if problem then
		table.insert(children, ui.node("text", { key = "status", spans = { ui.span(problem, "warning") } }))
	end
	table.insert(children, ui.node("text", { key = "about", spans = description(plugin, nil, "code") }))
	table.insert(children, ui.node("row", { key = "actions", gap = "sm", wrap = true }, {
		ui.button("Copy install command", { icon = "copy", variant = "primary", keys = { "c" }, actions = { click = "copy" } }),
		ui.button("GitHub", { icon = "globe", keys = { "o" }, actions = { click = "github" } }),
	}))
	table.insert(children, picture(m, plugin, "gt.shot"))
	table.insert(children, facts(m, plugin))
	if #m.similar > 0 then
		local rows = { ui.node("text", { key = "head", spans = { ui.span("Similar", "strong") } }) }
		for _, other in m.similar do
			table.insert(rows, ui.node("row", { key = other.id, role = "gt.similar", gap = "sm", justify = "between", actions = { click = `open={other.id}` } }, {
				ui.node("text", { spans = { ui.span(other.name) }, lines = 1, grow = 1 }),
				ui.node("text", { spans = { ui.span(`★ {other.stars}`, "muted mono") }, wrap = "none", shrink = 0 }),
			}))
		end
		table.insert(children, ui.node("col", { key = "similar", role = "gt.similars", gap = "none" }, rows))
	end
	return ui.node("scroll", { key = "details", role = if m.size == "wide" then "gt.details" else "gt.details.alone", gap = "lg" }, children)
end

local function body(m: Model): Node
	if not m.plugins then
		if m.error then
			return ui.node("empty", { key = "failed", tone = "error", title = "The list did not arrive", text = m.error, grow = 1 }, {
				ui.button("Try again", { variant = "primary", keys = { "r" }, actions = { click = "refresh" } }),
			})
		end
		return ui.node("skeleton", { key = "waiting", variant = "card", grow = 1 })
	end
	local columns: { Node } = {}
	if m.size ~= "narrow" then
		table.insert(columns, categories(m))
	end
	local alone = m.open and m.size ~= "wide" and m.selected ~= nil
	if not alone then
		table.insert(columns, list(m))
	end
	if m.selected and (alone or m.size == "wide") then
		table.insert(columns, details(m, m.selected))
	end
	return ui.node("row", { key = "body", role = "gt.body", align = "stretch", gap = "lg" }, columns)
end

local function legend(m: Model): Node
	local spans: { any } = {}
	for _, pair in {
		{ "arrows", "move" }, { "enter", "details" }, { "/", "search" }, { "[ ]", "category" }, { "o", "GitHub" }, { "r", "refresh" },
	} do
		table.insert(spans, ui.span(pair[1], "key"))
		table.insert(spans, ui.span(` {pair[2]}   `, "muted"))
	end
	if m.plugins and m.error then
		table.insert(spans, ui.span("Offline: this is the last list that arrived.", "warning"))
	end
	return ui.node("text", { key = "legend", spans = spans, lines = 1 })
end

function View.draw(m: Model): BlockView
	return { main = ui.col({ head(m), body(m) }), dock = ui.col({ legend(m) }) }
end

return View
