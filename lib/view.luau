--!strict
-- Draws the store from a model. Keeps no state and starts nothing.
local Browse = require("./browse")
local Catalog = require("./catalog")
local Categories = require("./categories")
local Installed = require("./installed")
local Line = require("./line")
local Page = require("./page")
local Parts = require("./parts")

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
	--- What this machine has, by plugin id.
	installed: { [string]: Installed.Installed },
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
	--- A plugin's page in the cards' place.
	page: Page.Model?,
	--- Blob ids of the screenshots that arrived, by plugin id; false for one that will not.
	shots: { [string]: string | false },
	now: number,
}

View.SEARCH = "main.head.search"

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
			table.insert(options, { value = id, label = Categories.title(id), detail = tostring(m.counts[id] or 0) })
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
	-- At the row's far end; only its icon where the row is short.
	table.insert(row, ui.node("row", { key = "gap", grow = 1, hidden = m.size == "narrow" }, {}))
	table.insert(row, ui.button(if m.size == "narrow" then "" else "Add your plugin", {
		key = "add",
		icon = "plus",
		keys = if m.size == "narrow" then nil else { "a" },
		title = "Add your plugin to Awesome Tern, the list this store shows (a)",
		actions = { click = "add" },
	}))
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
	local rows = {
		category_row(m, Categories.ALL, Categories.title(Categories.ALL), "grid"),
		category_row(m, Categories.INSTALLED, Categories.title(Categories.INSTALLED), "download"),
	}
	for _, group in Categories.groups do
		table.insert(rows, ui.node("text", { key = `group-{group.title}`, role = "gt.group", spans = { ui.span(group.title, "muted") } }))
		for _, category in group.categories do
			table.insert(rows, category_row(m, category.id, category.title, category.icon))
		end
	end
	return ui.node("scroll", { key = "categories", role = "gt.categories" }, rows)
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
		Parts.picture(plugin, m.shots[plugin.id], "gt.thumb", pick),
		ui.node("row", { gap = "sm", justify = "between" }, {
			Parts.line(plugin.name, "strong"),
			if m.installed[plugin.id] then Parts.mark() else ui.node("row", { key = "mark", hidden = true }, {}),
			Parts.stars(plugin),
		}),
		ui.node("text", { spans = Parts.description(plugin, "muted", "muted"), lines = 2, role = "gt.about" }),
	})
end

local function list(m: Model): Node
	local children: { Node } = {}
	if m.total == 0 then
		table.insert(children, ui.node("empty", {
			key = "none",
			icon = "search",
			title = if m.category == Categories.INSTALLED and m.query.text == "" then "No plugin is installed" else "No plugin matches",
			text = if m.category == Categories.ALL then "Try fewer or other words." else `Nothing in {Categories.title(m.category)}.`,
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

-- The selected plugin beside the cards, where there is room; its page has the rest.
local function details(m: Model, plugin: Plugin): Node
	local children = Parts.about(plugin)
	table.insert(children, ui.node("row", { key = "actions", gap = "sm", wrap = true }, {
		ui.button("Read more", { variant = "primary", keys = { "enter" }, actions = { click = `open={plugin.id}` } }),
		ui.button("See it in your Tern", { icon = "image", keys = { "p" }, actions = { click = "try" } }),
	}))
	table.insert(children, Parts.picture(plugin, m.shots[plugin.id], "gt.shot"))
	table.insert(children, Parts.facts(plugin, m.now, m.installed[plugin.id], {}))
	table.insert(children, Parts.similar(m.similar))
	return ui.node("scroll", { key = "details", role = "gt.details" }, {
		-- The key names the plugin, so another one comes in anew.
		ui.node("col", { key = plugin.id, role = "gt.fresh", gap = "lg" }, children),
	})
end

local function body(m: Model): Node
	if not m.plugins then
		if m.error then
			return ui.node("empty", { key = "failed", tone = "error", title = "The list did not arrive", text = m.error, grow = 1 }, {
				ui.button("Try again", { variant = "primary", keys = { "r" }, actions = { click = "refresh" } }),
			})
		end
		return ui.node("skeleton", { key = "waiting", shape = "card", rows = 6 })
	end
	local columns: { Node } = {}
	if m.size ~= "narrow" then
		table.insert(columns, categories(m))
	end
	table.insert(columns, list(m))
	if m.selected and m.size == "wide" then
		table.insert(columns, details(m, m.selected))
	end
	return ui.node("row", { key = "body", role = "gt.body", align = "stretch", gap = "lg" }, columns)
end

local function legend(m: Model): Node
	local spans: { any } = {}
	local keys: { { string } } =
		if m.page
			then { { "tab", "README or preview" }, { "left", "" }, { "right", "other plugins" }, { "up", "" }, { "down", "scroll" }, { "escape", "back" } }
			else { { "arrows", "move" }, { "enter", "read more" }, { "/", "search" }, { "[ ]", "category" }, { "r", "refresh" }, { "escape", "close" } }
	for _, pair in keys do
		table.insert(spans, ui.span(pair[1], "key"))
		table.insert(spans, ui.span(if pair[2] == "" then " " else ` {pair[2]}   `, "muted"))
	end
	if m.plugins and m.error then
		table.insert(spans, ui.span("Offline: this is the last list that arrived.", "warning"))
	end
	return ui.node("text", { key = "legend", spans = spans, lines = 1 })
end

function View.draw(m: Model): BlockView
	if m.page then
		return { main = ui.col({ Page.draw(m.page) }), dock = ui.col({ legend(m) }) }
	end
	return { main = ui.col({ head(m), body(m) }), dock = ui.col({ legend(m) }) }
end

return View
