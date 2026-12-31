--!strict
-- Host half: the store's block. One list is shared by every open store; each has its own category, search,
-- order, selection and page.
local Browse = require("./lib/browse")
local Catalog = require("./lib/catalog")
local Categories = require("./lib/categories")
local Changes = require("./lib/changes")
local Docs = require("./lib/docs")
local Installed = require("./lib/installed")
local Line = require("./lib/line")
local Origin = require("./lib/origin")
local Page = require("./lib/page")
local Platforms = require("./lib/platforms")
local Preview = require("./lib/preview")
local Scene = require("./lib/scene")
local Shots = require("./lib/shots")
local Source = require("./lib/source")
local View = require("./lib/view")

type Plugin = Catalog.Plugin

type State = {
	cx: BlockCx,
	category: string,
	sort: Browse.Sort,
	query: Line.Line,
	typing: boolean,
	-- The selected plugin's id. One the category or the search leaves out gives way to the first card.
	selected: string?,
	-- The selected plugin's page is open, on this tab.
	open: boolean,
	tab: Page.Tab,
	-- The question before a removal is open.
	asking: boolean,
	-- How this reader's Tern looks, from the window half.
	look: Scene.Look,
	-- Blob ids of the previews this pane has, by the preview itself.
	pictures: { [Preview.Preview]: string },
	limit: number,
	-- By plugin id: a blob's id, false for none to show; `asked` also has those on their way.
	shots: { [string]: string | false },
	asked: { [string]: boolean },
	-- Ops for after the next view, as they can name what it adds.
	ops: { { any } },
}

-- Cards shown at first, and added by "Show more".
local PAGE = 30
-- Widths in cells, the same as in style.css.
local CATEGORIES, DETAILS, CARD = 28, 50, 30
local WIDE, MEDIUM = 150, 84
-- Below this a plugin's page is one column.
local PAGE_COLUMNS = 110

local plugins: { Plugin }? = nil
-- What each system leaves of the list, with its counts; made when first asked for.
local cuts: { [string]: { plugins: { Plugin }, counts: { [string]: number } } } = {}
-- The system the store shows plugins for. Every store shares it, and it is kept.
local SYSTEM = "system"
local system: string = Platforms.ANY
if table.find(Platforms.choices, tern.kv.get(SYSTEM)) then
	system = tern.kv.get(SYSTEM)
end
-- What this machine has: by the id of the plugin in the list, and those the list does not have.
local installed: { [string]: Installed.Installed } = {}
local own: { Plugin } = {}
local installed_count = 0
local loading = false
local problem: string? = nil
local panes: { [number]: State } = {}

local function render_all()
	for _, state in panes do
		state.cx:render()
	end
end

-- Matches the plugins of this machine with the list's, by where they came from.
local function match()
	local by_source: { [string]: Plugin } = {}
	local list: { Plugin } = plugins or {}
	for _, plugin in list do
		if plugin.repo then
			by_source[Origin.key(plugin.repo, plugin.path)] = plugin
		end
	end
	installed, own, installed_count = {}, {}, 0
	for _, each in Installed.list() do
		local plugin = if each.repo then by_source[Origin.key(each.repo, each.path)] else nil
		if not plugin then
			local made: Plugin = {
				id = `own-{each.id}`,
				name = each.name,
				url = if each.repo then `https://github.com/{each.repo}` else "",
				description = each.description,
				section = "",
				repo = each.repo,
				path = each.path,
				stars = 0,
				pushed = "",
				folder = each.dir,
			}
			table.insert(own, made)
			plugin = made
		end
		installed[(plugin :: Plugin).id] = each
		installed_count += 1
	end
	cuts = {}
end

-- The list without the plugins that say they do not run on the chosen system, and its counts.
local function offered(): ({ Plugin }, { [string]: number })
	local kept = cuts[system]
	if not kept then
		local list: { Plugin } = {}
		for _, plugin in plugins or {} :: { Plugin } do
			if Platforms.runs(plugin.repo, plugin.path, system) then
				table.insert(list, plugin)
			end
		end
		local counts = Browse.counts(list)
		-- What is installed shows whatever the system.
		counts[Categories.INSTALLED] = installed_count
		kept = { plugins = list, counts = counts }
		cuts[system] = kept
	end
	return kept.plugins, kept.counts
end

local function take(list: { Plugin })
	plugins = list
	match()
end

local function refresh()
	if loading then
		return
	end
	loading = true
	Source.fetch(function(list: { Plugin }?, why: string?)
		loading, problem = false, why
		if list then
			take(list)
			Shots.prune(list)
		end
		render_all()
	end)
end

local function size(state: State): (View.Size, number)
	local cols = state.cx.cols
	-- What the cards have, without the pane's margins and the other columns.
	local room = cols - 4
	if cols >= WIDE then
		return "wide", math.clamp((room - CATEGORIES - DETAILS) // CARD, 1, 6)
	elseif cols >= MEDIUM then
		return "medium", math.clamp((room - CATEGORIES) // CARD, 1, 6)
	end
	return "narrow", math.clamp(room // CARD, 1, 6)
end

-- Every shelf the state asks for, before the limit.
local function shelves(state: State): { Browse.Shelf }
	local all = offered()
	if state.category == Categories.INSTALLED then
		local here = table.clone(own)
		for _, plugin in plugins or {} :: { Plugin } do
			if installed[plugin.id] then
				table.insert(here, plugin)
			end
		end
		all = here
	end
	if state.category == Categories.ALL and state.query.text == "" and state.sort == "stars" then
		-- Two full rows on each of the first shelves.
		return Browse.front(all, 2 * math.max((select(2, size(state))), 2))
	end
	local found = Browse.filter(all, if state.category == Categories.INSTALLED then Categories.ALL else state.category, state.query.text, state.sort)
	if #found == 0 then
		return {}
	end
	local title = Categories.title(state.category)
	return { { title = if state.query.text ~= "" then `{title}: {#found} found` else title, plugins = found } }
end

-- The first `limit` cards, still on their shelves, and how many there are in all.
local function cut(all: { Browse.Shelf }, limit: number): ({ Browse.Shelf }, { Plugin }, number)
	local shown: { Browse.Shelf }, flat: { Plugin }, total = {}, {}, 0
	for _, shelf in all do
		local kept: { Plugin } = {}
		for _, plugin in shelf.plugins do
			total += 1
			if total <= limit then
				table.insert(kept, plugin)
				table.insert(flat, plugin)
			end
		end
		if #kept > 0 then
			table.insert(shown, { title = shelf.title, plugins = kept })
		end
	end
	return shown, flat, total
end

local function find(list: { Plugin }, id: string?): (Plugin?, number)
	for i, plugin in list do
		if plugin.id == id then
			return plugin, i
		end
	end
	return nil, 0
end

local function selected(state: State): Plugin?
	-- A plugin picked under "Similar" need not be among the cards.
	return (find(plugins or {}, state.selected)) or (find(own, state.selected))
end

local function ask(state: State, plugin: Plugin)
	if state.asked[plugin.id] then
		return
	end
	state.asked[plugin.id] = true
	-- The view asks: what is there at once is in the view it draws next, and needs no other.
	local drawing = true
	Shots.get(plugin, function(bytes: string?, mime: string?)
		state.shots[plugin.id] = if bytes and mime then state.cx:blob(bytes, mime) else false
		if not drawing and panes[state.cx.pane] == state then
			state.cx:render()
		end
	end)
	drawing = false
end

-- Another category, search or order: back to the first cards.
local function restart(state: State)
	state.limit, state.open, state.selected = PAGE, false, nil
	table.insert(state.ops, { "scroll", "main.body.list", "start" })
end

local function type_query(state: State, on: boolean)
	state.typing = on
	table.insert(state.ops, { "focus", if on then View.SEARCH else tern.json.null } :: { any })
end

local function reset(state: State)
	state.query, state.category = Line.new(), Categories.ALL
	restart(state)
end

local function open(state: State, id: string, tab: Page.Tab)
	state.selected, state.open, state.tab, state.asking = id, true, tab, false
	Changes.clear()
	Docs.retry(id)
	table.insert(state.ops, { "scroll", Page.TEXT, "start" })
end

local function move(state: State, by: number)
	local _, flat, total = cut(shelves(state), state.limit)
	if #flat == 0 then
		return
	end
	local _, at = find(flat, state.selected)
	local to = math.max(at + by, 1)
	if to > #flat and total > #flat then
		state.limit += PAGE
		flat = select(2, cut(shelves(state), state.limit))
	end
	state.selected = flat[math.min(to, #flat)].id
	if state.open then
		-- The page shows another plugin; the cards are not drawn.
		open(state, state.selected :: string, state.tab)
		return
	end
	local shown = cut(shelves(state), state.limit)
	for i, shelf in shown do
		if find(shelf.plugins, state.selected) then
			table.insert(state.ops, { "reveal", `main.body.list.shelf-{i}.{state.selected}`, "nearest" })
		end
	end
end

local function step_category(state: State, by: number)
	local ids = Categories.ids()
	local at = table.find(ids, state.category) or 1
	state.category = ids[(at - 1 + by) % #ids + 1]
	restart(state)
end

local function choose_system(to: string)
	system = to
	tern.kv.set(SYSTEM, to)
	for _, each in panes do
		if not each.open then
			restart(each)
		end
	end
	render_all()
end

local function change(state: State, verb: Changes.Verb)
	local plugin = selected(state)
	local has = if plugin then installed[plugin.id] else nil
	state.asking = false
	if not plugin or Changes.busy() then
		return
	elseif verb == "install" or verb == "update" then
		if plugin.repo then
			Changes.start(verb, plugin.id, plugin.name, Catalog.source(plugin))
		end
	elseif has and has.id ~= tern.plugin.id then
		Changes.start(if has.linked then "unlink" else "remove", plugin.id, plugin.name, has.id)
	end
end

local function act(state: State, name: string, value: any)
	local plugin = selected(state)
	local has = if plugin then installed[plugin.id] else nil
	if name == "open" then
		open(state, value, "readme")
	elseif name == "pick" then
		state.selected = value
		-- Without a details column a click has to open the page itself.
		if (size(state)) ~= "wide" then
			open(state, value, "readme")
		end
	elseif name == "try" and plugin and plugin.repo then
		-- Shows the preview, or what running one means and the button for it.
		open(state, plugin.id, "preview")
	elseif name == "preview" and plugin and plugin.repo then
		open(state, plugin.id, "preview")
		Preview.start(plugin, state.look, render_all)
	elseif name == "back" then
		state.open = false
	elseif name == "category" then
		state.category = value
		restart(state)
	elseif name == "more" then
		state.limit += PAGE
	elseif name == "reset" then
		reset(state)
	elseif name == "refresh" then
		refresh()
	elseif name == "add" then
		state.cx:open(Source.ADDING)
	elseif name == "install" and not has then
		change(state, "install")
	elseif name == "update" and has and not has.linked then
		change(state, "update")
	elseif name == "ask" and has and has.id ~= tern.plugin.id then
		state.asking = true
	elseif name == "keep" then
		state.asking = false
	elseif name == "remove" and state.asking then
		change(state, "remove")
	elseif name == "copy" and plugin and plugin.repo then
		state.cx:copy(`tern plugin install {Catalog.source(plugin)}`)
		state.cx:toast("success", "Install command copied")
	elseif name == "github" and plugin and plugin.url ~= "" then
		state.cx:open(plugin.url)
	end
end

local KEYS: { [string]: (State) -> () } = {
	["/"] = function(state)
		type_query(state, true)
	end,
	["["] = function(state)
		step_category(state, -1)
	end,
	["]"] = function(state)
		step_category(state, 1)
	end,
	left = function(state)
		move(state, -1)
	end,
	right = function(state)
		move(state, 1)
	end,
	up = function(state)
		move(state, -select(2, size(state)))
	end,
	down = function(state)
		move(state, (select(2, size(state))))
	end,
	enter = function(state)
		if state.selected then
			act(state, "open", state.selected)
		end
	end,
	escape = function(state)
		if state.query.text ~= "" or state.category ~= Categories.ALL then
			reset(state)
		else
			-- The pane the store stands over comes back.
			state.cx:exit(0)
		end
	end,
	p = function(state)
		act(state, "try")
	end,
	s = function()
		local choices = Platforms.choices
		choose_system(choices[(table.find(choices, system) or 1) % #choices + 1])
	end,
	r = refresh,
	a = function(state)
		act(state, "add")
	end,
}

local PAGE_KEYS: { [string]: (State) -> () } = {
	escape = function(state)
		if state.asking then
			state.asking = false
		else
			state.open = false
		end
	end,
	i = function(state)
		act(state, "install")
	end,
	u = function(state)
		act(state, "update")
	end,
	x = function(state)
		act(state, "ask")
	end,
	y = function(state)
		act(state, "remove")
	end,
	n = function(state)
		act(state, "keep")
	end,
	tab = function(state)
		local plugin = selected(state)
		if plugin and plugin.repo then
			open(state, plugin.id, if state.tab == "readme" then "preview" else "readme")
		end
	end,
	left = function(state)
		move(state, -1)
	end,
	right = function(state)
		move(state, 1)
	end,
	up = function(state)
		table.insert(state.ops, { "scroll", Page.TEXT, "line-up" })
	end,
	down = function(state)
		table.insert(state.ops, { "scroll", Page.TEXT, "line-down" })
	end,
	page_up = function(state)
		table.insert(state.ops, { "scroll", Page.TEXT, "page-up" })
	end,
	page_down = function(state)
		table.insert(state.ops, { "scroll", Page.TEXT, "page-down" })
	end,
	space = function(state)
		table.insert(state.ops, { "scroll", Page.TEXT, "page-down" })
	end,
	p = function(state)
		-- The first press shows what it means, the second runs it.
		act(state, if state.tab == "preview" then "preview" else "try")
	end,
	c = function(state)
		act(state, "copy")
	end,
	o = function(state)
		act(state, "github")
	end,
}

-- The page of the selected plugin, for the view.
local function page(state: State, plugin: Plugin, similar: { Plugin }): Page.Model
	local preview = Preview.of(plugin, state.look)
	if preview and preview.picture and not state.pictures[preview] then
		state.pictures[preview] = state.cx:blob(preview.picture, "image/png")
	end
	return {
		plugin = plugin,
		similar = similar,
		docs = Docs.of(plugin, render_all),
		installed = installed[plugin.id],
		change = Changes.current(),
		asking = state.asking,
		tab = state.tab,
		narrow = state.cx.cols < PAGE_COLUMNS,
		shot = state.shots[plugin.id],
		preview = preview,
		picture = if preview then state.pictures[preview] else nil,
		busy = Preview.busy(),
		now = os.time(),
	}
end

-- The look the window half sent, as JSON; Tern's own when there is none.
local function look(text: any): Scene.Look
	local ok, value = pcall(tern.json.decode, if type(text) == "string" then text else "{}")
	return if ok and type(value) == "table" then value else {}
end

Installed.find(function()
	match()
	render_all()
end)

local DONE = { install = "Installed", update = "Updated", remove = "Removed", unlink = "Unlinked" }

Changes.listen(function(ended: Changes.Change, worked: boolean)
	match()
	for _, state in panes do
		if worked then
			state.cx:toast("success", `{DONE[ended.verb]} {ended.name}`)
		else
			state.cx:toast("error", `{ended.name}: that did not work`, ended.why)
		end
		state.cx:render()
	end
end)

tern.block.define("store", {
	font = "sans",

	-- `args[1]` is how the reader's Tern looks (window.luau).
	init = function(cx: BlockCx, args: { string }, saved: any): State
		local s = if type(saved) == "table" then saved else {}
		local state: State = {
			cx = cx,
			category = if s.category == Categories.INSTALLED or Categories.get(s.category) then s.category else Categories.ALL,
			sort = if s.sort == "updated" or s.sort == "name" then s.sort else "stars",
			query = Line.new(if type(s.query) == "string" then s.query else nil),
			typing = false,
			selected = if type(s.selected) == "string" then s.selected else nil,
			-- An install reloads the store too: it comes back on the page it was on.
			open = s.open == true and type(s.selected) == "string",
			tab = if s.tab == "preview" then "preview" else "readme",
			asking = false,
			look = look(args[1]),
			pictures = {},
			limit = PAGE,
			shots = {},
			asked = {},
			ops = {},
		}
		panes[cx.pane] = state
		match()
		local at = os.time()
		if not plugins then
			local kept, when = Source.kept()
			if kept then
				take(kept)
				at = when
			end
		end
		if not plugins or os.time() - at > Source.STALE then
			refresh()
		end
		return state
	end,

	unmount = function(state: State, cx: BlockCx)
		if panes[cx.pane] == state then
			panes[cx.pane] = nil
		end
	end,

	save = function(state: State): any
		return { category = state.category, sort = state.sort, query = state.query.text, selected = state.selected, open = state.open, tab = state.tab }
	end,

	view = function(state: State, cx: BlockCx): BlockView
		local kind, columns = size(state)
		local shown, flat, total = cut(shelves(state), state.limit)
		local plugin = selected(state)
		if not plugin then
			-- The one the page was about is gone from this machine and is not in the list.
			state.open = false
		end
		if not plugin and flat[1] then
			plugin = flat[1]
			state.selected = flat[1].id
		end
		for _, each in flat do
			-- An animation is for the details: a page of them moving is hard to read.
			if each.screenshot and not string.find(string.lower(each.screenshot), "%.gif") then
				ask(state, each)
			end
		end
		if plugin and kind == "wide" then
			ask(state, plugin)
		end
		if #state.ops > 0 then
			cx:frame(state.ops)
			state.ops = {}
		end
		local list, counts = offered()
		local similar = if plugin then Browse.similar(list, plugin, 4) else {}
		return View.draw({
			size = kind :: View.Size,
			columns = columns,
			plugins = plugins,
			counts = counts,
			installed = installed,
			shelves = shown,
			total = total,
			more = total - #flat,
			category = state.category,
			sort = state.sort,
			system = system,
			query = state.query,
			loading = loading,
			error = problem,
			selected = plugin,
			similar = similar,
			page = if plugin and state.open then page(state, plugin, similar) else nil,
			shots = state.shots,
			now = os.time(),
		})
	end,

	event = function(state: State, ev: UiEvent, _cx: BlockCx)
		if ev.ev == "action" and ev.id == View.SEARCH then
			-- The field's clear button.
			state.query = Line.new()
			restart(state)
		elseif ev.ev == "action" and ev.act then
			act(state, ev.act, ev.value)
		elseif ev.ev == "select" and (ev.item == "readme" or ev.item == "preview") then
			state.tab = ev.item
		elseif ev.ev == "focus" then
			state.typing = ev.id == View.SEARCH
		elseif ev.ev == "change" and ev.id == "main.head.sort" then
			state.sort = ev.value
			restart(state)
		elseif ev.ev == "change" and ev.id == "main.head.system" and table.find(Platforms.choices, ev.value) then
			choose_system(ev.value)
		elseif ev.ev == "change" and ev.id == "main.head.category" then
			act(state, "category", ev.value)
		end
	end,

	key = function(state: State, key: Key, _cx: BlockCx): boolean?
		if state.typing then
			if key.name == "escape" and state.query.text ~= "" then
				state.query = Line.new()
				restart(state)
				return true
			elseif key.name == "escape" or key.name == "enter" or key.name == "down" or key.name == "tab" then
				type_query(state, false)
				return true
			elseif key.ctrl or key.meta then
				return false
			end
			local before = state.query.text
			if not Line.key(state.query, key.name, key.text) then
				return false
			elseif state.query.text ~= before then
				restart(state)
			end
			return true
		end
		if key.ctrl or key.alt or key.meta then
			return false
		end
		local keys = if state.open then PAGE_KEYS else KEYS
		local run: ((State) -> ())? = keys[key.name]
		if not run and key.text then
			run = keys[key.text]
		end
		if not run then
			return false
		end
		run(state)
		return true
	end,
})
